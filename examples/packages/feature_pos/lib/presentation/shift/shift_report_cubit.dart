import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:feature_pos/data/remote/shop_remote_data_source.dart';
import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

/// Where the check against the server stands.
enum ServerCheck {
  /// The shift is still open: nothing to check yet.
  shiftOpen,

  /// The close (or orders before it) still wait in the outbox.
  waiting,

  /// Reading the server's report.
  loading,

  /// The server's report is in [ShiftReportState.server].
  done,

  /// The server could not be reached; try again.
  unavailable,
}

class ShiftReportState extends Equatable {
  const ShiftReportState({this.summary, this.check = ServerCheck.waiting, this.server, this.missing = false});

  final ShiftSummary? summary;
  final ServerCheck check;
  final ServerShiftReport? server;

  /// No such shift on this device (a link to another device's shift).
  final bool missing;

  /// The money matches what the server took (only once [check] is done).
  bool get matches {
    final s = summary;
    final r = server;
    return s != null && r != null && r.matches(s);
  }

  ShiftReportState copyWith({
    ShiftSummary? summary,
    ServerCheck? check,
    ServerShiftReport? server,
    bool? missing,
  }) => ShiftReportState(
    summary: summary ?? this.summary,
    check: check ?? this.check,
    server: server ?? this.server,
    missing: missing ?? this.missing,
  );

  @override
  List<Object?> get props => [summary, check, server, missing];
}

/// The report of one shift: this device's own count, live, and once the
/// shift's close has been delivered, the server's count beside it. This is
/// the screen the "shift sent" notification opens.
@injectable
class ShiftReportCubit extends Cubit<ShiftReportState> {
  ShiftReportCubit(this._repo) : super(const ShiftReportState());

  final QuayRepository _repo;
  final _subs = <StreamSubscription<Object?>>[];
  String? _shiftId;
  bool _inFlight = true;

  Future<void> watch(String shiftId) async {
    if (_shiftId != null) return;
    _shiftId = shiftId;
    _subs
      ..add(_repo.watchShiftSummary(shiftId).listen((summary) {
        if (isClosed) return;
        if (summary == null) {
          emit(state.copyWith(missing: true, check: ServerCheck.shiftOpen));
          return;
        }
        emit(state.copyWith(summary: summary));
        _maybeCheck();
      }))
      ..add(_repo.watchCloseInFlight(shiftId).listen((inFlight) {
        _inFlight = inFlight;
        _maybeCheck();
      }));
  }

  /// Reads the server's report again (the retry button).
  Future<void> retry() => _check();

  void _maybeCheck() {
    final summary = state.summary;
    if (isClosed || summary == null) return;
    if (summary.shift.isOpen) {
      emit(state.copyWith(check: ServerCheck.shiftOpen));
    } else if (_inFlight) {
      emit(state.copyWith(check: ServerCheck.waiting));
    } else if (state.check == ServerCheck.waiting || state.check == ServerCheck.shiftOpen) {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    final id = _shiftId;
    if (id == null || isClosed) return;
    emit(state.copyWith(check: ServerCheck.loading));
    try {
      final report = await _repo.serverReport(id);
      if (isClosed) return;
      emit(report == null
          // Delivered rows leave the outbox; a close that is gone but unknown
          // to the server was refused. Show it as unreachable to retry.
          ? state.copyWith(check: ServerCheck.unavailable)
          : state.copyWith(check: ServerCheck.done, server: report));
    } on ShopUnavailable {
      if (!isClosed) emit(state.copyWith(check: ServerCheck.unavailable));
    }
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
