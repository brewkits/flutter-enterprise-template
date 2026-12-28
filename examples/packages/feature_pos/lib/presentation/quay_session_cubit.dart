import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:feature_pos/data/platform/background_delivery.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_auth_api/feature_auth_api.dart' show LogoutUseCase;
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

class QuaySessionState extends Equatable {
  const QuaySessionState({
    this.shift,
    this.loading = true,
    this.online = true,
    this.pendingWrites = 0,
  });

  final Shift? shift;
  final bool loading;
  final bool online;

  /// Writes still waiting in the outbox.
  final int pendingWrites;

  QuaySessionState copyWith({
    Shift? Function()? shift,
    bool? loading,
    bool? online,
    int? pendingWrites,
  }) => QuaySessionState(
    shift: shift != null ? shift() : this.shift,
    loading: loading ?? this.loading,
    online: online ?? this.online,
    pendingWrites: pendingWrites ?? this.pendingWrites,
  );

  @override
  List<Object?> get props => [shift, loading, online, pendingWrites];
}

/// The counter's session for as long as Quầy is open: the current shift,
/// whether the device is online, how many writes wait in the outbox, and the
/// outbox follower that turns deliveries into order statuses.
@lazySingleton
class QuaySessionCubit extends Cubit<QuaySessionState> {
  QuaySessionCubit(
    this._repo,
    this._connectivity,
    this._background, {
    SessionRepository? sessions,
    LogoutUseCase? logout,
  }) : _logout = logout,
       super(const QuaySessionState()) {
    sessions?.onSessionEnd(_reset);
  }

  final LogoutUseCase? _logout;
  Future<void>? _starting;
  String? _startedFor;

  final QuayRepository _repo;
  final Connectivity _connectivity;
  final BackgroundDelivery _background;
  final _subs = <StreamSubscription<Object?>>[];
  bool _started = false;

  /// Starts following the outbox and the network for the signed-in
  /// account, and loads its open shift. Called each time Quầy opens: after
  /// another cashier signed in, it starts over for them.
  Future<void> start() => _starting ??= _start().whenComplete(() => _starting = null);

  Future<void> _start() async {
    final account = await _repo.activeAccount();
    if (_started && account == _startedFor) return;
    if (_started) await _reset();
    _started = true;
    _startedFor = account;
    await _repo.adoptUnowned();
    _subs
      ..add(_repo.followOutbox())
      ..add(_repo.watchPendingWrites().listen((n) => emit(state.copyWith(pendingWrites: n))))
      ..add(_connectivity.onConnectivityChanged.listen(_onConnectivity));
    _onConnectivity(await _connectivity.checkConnectivity());
    final shift = await _repo.currentShift();
    if (isClosed) return;
    emit(state.copyWith(shift: () => shift, loading: false));
    await _repo.reconcile();
  }

  /// Forgets the session's shift and stops following its outbox. Runs when
  /// any session ends (see the constructor), so nothing of the last cashier
  /// is on screen for the next.
  Future<void> _reset() async {
    _started = false;
    _startedFor = null;
    final subs = List.of(_subs);
    _subs.clear();
    for (final s in subs) {
      await s.cancel();
    }
    if (!isClosed) emit(const QuaySessionState());
  }

  /// Hands the till to another cashier: signs out through the base. The
  /// open shift and the sales not sent yet stay on the device for this
  /// account, and go out when it signs in again; the next cashier sees none
  /// of them.
  Future<void> switchCashier() async {
    final logout = _logout;
    if (logout == null) return;
    await logout();
  }

  void _onConnectivity(List<ConnectivityResult> r) {
    final online = r.any((c) => c != ConnectivityResult.none);
    if (!isClosed) emit(state.copyWith(online: online));
  }

  Future<void> openShift(Stall stall) async {
    final shift = await _repo.openShift(stall.id);
    emit(state.copyWith(shift: () => shift));
  }

  /// Closes the current shift and returns it, for its report. With writes
  /// still waiting, asks to notify and for a background run, and attaches
  /// [notice] (its text from the page, in the cashier's language) so the
  /// cashier hears when everything went out.
  Future<Shift?> closeShift({OutboxNotice Function(Shift shift)? notice}) async {
    final shift = state.shift;
    if (shift == null) return null;
    final waiting = state.pendingWrites > 0 || !state.online;
    if (waiting) await _background.askToNotify();
    await _repo.closeShift(shift.id, notice: notice?.call(shift));
    if (await _repo.watchCloseInFlight(shift.id).first) await _background.scheduleSoon();
    if (!isClosed) emit(state.copyWith(shift: () => null));
    return shift;
  }

  Future<void> syncNow() => _repo.syncNow();

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
