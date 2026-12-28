import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_mock_server/mock_server.dart' show Billing;
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_purchases/src/paywall_cubit.dart';
import 'package:flutter_base_purchases/src/paywall_page.dart';
import 'package:flutter_base_purchases/src/subscription_repository.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'fake_store.dart';

class _Repository extends Fake implements SubscriptionRepository {
  Entitlement answer = const Entitlement(accountToken: 't');

  @override
  Future<Result<Entitlement>> entitlement() async => Result.success(answer);

  @override
  Future<Result<Entitlement>> redeem(
    String storeId,
    StorePurchase purchase,
  ) async => Result.success(
    answer = Entitlement(
      accountToken: 't',
      active: true,
      willRenew: true,
      expiresAt: DateTime(2099, 3, 4),
    ),
  );
}

class _RestClient extends Fake implements IRestClient {}

void main() {
  late FakeStore store;
  late SubscriptionCubit subscription;
  late _Repository repository;

  setUp(() {
    store = FakeStore(Billing());
    repository = _Repository();
  });

  /// In the test's own time, not in setUp: its futures would never end.
  void create() {
    final auth = AuthenticationCubit(SessionRepository(TokenCache()))
      ..setAuthenticated(const CoreUser(id: 1, email: '', name: ''));
    subscription = SubscriptionCubit(
      store,
      repository,
      auth,
      InMemoryLocalStorage(),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    AppTheme theme = AppTheme.light,
    Size size = const Size(360, 640),
    double scale = 1,
    TextDirection direction = TextDirection.ltr,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    create();
    await subscription.start();
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: theme.toAppThemeData().toThemeData(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: direction, child: child!),
        ),
        home: PaywallPage(
          cubit: PaywallCubit(store, subscription, ['pro_month', 'pro_year']),
          storeId: 'google_play',
          config: PurchasesConfig(
            productIds: const ['pro_month', 'pro_year'],
            termsUrl: 'https://example.com/terms',
            privacyUrl: 'https://example.com/privacy',
            header: (_) => const Text('Everything, on every device'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows each plan with its price and period, buys the chosen one, then shows it',
    (tester) async {
      await pump(tester);
      expect(find.textContaining(r'$4.99 per month'), findsOneWidget);
      expect(find.textContaining(r'$49.99 per year'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Pro, monthly')).dy,
        lessThan(tester.getTopLeft(find.text('Pro, yearly')).dy),
        reason: "the app's order, not the store's",
      );
      await tester.tap(find.text('Pro, yearly'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('paywall.subscribe')));
      await tester.tap(find.byKey(const Key('paywall.subscribe')));
      await tester.pumpAndSettle();
      expect(store.finished, hasLength(1));
      expect(store.billing.purchases.values.single.productId, 'pro_year');
      expect(find.text('Renews on March 4, 2099'), findsOneWidget);
      expect(find.byKey(const Key('paywall.subscribe')), findsNothing);
      expect(find.byKey(const Key('paywall.manage')), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    },
  );

  testWidgets('no store: says so, and can be tried again', (tester) async {
    store.available = false;
    await pump(tester);
    // On the page, and as the usual message.
    expect(find.textContaining('store is not available'), findsWidgets);
    store.available = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Pro, monthly'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  for (final (name, theme, size, scale, direction, locale) in [
    (
      'light',
      AppTheme.light,
      const Size(360, 640),
      1.0,
      TextDirection.ltr,
      'en',
    ),
    ('dark', AppTheme.dark, const Size(360, 640), 1.0, TextDirection.ltr, 'vi'),
    (
      'double text',
      AppTheme.light,
      const Size(360, 640),
      2.0,
      TextDirection.ltr,
      'ja',
    ),
    (
      'right to left',
      AppTheme.light,
      const Size(360, 640),
      1.0,
      TextDirection.rtl,
      'en',
    ),
    (
      'tablet',
      AppTheme.dark,
      const Size(1180, 820),
      1.0,
      TextDirection.ltr,
      'en',
    ),
  ]) {
    testWidgets('can be read and used: $name', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        theme: theme,
        size: size,
        scale: scale,
        direction: direction,
        locale: Locale(locale),
      );
      for (var end = 0; end < 2; end++) {
        expect(tester.takeException(), isNull);
        for (final guideline in [
          androidTapTargetGuideline,
          iOSTapTargetGuideline,
          labeledTapTargetGuideline,
          textContrastGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline));
        }
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -2000),
        );
        await tester.pumpAndSettle();
      }
      semantics.dispose();
    });
  }

  test(
    'the integration registers one subscription for the app, and starts it only in the app',
    () async {
      final di = GetIt.asNewInstance()
        ..allowReassignment = true
        ..registerSingleton<IRestClient>(_RestClient())
        ..registerSingleton<AuthenticationCubit>(
          AuthenticationCubit(SessionRepository(TokenCache())),
        )
        ..registerSingleton<LocalStorage>(InMemoryLocalStorage())
        ..registerSingleton<IStoreSubscription>(const NoStoreSubscription());
      var stores = 0;
      final integration = PurchasesIntegration(
        const PurchasesConfig(
          productIds: ['pro_month'],
          termsUrl: '',
          privacyUrl: '',
        ),
        store: () {
          stores++;
          return store;
        },
      );
      await integration.registerDependencies(di);
      expect(
        stores,
        0,
        reason: 'the background sync must not wake the store up',
      );
      TestWidgetsFlutterBinding.ensureInitialized();
      await integration.onStarted(di);
      expect(stores, 1);
      expect(di<IStoreSubscription>(), same(di<SubscriptionCubit>()));
      final paywall = di<PaywallCubit>();
      await paywall.close();
      expect(di<SubscriptionCubit>().isClosed, isFalse);
      await di.reset();
    },
  );
}
