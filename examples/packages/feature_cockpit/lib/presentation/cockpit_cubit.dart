import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:feature_cockpit/data/mock_control_client.dart';
import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:feature_cockpit/data/outbox_feed.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

class CockpitState extends Equatable {
  const CockpitState({
    this.open = false,
    this.server,
    this.reachable = true,
    this.outbox = const [],
    this.busy,
    this.applied,
    this.appliedSeq = 0,
    this.applyFailed = false,
  });

  final bool open;
  final ServerSnapshot? server;

  /// The last read of the mock server worked.
  final bool reachable;

  /// Every row in the outbox, oldest first (rows leave it once delivered).
  final List<OutboxRow> outbox;

  /// Id of the preset being applied.
  final String? busy;

  /// Id of the preset last applied, for a one-time snackbar.
  final String? applied;
  final int appliedSeq;
  final bool applyFailed;

  Map<String, int> get outboxByStatus {
    final counts = <String, int>{};
    for (final r in outbox) {
      counts[r.status] = (counts[r.status] ?? 0) + 1;
    }
    return counts;
  }

  CockpitState copyWith({
    bool? open,
    ServerSnapshot? server,
    bool? reachable,
    List<OutboxRow>? outbox,
    String? Function()? busy,
    String? applied,
    bool? applyFailed,
  }) => CockpitState(
    open: open ?? this.open,
    server: server ?? this.server,
    reachable: reachable ?? this.reachable,
    outbox: outbox ?? this.outbox,
    busy: busy != null ? busy() : this.busy,
    applied: applied ?? this.applied,
    appliedSeq: applied != null ? appliedSeq + 1 : appliedSeq,
    applyFailed: applyFailed ?? this.applyFailed,
  );

  @override
  List<Object?> get props => [open, server, reachable, outbox, busy, applied, appliedSeq, applyFailed];
}

/// The cockpit: faults on the mock server at a tap, and what the base does
/// about them, live: the outbox queue (from the device's own database), the
/// server's counters and whether money was conserved. The server is read
/// every [refreshEvery] while the panel is open, never while it is closed.
@injectable
class CockpitCubit extends Cubit<CockpitState> {
  CockpitCubit(this._control, this._outbox, {@ignoreParam Duration? refreshEvery})
    : refreshEvery = refreshEvery ?? const Duration(seconds: 2),
      super(const CockpitState());

  final MockControlClient _control;
  final OutboxFeed _outbox;
  final Duration refreshEvery;

  StreamSubscription<Object?>? _outboxSub;
  Timer? _poll;

  void start() {
    _outboxSub ??= _outbox.watch().listen((rows) {
      if (!isClosed) emit(state.copyWith(outbox: rows));
    });
  }

  Future<void> openPanel() async {
    if (state.open) return;
    emit(state.copyWith(open: true));
    _poll = Timer.periodic(refreshEvery, (_) => unawaited(refresh()));
    await refresh();
  }

  void closePanel() {
    _poll?.cancel();
    _poll = null;
    if (!isClosed) emit(state.copyWith(open: false));
  }

  Future<void> refresh() async {
    try {
      final snap = await _control.snapshot();
      if (!isClosed) emit(state.copyWith(server: snap, reachable: true));
    } on Object catch (e) {
      Log.d('cockpit: mock server not reachable: $e');
      if (!isClosed) emit(state.copyWith(reachable: false));
    }
  }

  Future<void> apply(ChaosPreset preset) async {
    if (state.busy != null) return;
    emit(state.copyWith(busy: () => preset.id));
    try {
      await _control.apply(preset.chaos);
      if (!isClosed) emit(state.copyWith(busy: () => null, applied: preset.id, applyFailed: false));
    } on Object catch (e) {
      Log.w('cockpit: ${preset.id} not applied: $e');
      if (!isClosed) emit(state.copyWith(busy: () => null, applied: preset.id, applyFailed: true));
    }
    await refresh();
  }

  @override
  Future<void> close() async {
    _poll?.cancel();
    await _outboxSub?.cancel();
    return super.close();
  }
}
