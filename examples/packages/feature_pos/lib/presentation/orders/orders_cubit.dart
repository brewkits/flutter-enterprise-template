import 'dart:async';

import 'package:feature_pos/data/repository/quay_repository.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

/// The orders of one shift, live: each status changes as the outbox delivers.
@injectable
class OrdersCubit extends Cubit<List<PosOrder>> {
  OrdersCubit(this._repo) : super(const []);

  final QuayRepository _repo;
  StreamSubscription<List<PosOrder>>? _sub;

  void watch(String shiftId) {
    unawaited(_sub?.cancel());
    _sub = _repo.watchShiftOrders(shiftId).listen((o) {
      if (!isClosed) emit(o);
    });
  }

  /// Money actually taken this shift (paid orders only).
  int get paidTotal => state
      .where((o) => o.status == OrderStatus.paid)
      .fold(0, (s, o) => s + o.totalMinor);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
