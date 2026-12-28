import 'dart:async';

import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_runtime/router/app_router.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:flutter_base_core/domain/entities/core_user.dart';

// ── Mocks ────────────────────────────────────────────────────────────────────

class MockCoreUser extends Mock implements CoreUser {}

class MockSessionRepository extends Mock implements SessionRepository {}

class MockAuthenticationCubit extends Mock implements AuthenticationCubit {
  final StreamController<AuthenticationState> _controller =
      StreamController<AuthenticationState>.broadcast();

  @override
  Stream<AuthenticationState> get stream => _controller.stream;

  void emitState(AuthenticationState s) {
    when(() => state).thenReturn(s);
    _controller.add(s);
  }

  void dispose() => _controller.close();
}

// ── Helpers ──────────────────────────────────────────────────────────────────

final _unauthed = UnAuthenticationState();
final _authed = AuthenticatedState(
  user: MockCoreUser(), // CoreUser not needed for redirect logic tests
);

/// Calls the router's real redirect rules ([resolveAppRedirect]) without
/// building a GoRouter widget tree. [location] defaults to [fullPath].
String? _redirect(
  AuthenticationCubit authCubit,
  String fullPath, {
  AppStatus appStatus = AppStatus.normal,
  bool sessionChecked = true,
  String? location,
  String? currentLocation,
  PendingLocation? pending,
}) {
  return resolveAppRedirect(
    appStatus: appStatus,
    isAuthenticated: authCubit.state is AuthenticatedState,
    sessionChecked: sessionChecked,
    fullPath: fullPath,
    location: location ?? fullPath,
    currentLocation: currentLocation,
    pending: pending,
  );
}

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockAuthenticationCubit authCubit;

  setUp(() {
    authCubit = MockAuthenticationCubit();
  });

  tearDown(() {
    authCubit.dispose();
  });

  group('GoRouter redirect — unauthenticated —', () {
    setUp(() => when(() => authCubit.state).thenReturn(_unauthed));

    test('protected path → redirects to /login', () {
      expect(_redirect(authCubit, AppPageRoute.home), AppPageRoute.login);
    });

    test('/login path (public) → no redirect', () {
      expect(_redirect(authCubit, AppPageRoute.login), isNull);
    });

    test('root / path (public) → no redirect (splash handles auth check)', () {
      expect(_redirect(authCubit, AppPageRoute.root), isNull);
    });

    test('arbitrary protected path → redirects to /login', () {
      expect(_redirect(authCubit, '/settings/profile'), AppPageRoute.login);
    });
  });

  group('GoRouter redirect — authenticated —', () {
    setUp(() => when(() => authCubit.state).thenReturn(_authed));

    test('authenticated on /login → redirects to /home', () {
      expect(_redirect(authCubit, AppPageRoute.login), AppPageRoute.home);
    });

    test('authenticated on / (root) → no redirect', () {
      // Root is in pathsToIgnoreCheckLogin but redirect has a special guard:
      // fullPath != AppPageRoute.root → no redirect for root even when authed.
      expect(_redirect(authCubit, AppPageRoute.root), isNull);
    });

    test('authenticated on protected path → no redirect', () {
      expect(_redirect(authCubit, AppPageRoute.home), isNull);
    });

    test('authenticated on arbitrary protected path → no redirect', () {
      expect(_redirect(authCubit, '/settings/notifications'), isNull);
    });
  });

  // Regression (H6): a deep link opened on a cold start used to reach the
  // redirect before the splash screen had restored the session, so a logged-in
  // user was sent to the login screen and the link was lost.
  group('GoRouter redirect — cold start before session check —', () {
    setUp(() => when(() => authCubit.state).thenReturn(_unauthed));

    test('protected deep link → splash, location parked', () {
      final pending = PendingLocation();
      expect(
        _redirect(
          authCubit,
          '/campaign/:name',
          location: '/campaign/summer?ref=push',
          sessionChecked: false,
          pending: pending,
        ),
        AppPageRoute.root,
      );
      expect(pending.value, '/campaign/summer?ref=push');
    });

    test('parked location is used once', () {
      final pending = PendingLocation()..park('/home');
      expect(pending.take(), '/home');
      expect(pending.take(), isNull);
    });

    test('public path before the check → no redirect, nothing parked', () {
      final pending = PendingLocation();
      expect(
        _redirect(
          authCubit,
          AppPageRoute.login,
          sessionChecked: false,
          pending: pending,
        ),
        isNull,
      );
      expect(pending.value, isNull);
    });

    test('after the check finds no session → login, nothing parked', () {
      final pending = PendingLocation();
      expect(
        _redirect(authCubit, AppPageRoute.home, pending: pending),
        AppPageRoute.login,
      );
      expect(pending.value, isNull);
    });

    test('signed out, a deep link to a protected page → login, and the link '
        'is kept for after the login', () {
      final pending = PendingLocation();
      expect(
        _redirect(
          authCubit,
          '/campaign/:name',
          location: '/campaign/summer?ref=push',
          currentLocation: AppPageRoute.login,
          pending: pending,
        ),
        AppPageRoute.login,
      );
      expect(pending.value, '/campaign/summer?ref=push');
    });

    test('logging out on a page → login, and that page is not kept for the '
        'next person to sign in', () {
      final pending = PendingLocation();
      expect(
        _redirect(
          authCubit,
          '/campaign/:name',
          location: '/campaign/summer',
          currentLocation: '/campaign/summer',
          pending: pending,
        ),
        AppPageRoute.login,
      );
      expect(pending.value, isNull);
    });

    test('AuthenticationCubit reports the check done after either decision',
        () {
      final session = MockSessionRepository();
      when(() => session.status).thenAnswer((_) => const Stream.empty());
      final cubit = AuthenticationCubit(session);
      expect(cubit.sessionChecked, isFalse);
      cubit.setUnauthenticated();
      expect(cubit.sessionChecked, isTrue);

      final cubit2 = AuthenticationCubit(session);
      cubit2.setAuthenticated(MockCoreUser());
      expect(cubit2.sessionChecked, isTrue);
    });
  });

  group('GoRouter redirect — force update —', () {
    test(
      'authenticated user on a protected path → redirected to force-update, '
      'not home (force-update takes priority over the auth guard)',
      () {
        when(() => authCubit.state).thenReturn(_authed);
        expect(
          _redirect(
            authCubit,
            AppPageRoute.home,
            appStatus: AppStatus.forceUpdate,
          ),
          AppPageRoute.forceUpdate,
        );
      },
    );

    test(
      'unauthenticated user on a protected path → redirected to force-update, '
      'not login',
      () {
        when(() => authCubit.state).thenReturn(_unauthed);
        expect(
          _redirect(
            authCubit,
            AppPageRoute.home,
            appStatus: AppStatus.forceUpdate,
          ),
          AppPageRoute.forceUpdate,
        );
      },
    );

    test('already on the force-update path → no redirect loop', () {
      when(() => authCubit.state).thenReturn(_unauthed);
      expect(
        _redirect(
          authCubit,
          AppPageRoute.forceUpdate,
          appStatus: AppStatus.forceUpdate,
        ),
        isNull,
      );
    });

    test('status back to normal → falls through to the ordinary auth guard', () {
      when(() => authCubit.state).thenReturn(_authed);
      expect(
        _redirect(authCubit, AppPageRoute.home),
        isNull,
      );
    });
  });

  group('GoRouterRefreshStream —', () {
    // sync: true delivers events synchronously to listeners, which is required
    // for non-async unit tests that check notifyListeners counts immediately.
    test('emitting on stream calls notifyListeners', () {
      final controller = StreamController<int>.broadcast(sync: true);
      final refreshStream = GoRouterRefreshStream(controller.stream);

      var notifyCount = 0;
      refreshStream.addListener(() => notifyCount++);

      controller.add(1);
      expect(notifyCount, 1);

      controller.add(2);
      expect(notifyCount, 2);

      refreshStream.dispose();
      controller.close();
    });

    test(
      'dispose() cancels the StreamSubscription — no further notifications',
      () {
        final controller = StreamController<int>.broadcast(sync: true);
        final refreshStream = GoRouterRefreshStream(controller.stream);

        var notifyCount = 0;
        refreshStream.addListener(() => notifyCount++);

        controller.add(1);
        expect(notifyCount, 1);

        refreshStream.dispose();

        // Emit after dispose — should not trigger notification.
        controller.add(2);
        expect(notifyCount, 1);

        controller.close();
      },
    );

    test('multiple emissions before dispose all trigger notifications', () {
      final controller = StreamController<int>.broadcast(sync: true);
      final refreshStream = GoRouterRefreshStream(controller.stream);

      var notifyCount = 0;
      refreshStream.addListener(() => notifyCount++);

      for (var i = 0; i < 5; i++) {
        controller.add(i);
      }
      expect(notifyCount, 5);

      refreshStream.dispose();
      controller.close();
    });

    test('auth state change updates redirect reactively', () async {
      when(() => authCubit.state).thenReturn(_unauthed);

      final redirectResults = <String?>[];

      // Simulate GoRouter listening to the stream and re-evaluating redirect.
      final sub = authCubit.stream.listen((_) {
        redirectResults.add(_redirect(authCubit, AppPageRoute.login));
      });

      // User logs in → state becomes authenticated.
      when(() => authCubit.state).thenReturn(_authed);
      authCubit.emitState(_authed);
      await Future<void>.delayed(Duration.zero);

      expect(redirectResults, contains(AppPageRoute.home));

      await sub.cancel();
    });
  });
}
