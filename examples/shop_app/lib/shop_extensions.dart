import 'package:core_domain/router/app_page_route.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart' show rootNavigatorKey;
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/bootstrap/app_bootstrap.dart' show runFlutterBaseBackgroundSync;
import 'package:go_router/go_router.dart';
import 'package:shop_app/cart_cubit.dart';
import 'package:shop_app/checkout_page.dart';
import 'package:shop_app/shop_api.dart';
import 'package:shop_app/shop_environment.dart';
import 'package:shop_app/shop_pages.dart';
import 'package:shop_app/sign_up_page.dart';

/// Everything that makes this app a shop. Nothing in `packages/` is edited.
final shopExtensions = AppExtensions(
  environment: ShopEnvironment.new,
  theme: (theme, base) => base.copyWith(
    primaryColor: const Color(0xFFB45309),
    primaryHoverColor: const Color(0xFF92400E),
  ),

  // People look around first. Only the checkout asks who they are.
  guestLocation: AppPageRoute.home,
  openRoutes: const [accountPath, signUpPath, AppPageRoute.settings],

  // Its own home, with tabs, in place of the base's.
  homeRoutes: [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => ShopTabs(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppPageRoute.home,
              builder: (_, _) => const ProductsPage(),
              // Below home, so there is a way back after signing in.
              routes: [
                GoRoute(
                  path: 'checkout',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (_, _) => const CheckoutPage(),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: accountPath, builder: (_, _) => const AccountPage())],
        ),
      ],
    ),
  ],

  // The base's sign-in page, with this shop's own sign-up below it.
  loginFooter: (context) => TextButton(
    onPressed: () => context.push(signUpPath),
    child: const Text('New here? Create an account'),
  ),
  routes: [GoRoute(path: signUpPath, builder: (_, _) => const SignUpPage())],

  registerDependencies: (di) async {
    di
      ..registerLazySingleton<ShopApi>(() => ShopApi(di<IRestClient>()))
      ..registerLazySingleton<CartCubit>(
        () => CartCubit(di(), di<SessionRepository>()),
        dispose: (cart) => cart.close(),
      );
  },
  storageKeys: const [CartCubit.storageKey],
  errorText: (code, locale) => switch (code) {
    ShopApi.soldOut => 'Somebody was faster: not enough of that is left.',
    ShopApi.emailTaken => 'This email already has an account. Sign in instead.',
    _ => null,
  },
  backgroundSync: shopBackgroundSync,
);

@pragma('vm:entry-point')
Future<bool> shopBackgroundSync(Map<String, dynamic>? input) =>
    runFlutterBaseBackgroundSync(input, extensions: shopExtensions);
