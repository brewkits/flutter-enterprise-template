import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/core_domain.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:feature_partner_demo/domain/use_cases/get_partner_demo_data_use_case.dart';
import 'package:feature_partner_demo/presentation/partner_demo_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockGetPartnerDemoDataUseCase extends Mock
    implements GetPartnerDemoDataUseCase {}

class MockPerformanceService extends Mock implements IPerformanceService {}

class MockPerformanceTrace extends Mock implements PerformanceTrace {}

void main() {
  late MockGetPartnerDemoDataUseCase mockUseCase;
  late MockPerformanceService mockPerformanceService;
  late MockPerformanceTrace mockTrace;

  const demoData = PartnerDemoData(
    title: 'delectus aut autem',
    completed: false,
    elapsedMs: 12,
    statusCode: 200,
  );

  setUp(() {
    mockUseCase = MockGetPartnerDemoDataUseCase();
    mockPerformanceService = MockPerformanceService();
    mockTrace = MockPerformanceTrace();

    when(() => mockPerformanceService.startTrace(any())).thenReturn(mockTrace);
    when(() => mockTrace.putAttribute(any(), any())).thenAnswer((_) async {});
    when(
      () => mockTrace.incrementMetric(any(), any()),
    ).thenAnswer((_) async {});
    when(() => mockTrace.stop()).thenAnswer((_) async {});
  });

  group('PartnerDemoCubit', () {
    test('initial state is DataState.initial', () {
      final cubit = PartnerDemoCubit(mockUseCase, mockPerformanceService);
      expect(cubit.state, const DataState<PartnerDemoData>.initial());
      cubit.close();
    });

    blocTest<PartnerDemoCubit, DataState<PartnerDemoData>>(
      'fetchDemoData emits success with correct data and logs trace',
      build: () {
        when(
          mockUseCase.call,
        ).thenAnswer((_) async => const Result.success(demoData));
        return PartnerDemoCubit(mockUseCase, mockPerformanceService);
      },
      act: (cubit) => cubit.fetchDemoData(),
      expect: () => [
        isA<DataState<PartnerDemoData>>().having(
          (s) => s.maybeMap(loading: (_) => true, orElse: () => false),
          'isLoading',
          isTrue,
        ),
        isA<DataState<PartnerDemoData>>().having(
          (s) => s.maybeMap(success: (value) => value.data, orElse: () => null),
          'data',
          isA<PartnerDemoData>()
              .having((d) => d.title, 'title', 'delectus aut autem')
              .having((d) => d.completed, 'completed', isFalse)
              .having((d) => d.statusCode, 'statusCode', 200),
        ),
      ],
      verify: (_) {
        verify(
          () => mockPerformanceService.startTrace('partner_demo_fetch'),
        ).called(1);
        verify(() => mockTrace.putAttribute('feature', 'partner_demo')).called(
          1,
        );
        verify(
          () => mockTrace.incrementMetric('response_size_bytes', 150),
        ).called(1);
        verify(() => mockTrace.stop()).called(1);
      },
    );

    blocTest<PartnerDemoCubit, DataState<PartnerDemoData>>(
      'fetchDemoData emits error and still stops the trace when the use case '
      'returns a Failure — the trace must be stopped on the failure path too, '
      'otherwise it leaks',
      build: () {
        when(mockUseCase.call).thenAnswer(
          (_) async => const Result.failure(ServerFailure(message: 'boom')),
        );
        return PartnerDemoCubit(mockUseCase, mockPerformanceService);
      },
      act: (cubit) => cubit.fetchDemoData(),
      expect: () => [
        isA<DataState<PartnerDemoData>>().having(
          (s) => s.maybeMap(loading: (_) => true, orElse: () => false),
          'isLoading',
          isTrue,
        ),
        isA<DataState<PartnerDemoData>>().having(
          (s) => s.maybeMap(error: (e) => e.error.message, orElse: () => ''),
          'error message',
          'boom',
        ),
      ],
      verify: (_) {
        verify(
          () => mockPerformanceService.startTrace('partner_demo_fetch'),
        ).called(1);
        verify(() => mockTrace.stop()).called(1);
        verifyNever(() => mockTrace.incrementMetric(any(), any()));
      },
    );
  });
}
