import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_base_core/constants/enum/api_code.dart';
import 'package:flutter_base_core/error/api_exception.dart';
import 'package:flutter_base_core/error/error_message.dart';
import 'package:flutter_base_core/error/unauthorized_exception.dart';
import 'package:flutter_base_core/presentation/base/base_cubit.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_test/flutter_test.dart';

// ─── Test double ─────────────────────────────────────────────────────────────

class _TestCubit extends BaseCubit<dynamic> {
  _TestCubit();

  final void Function(UnauthorizedException)? onUnauthorized = null;

  Future<void> doRequest<R>({
    required Future<R> Function() request,
    bool showLoading = true,
    void Function(R)? onSuccess,
    void Function(ErrorMessage)? onError,
  }) {
    return requestData(
      request: request,
      showLoading: showLoading,
      onSuccess: onSuccess != null ? (data) => onSuccess.call(data as R) : null,
      onError: onError,
    );
  }

  void doEmitError({
    required String message,
    ErrorUiType? uiType,
    ApiCode? apiCode,
  }) {
    emitError(message: message, uiType: uiType, apiCode: apiCode);
  }
}

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  group('BaseCubit.requestData —', () {
    late _TestCubit cubit;

    setUp(() => cubit = _TestCubit());
    tearDown(() => cubit.close());

    blocTest<_TestCubit, DataState<dynamic>>(
      'emits [loading, success] on successful request',
      build: () => cubit,
      act: (c) => c.doRequest(request: () async => 'result'),
      expect: () => [
        const DataState<dynamic>.loading(),
        const DataState<dynamic>.success('result'),
      ],
    );

    blocTest<_TestCubit, DataState<dynamic>>(
      'emits [success] without loading when showLoading=false',
      build: () => cubit,
      act: (c) => c.doRequest(request: () async => 42, showLoading: false),
      expect: () => [const DataState<dynamic>.success(42)],
      verify: (c) {
        expect(c.state, const DataState<dynamic>.success(42));
      },
    );

    blocTest<_TestCubit, DataState<dynamic>>(
      'emits [loading, error] on ApiException',
      build: () => cubit,
      act: (c) => c.doRequest(
        request: () async =>
            throw ApiException(message: 'Not found', httpCode: 404),
      ),
      expect: () => [
        const DataState<dynamic>.loading(),
        // A 404 is a code the page translates; the server's English text is
        // not shown.
        isA<DataState<dynamic>>().having(
          (s) => s.maybeWhen(error: (e) => e.apiCode, orElse: () => null),
          'apiCode',
          ApiCode.notFound,
        ),
      ],
    );

    blocTest<_TestCubit, DataState<dynamic>>(
      'calls custom onSuccess callback instead of emitting success',
      build: () => cubit,
      act: (c) {
        String? captured;
        return c
            .doRequest(
              request: () async => 'custom',
              onSuccess: (data) => captured = data,
            )
            .then((_) => expect(captured, 'custom'));
      },
      expect: () => [const DataState<dynamic>.loading()],
    );

    blocTest<_TestCubit, DataState<dynamic>>(
      'calls custom onError callback on exception',
      build: () => cubit,
      act: (c) {
        ErrorMessage? captured;
        return c
            .doRequest(
              request: () async => throw ApiException(message: 'Custom err'),
              onError: (err) => captured = err,
            )
            .then((_) => expect(captured?.message, 'Custom err'));
      },
      expect: () => [const DataState<dynamic>.loading()],
    );
  });

  group('BaseCubit.emitError —', () {
    late _TestCubit cubit;

    setUp(() => cubit = _TestCubit());
    tearDown(() => cubit.close());

    test('emits error with toast UiType by default', () {
      cubit.doEmitError(message: 'Something went wrong');
      cubit.state.maybeWhen(
        error: (error) {
          expect(error.message, 'Something went wrong');
          expect(error.uiType, ErrorUiType.toast);
        },
        orElse: () => fail('Did not emit error'),
      );
    });

    test('emits error with dialog UiType when specified', () {
      cubit.doEmitError(message: 'Critical error', uiType: ErrorUiType.dialog);
      cubit.state.maybeWhen(
        error: (error) {
          expect(error.uiType, ErrorUiType.dialog);
        },
        orElse: () => fail('Did not emit error'),
      );
    });

    test('emits error with apiCode when specified', () {
      cubit.doEmitError(message: 'Conflict', apiCode: ApiCode.duplicateError);
      cubit.state.maybeWhen(
        error: (error) {
          expect(error.apiCode, ApiCode.duplicateError);
        },
        orElse: () => fail('Did not emit error'),
      );
    });
  });
}
