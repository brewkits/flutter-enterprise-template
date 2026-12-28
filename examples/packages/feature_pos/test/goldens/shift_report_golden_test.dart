import 'package:alchemist/alchemist.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart';
import 'package:feature_pos/presentation/shift/shift_report_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _Report extends MockCubit<ShiftReportState> implements ShiftReportCubit {}

final _shift = Shift(
  id: 'shift-1',
  stallId: 'stall_a',
  openedAt: DateTime(2026, 12, 20, 17),
  closedAt: DateTime(2026, 12, 20, 23),
);


Widget _page(ShiftReportState state) {
  final cubit = _Report();
  when(() => cubit.state).thenReturn(state);
  when(() => cubit.watch(any())).thenAnswer((_) async {});
  return SizedBox(
    width: 390,
    height: 700,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(fontFamily: 'Ahem'),
      home: ShiftReportPage(cubit: cubit, shiftId: _shift.id),
    ),
  );
}

void main() {
  final summary = ShiftSummary(
    shift: _shift,
    orders: 42,
    paid: 40,
    paidTotalMinor: 1450000,
    soldOut: 2,
  );

  goldenTest(
    'shift report: the server took exactly this money',
    fileName: 'shift_report_matches',
    // With no variant to run (see flutter_test_config.dart) goldenTest throws,
    // and depending on the moment that fails the file.
    skip: !AlchemistConfig.current().ciGoldensConfig.enabled,
    builder: () => _page(
      ShiftReportState(
        summary: summary,
        check: ServerCheck.done,
        server: const ServerShiftReport(accepted: 40, paid: 40, paidTotalMinor: 1450000, missingOrderIds: ['o41', 'o42']),
      ),
    ),
  );

  goldenTest(
    'shift report: sales still on their way',
    fileName: 'shift_report_waiting',
    // With no variant to run (see flutter_test_config.dart) goldenTest throws,
    // and depending on the moment that fails the file.
    skip: !AlchemistConfig.current().ciGoldensConfig.enabled,
    builder: () => _page(
      ShiftReportState(
        summary: ShiftSummary(shift: _shift, orders: 5, queued: 5),
      ),
    ),
  );
}
