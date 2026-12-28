import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:dio/dio.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_runtime/router/app_router.dart' show openLink, routePatterns;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../support/whole_app.dart';

GoRoute _page(String path, String text) => GoRoute(
  path: path,
  builder: (_, _) => Scaffold(body: Text(text)),
);

/// The app's own home: two tabs.
final _tabs = <RouteBase>[
  StatefulShellRoute.indexedStack(
    builder: (_, _, shell) => Scaffold(body: shell),
    branches: [
      StatefulShellBranch(routes: [_page(AppPageRoute.home, 'shop')]),
      StatefulShellBranch(routes: [_page('/offers', 'offers')]),
    ],
  ),
];

final _guestShop = AppExtensions(
  homeRoutes: _tabs,
  guestLocation: AppPageRoute.home,
  openRoutes: const ['/offers', '/product/:id'],
  routes: [_page('/product/:id', 'product'), _page('/checkout', 'checkout')],
);

/// The system handing over a link: when there is a router, before any page.
class _LinkAtStart extends FlutterBaseIntegration {
  const _LinkAtStart(this.link);

  final String link;

  @override
  String get name => 'Link';

  @override
  Future<void> onStarted(GetIt di) async {
    expect(di<AuthenticationCubit>().sessionChecked, isFalse);
    di<GoRouter>().go(link);
  }
}

/// An app that lets people in before they sign in, with its own home, and one
/// with its own sign-in: on the real app, as `main()` runs it.
void main() {
  final app = WholeApp()..install();

  setUp(pendingLocation.clear);
  tearDown(() => activeIntegrations = const []);

  GoRouter router() => di<GoRouter>();
  String visible() => di.isRegistered<GoRouter>() ? routePatterns(router()).last : '';

  Future<void> fillIn(WidgetTester tester) async {
    await tester.enterText(find.byType(EditableText).first, 'alice@example.com');
    await tester.enterText(find.byType(EditableText).last, 'password123');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('login.submit')));
    await tester.tap(find.byKey(const Key('login.submit')));
  }

  testWidgets('a guest looks around, signs in at the checkout, and lands on it', (tester) async {
    appExtensions = _guestShop;
    await app.start(tester);
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop, without signing in');
    expect(find.text('shop'), findsOneWidget);

    unawaited(router().push('/product/7'));
    await app.until(tester, () => visible() == '/product/:id', 'a product');
    unawaited(router().push('/checkout'));
    await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
    await fillIn(tester);
    await app.until(tester, () => visible() == '/checkout', 'the checkout');

    // Signing out leaves nothing of the account on screen, pushed or not.
    router().go(AppPageRoute.home);
    unawaited(router().push('/checkout'));
    await app.until(tester, () => visible() == '/checkout', 'the checkout, pushed');
    di<AuthenticationCubit>().setUnauthenticated();
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop again');
    expect(find.text('checkout'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('a guest who turns away from signing in is not sent there later', (tester) async {
    appExtensions = _guestShop;
    await app.start(tester);
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop');
    unawaited(router().push('/checkout'));
    await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
    expect(pendingLocation.value, '/checkout');

    await tester.ensureVisible(find.byKey(const Key('login.guest')));
    await tester.tap(find.byKey(const Key('login.guest')));
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop again');
    expect(pendingLocation.value, isNull);

    unawaited(router().push(AppPageRoute.login));
    await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
    await fillIn(tester);
    await app.until(tester, () => di<AuthenticationCubit>().state is AuthenticatedState, 'signed in');
    await app.until(tester, () => visible() == AppPageRoute.home, 'home, not the checkout');
    await app.stop(tester);
  });

  testWidgets('a link opens its page at a cold start, once the session is known', (tester) async {
    appExtensions = _guestShop;
    Future<void> startFromLink(String link) async {
      activeIntegrations = [_LinkAtStart(link)];
      await app.start(tester);
    }

    await startFromLink('/product/7');
    await app.until(tester, () => visible() == '/product/:id', 'the product, as a guest');
    expect(pendingLocation.value, isNull);
    router().pop();
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop, on the way back');
    await app.stop(tester);

    await startFromLink('/checkout');
    await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
    await fillIn(tester);
    await app.until(tester, () => visible() == '/checkout', 'the checkout');
    await app.stop(tester);

    // Signed in from last time: the open page belongs to a known user.
    await startFromLink('/product/7');
    await app.until(tester, () => visible() == '/product/:id', 'the product');
    expect(di<AuthenticationCubit>().state, isA<AuthenticatedState>());
    await app.stop(tester);
  });

  testWidgets('links opened while the app runs: each opens, each has a way back', (tester) async {
    appExtensions = _guestShop;
    await app.start(tester);
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop');
    // As the bootstrap does for a link and for a notification.
    void open(String link) => openLink(
      router(),
      link,
      di<AuthenticationCubit>(),
      openPaths: {..._guestShop.openRoutes, AppPageRoute.home},
      guestLocation: AppPageRoute.home,
    );
    Future<void> openAndReturn(String link, String pattern) async {
      open(link);
      await app.until(tester, () => visible() == pattern, link);
      router().pop();
      await app.until(tester, () => visible() == AppPageRoute.home, 'the shop, back from $link');
    }

    // From the home page twice: the router is there already.
    await openAndReturn('/product/7', '/product/:id');
    await openAndReturn('/product/8', '/product/:id');
    // From elsewhere, on top of a pushed page too.
    router().go('/offers');
    await app.until(tester, () => visible() == '/offers', 'the offers');
    await openAndReturn('/product/9', '/product/:id');
    open('/product/7');
    await app.until(tester, () => visible() == '/product/:id', 'a product');
    await openAndReturn('/product/8', '/product/:id');

    open('/checkout');
    await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
    await fillIn(tester);
    await app.until(tester, () => visible() == '/checkout', 'the checkout');
    router().pop();
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop');
    await openAndReturn('/checkout', '/checkout');
    await openAndReturn('/checkout', '/checkout');
    await app.stop(tester);
  });

  testWidgets('a guest refused by the server stays a guest, on the same page', (tester) async {
    appExtensions = _guestShop;
    await app.start(tester);
    await app.until(tester, () => visible() == AppPageRoute.home, 'the shop');
    router().go('/offers');
    await app.until(tester, () => visible() == '/offers', 'the offers');

    // Asked twice: before any session, and after one ended.
    for (var round = 0; round < 2; round++) {
      Object? answer;
      unawaited(
        di<IRestClient>().getDio().get<dynamic>('/v1/users/1').then<void>(
          (r) => answer = r,
          onError: (Object e) => answer = e,
        ),
      );
      await app.until(tester, () => answer != null, 'the answer');
      expect(answer, isA<DioException>().having((e) => e.response?.statusCode, 'status', 401));
      expect((answer! as DioException).error, isNot(isA<UnauthorizedException>()), reason: 'no session expired');
      expect(visible(), '/offers');
      if (round == 0) {
        unawaited(router().push(AppPageRoute.login));
        await app.until(tester, () => visible() == AppPageRoute.login, 'the sign-in page');
        await fillIn(tester);
        await app.until(tester, () => visible() == AppPageRoute.home, 'home');
        await app.until(tester, () => di<AuthenticationCubit>().state is AuthenticatedState, 'signed in');
        unawaited(di<IAuthRepository>().logout());
        await app.until(tester, () => di<AuthenticationCubit>().state is UnAuthenticationState, 'signed out');
        router().go('/offers');
        await app.until(tester, () => visible() == '/offers', 'the offers, as a guest again');
      }
    }
    await app.stop(tester);
  });

  testWidgets("an app's own sign-in page opens a full session", (tester) async {
    Result<User>? result;
    appExtensions = AppExtensions(
      authRoutes: [
        GoRoute(
          path: AppPageRoute.login,
          builder: (_, _) => Scaffold(
            body: TextButton(
              onPressed: () async {
                // The app's own backend call, whatever it is.
                final answer = await di<IRestClient>().getDio().post<Map<String, dynamic>>(
                  '/v1/auth/login',
                  data: {'email': 'alice@example.com', 'password': 'password123'},
                );
                final data = answer.data!['data'] as Map<String, dynamic>;
                result = await di<ISessionStarter>().start(
                  NewSession(
                    userId: data['id'] as int,
                    accessToken: data['access_token'] as String,
                    refreshToken: data['refresh_token'] as String,
                  ),
                );
              },
              child: const Text('own sign-in'),
            ),
          ),
        ),
      ],
      homeRoutes: _tabs,
    );
    await app.start(tester);
    await app.until(tester, () => find.text('own sign-in').evaluate().isNotEmpty, 'its sign-in page');
    await tester.tap(find.text('own sign-in'));
    await app.until(tester, () => visible() == AppPageRoute.home, 'its home');
    expect(result!.isSuccess, isTrue);
    expect(find.text('shop'), findsOneWidget);
    final user = (di<AuthenticationCubit>().state as AuthenticatedState).user;
    expect(
      await di<LocalStorage>().read<String>(StorageKey.outboxAccount),
      OutboxAccount.accountForUser(user.id),
      reason: 'offline writes belong to the account',
    );

    await app.stop(tester);
    await app.start(tester);
    await app.until(tester, () => visible() == AppPageRoute.home, 'home with the stored session');
    await app.stop(tester);
  });

  testWidgets('a home without the path the base opens is reported at the start', (tester) async {
    appExtensions = AppExtensions(homeRoutes: [_page('/start', 'start')]);
    await app.start(tester);
    await app.until(tester, () => find.byType(BootstrapErrorApp).evaluate().isNotEmpty, 'the error screen');
    expect(app.log.lines.join('\n'), contains('AppExtensions.homeRoutes: no route has the path /home/main'));
    await app.stop(tester);
  });
}
