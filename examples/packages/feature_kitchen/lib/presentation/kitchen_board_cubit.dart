import 'dart:async';
import 'dart:convert';

import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:equatable/equatable.dart';
import 'package:feature_kitchen/data/kitchen_remote_data_source.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

/// Something the board tells the cook once (a snackbar).
enum KitchenNotice {
  /// The server refused a move: another device moved the order first. The
  /// board now shows the server's state.
  moveRefused,

  /// A move failed and was not queued (server error). Nothing changed.
  moveFailed,
}

class KitchenBoardState extends Equatable {
  const KitchenBoardState({
    this.orders = const [],
    this.itemNames = const {},
    this.connection = RealtimeStatus.idle,
    this.loading = true,
    this.loadFailed = false,
    this.notice,
    this.noticeSeq = 0,
  });

  /// Open orders, oldest first.
  final List<KitchenOrder> orders;
  final Map<String, String> itemNames;
  final RealtimeStatus connection;

  /// The first load has not finished.
  final bool loading;

  /// The last load failed (offline). The board shows what it has and loads
  /// again once the stream is back.
  final bool loadFailed;
  final KitchenNotice? notice;

  /// Bumped with each [notice], so the same notice twice still shows twice.
  final int noticeSeq;

  List<KitchenOrder> column(KitchenStatus status) => orders.where((o) => o.shown == status).toList();

  /// Moves this device made that wait for the server.
  int get waiting => orders.where((o) => o.sending != null).length;

  String nameOf(String itemId) => itemNames[itemId] ?? itemId;

  KitchenBoardState copyWith({
    List<KitchenOrder>? orders,
    Map<String, String>? itemNames,
    RealtimeStatus? connection,
    bool? loading,
    bool? loadFailed,
    KitchenNotice? notice,
  }) => KitchenBoardState(
    orders: orders ?? this.orders,
    itemNames: itemNames ?? this.itemNames,
    connection: connection ?? this.connection,
    loading: loading ?? this.loading,
    loadFailed: loadFailed ?? this.loadFailed,
    notice: notice ?? this.notice,
    noticeSeq: notice != null ? noticeSeq + 1 : noticeSeq,
  );

  @override
  List<Object?> get props => [orders, itemNames, connection, loading, loadFailed, notice, noticeSeq];
}

/// The live kitchen board: open orders loaded once, then kept current by the
/// order event stream.
///
/// The load answers with the id of the newest event it includes, and the
/// stream opens from that id, so an order placed in between is neither lost
/// nor shown twice. Events that arrive while a load runs wait and are applied
/// on top of it. A `reset` event (the server no longer holds the events the
/// board missed, e.g. after a long pause) loads the board again.
///
/// A tap moves an order to its next status at once; the write goes through
/// the base outbox, so offline it waits and goes out later, in order.
@injectable
class KitchenBoardCubit extends Cubit<KitchenBoardState> {
  KitchenBoardCubit(this._remote) : super(const KitchenBoardState());

  final KitchenRemoteDataSource _remote;

  IRealtimeChannel? _channel;
  StreamSubscription<RealtimeEvent>? _eventSub;
  StreamSubscription<RealtimeStatus>? _statusSub;

  final _byId = <String, KitchenOrder>{};
  final _moving = <String>{};

  /// Events up to this id are in the last load.
  int _loadedUpTo = 0;
  bool _loadingNow = false;
  bool _needsLoad = false;
  final _held = <RealtimeEvent>[];

  /// Loads the board and opens the stream. Calling it again does nothing.
  Future<void> start() async {
    if (_channel != null || isClosed) return;
    await _load();
    if (isClosed) return;
    final channel = _channel = _remote.openStream(
      lastEventId: state.loadFailed ? null : '$_loadedUpTo',
    );
    _eventSub = channel.events.listen(_onEvent);
    _statusSub = channel.status.listen(_onStatus);
    channel.connect();
  }

  /// The app went to the background: drop the connection (no battery spent
  /// on a board nobody sees). [resume] picks up where it stopped.
  Future<void> pause() async => _channel?.close();

  void resume() => _channel?.connect();

  /// Loads the board again (pull to refresh, or the retry button).
  Future<void> reload() => _load();

  /// Moves [orderId] to the next status. A second tap on the same order
  /// waits until the first one has been sent or queued.
  Future<void> advance(String orderId) async {
    final order = _byId[orderId];
    final target = order?.shown.next;
    if (order == null || target == null || !_moving.add(orderId)) return;
    _put(order.copyWith(sending: () => target));
    try {
      final write = await _remote.setStatus(orderId, target);
      final now = _byId[orderId];
      if (now != null && write == StatusWrite.delivered) {
        _put(
          now.copyWith(
            status: now.status.isAtLeast(target) ? now.status : target,
            sending: () => now.sending == target ? null : now.sending,
          ),
        );
      }
    } on KitchenRejection catch (e) {
      Log.w('kitchen: move of $orderId refused: $e');
      _undo(orderId, KitchenNotice.moveRefused);
      unawaited(_load());
    } on KitchenUnavailable catch (e) {
      Log.w('kitchen: move of $orderId failed: $e');
      _undo(orderId, KitchenNotice.moveFailed);
    } finally {
      _moving.remove(orderId);
    }
  }

  void _undo(String orderId, KitchenNotice notice) {
    final now = _byId[orderId];
    if (now != null) _byId[orderId] = now.copyWith(sending: () => null);
    _emitBoard(notice: notice);
  }

  Future<void> _load() async {
    if (_loadingNow) return;
    _loadingNow = true;
    try {
      final names = state.itemNames.isEmpty ? await _names() : state.itemNames;
      final snap = await _remote.fetchOpenOrders();
      if (isClosed) return;
      final before = Map<String, KitchenOrder>.of(_byId);
      _byId.clear();
      for (final o in snap.orders) {
        // Keep a move this device made that the server has not shown yet.
        final sending = before[o.id]?.sending;
        _byId[o.id] = sending != null && !o.status.isAtLeast(sending) ? o.copyWith(sending: () => sending) : o;
      }
      _loadedUpTo = snap.lastEventId;
      _needsLoad = false;
      final held = List<RealtimeEvent>.of(_held);
      _held.clear();
      held.forEach(_apply);
      emit(state.copyWith(orders: _ordered(), itemNames: names, loading: false, loadFailed: false));
    } on Object catch (e) {
      Log.w('kitchen: load failed: $e');
      _needsLoad = true;
      if (!isClosed) emit(state.copyWith(loading: false, loadFailed: true));
    } finally {
      _loadingNow = false;
      // Events that came in while a failed load ran.
      if (_held.isNotEmpty && !isClosed) {
        final held = List<RealtimeEvent>.of(_held);
        _held.clear();
        held.forEach(_apply);
        _emitBoard();
      }
    }
  }

  Future<Map<String, String>> _names() async {
    try {
      return await _remote.fetchItemNames();
    } on Object catch (e) {
      Log.w('kitchen: item names unavailable: $e');
      return const {};
    }
  }

  void _onStatus(RealtimeStatus status) {
    if (isClosed) return;
    emit(state.copyWith(connection: status));
    if (status == RealtimeStatus.open && _needsLoad) unawaited(_load());
  }

  void _onEvent(RealtimeEvent event) {
    if (isClosed) return;
    if (event.isReset) {
      unawaited(_load());
      return;
    }
    if (_loadingNow) {
      _held.add(event);
      return;
    }
    if (_apply(event)) _emitBoard();
  }

  /// Applies one event to [_byId]. Returns whether the board changed.
  bool _apply(RealtimeEvent event) {
    final id = int.tryParse(event.id ?? '');
    if (id != null && id <= _loadedUpTo) return false;
    switch (event.type) {
      case 'order.created':
      case 'order.status':
      case 'order.paid':
        break;
      default:
        return false;
    }
    final KitchenOrder incoming;
    try {
      incoming = KitchenOrder.fromJson(jsonDecode(event.data) as Map<String, dynamic>);
    } on Object catch (e) {
      Log.w('kitchen: bad ${event.type} event: $e');
      return false;
    }
    if (incoming.status == KitchenStatus.collected) {
      return _byId.remove(incoming.id) != null;
    }
    final sending = _byId[incoming.id]?.sending;
    _byId[incoming.id] = sending != null && !incoming.status.isAtLeast(sending)
        ? incoming.copyWith(sending: () => sending)
        : incoming;
    return true;
  }

  void _put(KitchenOrder order) {
    if (order.shown == KitchenStatus.collected && order.sending == null) {
      _byId.remove(order.id);
    } else {
      _byId[order.id] = order;
    }
    _emitBoard();
  }

  void _emitBoard({KitchenNotice? notice}) {
    if (!isClosed) emit(state.copyWith(orders: _ordered(), notice: notice));
  }

  List<KitchenOrder> _ordered() => _byId.values.where((o) => o.shown != KitchenStatus.collected).toList()
    ..sort((a, b) {
      final t = a.createdAt.compareTo(b.createdAt);
      return t != 0 ? t : a.id.compareTo(b.id);
    });

  @override
  Future<void> close() async {
    await _eventSub?.cancel();
    await _statusSub?.cancel();
    await _channel?.dispose();
    return super.close();
  }
}
