import 'package:core_domain/core_domain.dart';
import 'package:dio/dio.dart';
import 'package:feature_partner_demo/data/remote/partner_demo_remote_data_source.dart';
import 'package:feature_partner_demo/data/repository/partner_demo_repository.dart';
import 'package:feature_partner_demo/domain/use_cases/get_partner_demo_data_use_case.dart';
import 'package:feature_partner_demo/presentation/partner_demo_cubit.dart';
import 'package:feature_partner_demo/presentation/partner_demo_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Performance extends Mock implements IPerformanceService {}

class _Trace extends Mock implements PerformanceTrace {}

class _Environment extends Fake implements IEnvironment {
  @override
  String get apiUrl => 'https://api.test/v1';
}

void main() {
  testWidgets('the page runs the call and shows the answer, or the failure', (tester) async {
    environment = _Environment();
    final trace = _Trace();
    when(trace.stop).thenAnswer((_) async {});
    final performance = _Performance();
    when(() => performance.startTrace(any())).thenReturn(trace);
    var status = 200;
    final server = StubRestClient(
      (r) => Response(requestOptions: r, statusCode: status, data: <String, dynamic>{'title': 'a todo', 'completed': true}),
    );
    final cubit = PartnerDemoCubit(
      GetPartnerDemoDataUseCase(PartnerDemoRepositoryImpl(PartnerDemoRemoteDataSourceImpl(server))),
      performance,
    );
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PartnerDemoPage(cubit: cubit),
      ),
    );
    final run = find.text('Run API + Performance Trace');
    await tester.tap(run);
    await tester.pumpAndSettle();
    expect(find.textContaining('a todo'), findsOneWidget);
    // The partner's own host, not the API.
    expect(server.requests.single.uri.toString(), 'https://api.test/partner/todos/1');

    status = 500;
    await tester.tap(run);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.textContaining('a todo'), findsNothing);
    verify(trace.stop).called(2);
    await tester.pump(const Duration(seconds: 5)); // the toast goes away
    await tester.pumpAndSettle();
  });
}
