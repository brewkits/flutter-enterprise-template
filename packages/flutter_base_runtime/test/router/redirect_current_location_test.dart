import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// What `routerDelegate.currentConfiguration` holds while `redirect` runs —
/// the fact resolveAppRedirect relies on to tell a new navigation (a deep
/// link) from a refresh of the page already shown (logout).
void main() {
  testWidgets('redirect sees the page being left on a navigation, and the same '
      'page on a refresh', (tester) async {
    final seen = <(String, String)>[];
    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);
    GoRouter? router;
    router = GoRouter(
      initialLocation: '/login',
      refreshListenable: refresh,
      redirect: (_, state) {
        final current = router?.routerDelegate.currentConfiguration.uri.toString() ?? '';
        seen.add((state.uri.toString(), current));
        return null;
      },
      routes: [
        GoRoute(path: '/login', builder: (_, __) => const Text('login')),
        GoRoute(path: '/orders/:id', builder: (_, __) => const Text('order')),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    seen.clear();

    router.go('/orders/7?ref=push'); // a deep link while on /login
    await tester.pumpAndSettle();
    expect(seen.last, ('/orders/7?ref=push', '/login'));

    seen.clear();
    refresh.value++; // e.g. the session ended
    await tester.pumpAndSettle();
    expect(seen.last, ('/orders/7?ref=push', '/orders/7?ref=push'));
  });
}
