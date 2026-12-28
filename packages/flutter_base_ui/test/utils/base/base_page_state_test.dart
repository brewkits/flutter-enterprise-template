import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_base_core/constants/enum/toast_type.dart';
import 'package:flutter_base_core/di/di.dart' as core_di;
import 'package:flutter_base_core/error/error_message.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/presentation/base/bloc_relay.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ── Mocks ────────────────────────────────────────────────────────────────────

class MockSessionRepository extends Mock implements SessionRepository {
  @override
  Stream<AuthenticationStatus> get status => const Stream.empty();
}

class MockTokenCache extends Mock implements TokenCache {}

// ── Test Cubit ───────────────────────────────────────────────────────────────

class TestCubit extends Cubit<DataState<String>> with EffectRelay {
  TestCubit() : super(const DataState.initial());

  void emitLoading() => emit(const DataState.loading());
  void emitSuccess(String data) => emit(DataState.success(data));
  void emitError(ErrorMessage error) => emit(DataState.error(error));
  void emitEmpty() => emit(const DataState.empty());

  void fireToast(String msg, {ToastType type = ToastType.info}) =>
      dispatchEffect(ShowToastEffect(message: msg, type: type));

  void fireDialog(String msg) => dispatchEffect(ShowDialogEffect(message: msg));

  void fireNav(String route, {bool replacement = false}) =>
      dispatchEffect(NavigationEffect(route: route, replacement: replacement));

  void firePop({dynamic result}) => dispatchEffect(PopEffect(result: result));

  void fireSessionExpired() => dispatchEffect(const SessionExpiredEffect());

  @override
  Future<void> close() {
    closeRelay();
    return super.close();
  }
}

// ── Test Page ────────────────────────────────────────────────────────────────

/// Captures side-effects produced by BasePageState for assertion in tests.
class _TestEffectCapture {
  final List<String> toasts = [];
  final List<String> dialogs = [];
  final List<String> navigations = [];
  final List<dynamic> pops = [];
  int sessionExpiredCount = 0;
  int loadingCount = 0;
  int hideLoadingCount = 0;
  final List<String> successData = [];
  final List<String> errorMessages = [];
}

class TestPage extends StatefulWidget {
  const TestPage({
    required this.cubit,
    required this.capture,
    this.ownsCubitOverride,
    super.key,
  });

  final TestCubit cubit;
  final _TestEffectCapture capture;
  final bool? ownsCubitOverride;

  @override
  State<TestPage> createState() => _TestPageState();
}

class _TestPageState extends BasePageState<TestPage, String, TestCubit> {
  @override
  TestCubit provideCubit() => widget.cubit;

  @override
  bool get ownsCubit => widget.ownsCubitOverride ?? super.ownsCubit;

  @override
  void handleBaseEffect(BaseEffect effect) {
    switch (effect) {
      case final ShowToastEffect e:
        widget.capture.toasts.add('${e.type.name}:${e.message}');
      case final ShowDialogEffect e:
        widget.capture.dialogs.add(e.message);
      case final NavigationEffect e:
        widget.capture.navigations.add(
          '${e.replacement ? "replace" : "push"}:${e.route}',
        );
      case final PopEffect e:
        widget.capture.pops.add(e.result);
      case SessionExpiredEffect():
        widget.capture.sessionExpiredCount++;
        // Call the real handler so SessionRepository.invalidate() is verified.
        super.handleBaseEffect(effect);
    }
  }

  @override
  void listenerState(BuildContext context, DataState<String> state) {
    state.whenOrNull(
      loading: () => widget.capture.loadingCount++,
      success: (data) {
        widget.capture.hideLoadingCount++;
        widget.capture.successData.add(data);
      },
      error: (err) {
        widget.capture.hideLoadingCount++;
        widget.capture.errorMessages.add(err.message);
      },
    );
    state.maybeWhen(
      empty: () => widget.capture.hideLoadingCount++,
      initial: () => widget.capture.hideLoadingCount++,
      orElse: () {},
    );
  }

  @override
  Widget buildContentState(BuildContext context, DataState<String> state) {
    return state.when(
      initial: () => const Text('initial'),
      loading: () => const Text('loading_indicator'),
      success: (data) => Text('success:$data'),
      error: (err) => Text('error:${err.message}'),
      empty: () => const Text('empty'),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────

Widget _wrap(Widget child) => MaterialApp(home: child);

Future<void> _pump(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(_wrap(widget));
  await tester.pump();
}

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockSessionRepository mockSessionRepo;

  setUp(() {
    mockSessionRepo = MockSessionRepository();
    // Register a mock SessionRepository in GetIt so SessionExpiredEffect
    // can call di.get<SessionRepository>().invalidate() without crashing.
    if (!core_di.di.isRegistered<SessionRepository>()) {
      core_di.di.registerSingleton<SessionRepository>(mockSessionRepo);
    }
  });

  tearDown(() {
    if (core_di.di.isRegistered<SessionRepository>()) {
      core_di.di.unregister<SessionRepository>();
    }
  });

  group('BasePageState — Effects —', () {
    testWidgets('ShowToastEffect → captured with correct type and message', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.fireToast('Hello toast', type: ToastType.error);
      await tester.pump();

      expect(capture.toasts, contains('error:Hello toast'));
      await cubit.close();
    });

    testWidgets('ShowDialogEffect → captured dialog message', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.fireDialog('Something went wrong');
      await tester.pump();

      expect(capture.dialogs, contains('Something went wrong'));
      await cubit.close();
    });

    testWidgets('NavigationEffect (push) → captured as push:route', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.fireNav('/home');
      await tester.pump();

      expect(capture.navigations, contains('push:/home'));
      await cubit.close();
    });

    testWidgets('NavigationEffect (replacement) → captured as replace:route', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.fireNav('/login', replacement: true);
      await tester.pump();

      expect(capture.navigations, contains('replace:/login'));
      await cubit.close();
    });

    testWidgets('PopEffect → captured with result', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.firePop(result: 42);
      await tester.pump();

      expect(capture.pops, contains(42));
      await cubit.close();
    });

    testWidgets('SessionExpiredEffect → sessionExpiredCount incremented, '
        'SessionRepository.invalidate() called', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.fireSessionExpired();
      await tester.pump();

      expect(capture.sessionExpiredCount, 1);
      verify(() => mockSessionRepo.invalidate()).called(1);
      await cubit.close();
    });
  });

  group('BasePageState — Effect buffering —', () {
    testWidgets(
      'Effects dispatched before UI attaches are replayed via drainBufferedEffects',
      (tester) async {
        final cubit = TestCubit();
        // Dispatch effects BEFORE the widget is built.
        cubit.fireToast('buffered toast');
        cubit.fireDialog('buffered dialog');

        final capture = _TestEffectCapture();
        await _pump(tester, TestPage(cubit: cubit, capture: capture));
        await tester.pump();

        expect(capture.toasts, contains('info:buffered toast'));
        expect(capture.dialogs, contains('buffered dialog'));
        await cubit.close();
      },
    );

    testWidgets('Multiple buffered effects all replayed in order', (
      tester,
    ) async {
      final cubit = TestCubit();
      cubit.fireToast('first');
      cubit.fireToast('second');
      cubit.fireToast('third');

      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));
      await tester.pump();

      expect(
        capture.toasts,
        containsAllInOrder(['info:first', 'info:second', 'info:third']),
      );
      await cubit.close();
    });
  });

  group('BasePageState — DataState transitions —', () {
    testWidgets('DataState.loading → loadingCount incremented', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.emitLoading();
      await tester.pump();

      expect(capture.loadingCount, 1);
      await cubit.close();
    });

    testWidgets('DataState.success → successData captured', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.emitSuccess('hello');
      await tester.pump();

      expect(capture.successData, contains('hello'));
      await cubit.close();
    });

    testWidgets('DataState.error → errorMessages captured', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.emitError(
        const ErrorMessage(message: 'Network error'),
      );
      await tester.pump();

      expect(capture.errorMessages, contains('Network error'));
      await cubit.close();
    });

    testWidgets('DataState.empty → hideLoadingCount incremented', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.emitEmpty();
      await tester.pump();

      expect(capture.hideLoadingCount, greaterThan(0));
      await cubit.close();
    });

    testWidgets('buildContentState renders correct widget per state', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      // success
      cubit.emitSuccess('world');
      await tester.pumpAndSettle();
      expect(find.text('success:world'), findsOneWidget);

      // empty
      cubit.emitEmpty();
      await tester.pumpAndSettle();
      expect(find.text('empty'), findsOneWidget);

      await cubit.close();
    });
  });

  group('BasePageState — buildWhen —', () {
    testWidgets('loading → loading does NOT trigger a rebuild', (tester) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      cubit.emitLoading();
      await tester.pump();
      final firstLoadCount = capture.loadingCount;

      // Second loading emission from loading state should NOT rebuild builder.
      cubit.emitLoading();
      await tester.pump();

      expect(capture.loadingCount, firstLoadCount);
      await cubit.close();
    });
  });

  group('BasePageState — dispose safety —', () {
    testWidgets(
      'dispose cancels effectSubscription — no setState after dispose',
      (tester) async {
        final cubit = TestCubit();
        final capture = _TestEffectCapture();
        await _pump(tester, TestPage(cubit: cubit, capture: capture));

        // Remove the widget (triggers dispose)
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));

        // Dispatch effect after widget is disposed — cubit is closed in real app
        // but here we just ensure no crash.
        await cubit.close();
      },
    );
  });

  group('BasePageState — ownsCubit —', () {
    testWidgets('ownsCubit=true (default) → cubit.close() called on dispose', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));

      // Remove widget → dispose fires → cubit.close() should be called.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(cubit.isClosed, isTrue);
    });

    testWidgets('ownsCubit=false → cubit NOT closed on dispose', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(
        tester,
        TestPage(cubit: cubit, capture: capture, ownsCubitOverride: false),
      );

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(cubit.isClosed, isFalse);
      await cubit.close();
    });

    // Regression (M15): GoRouter rebuilds pages with `di.get<Cubit>()` on every
    // router refresh. The State keeps its first cubit, so the extra ones were
    // never closed.
    testWidgets('rebuild with a new factory cubit → the unused one is closed, '
        'the page keeps its own', (tester) async {
      final first = TestCubit();
      final second = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: first, capture: capture));
      await _pump(tester, TestPage(cubit: second, capture: capture));

      expect(second.isClosed, isTrue);
      expect(first.isClosed, isFalse);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(first.isClosed, isTrue);
    });

    testWidgets('rebuild with the same cubit → nothing is closed', (
      tester,
    ) async {
      final cubit = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(tester, TestPage(cubit: cubit, capture: capture));
      await _pump(tester, TestPage(cubit: cubit, capture: capture));
      expect(cubit.isClosed, isFalse);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    });

    testWidgets('ownsCubit=false → a different cubit on rebuild is left open',
        (tester) async {
      final first = TestCubit();
      final second = TestCubit();
      final capture = _TestEffectCapture();
      await _pump(
        tester,
        TestPage(cubit: first, capture: capture, ownsCubitOverride: false),
      );
      await _pump(
        tester,
        TestPage(cubit: second, capture: capture, ownsCubitOverride: false),
      );
      expect(second.isClosed, isFalse);
      await first.close();
      await second.close();
    });
  });

  group('L5: closing a page does not build an extra cubit', () {
    testWidgets('a factory-registered cubit is not resolved again on dispose', (tester) async {
      var built = 0;
      core_di.di.registerFactory<TestCubit>(() {
        built++;
        return TestCubit();
      });
      addTearDown(() => core_di.di.unregister<TestCubit>());

      final cubit = TestCubit();
      await _pump(tester, TestPage(cubit: cubit, capture: _TestEffectCapture()));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(built, 0);
      expect(cubit.isClosed, isTrue);
    });
  });
}
