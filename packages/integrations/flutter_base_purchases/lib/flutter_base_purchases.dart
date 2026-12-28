/// Store subscriptions for flutter_base.
library;

import 'dart:async';

import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/di/di.dart' as base;
import 'package:flutter_base_purchases/src/in_app_purchase_store.dart';
import 'package:flutter_base_purchases/src/paywall_cubit.dart';
import 'package:flutter_base_purchases/src/paywall_page.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';
import 'package:flutter_base_purchases/src/purchases_config.dart';
import 'package:flutter_base_purchases/src/subscription_cubit.dart';
import 'package:flutter_base_purchases/src/subscription_repository.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

export 'src/entitlement.dart' show Entitlement;
export 'src/in_app_purchase_store.dart' show InAppPurchaseStore;
export 'src/purchase_store.dart';
export 'src/purchases_config.dart' show PurchasesConfig;
export 'src/subscription_cubit.dart' show PurchasePhase, SubscriptionCubit, SubscriptionState;

/// The paywall's path.
const String paywallPath = '/subscription';

/// The paywall, for `AppExtensions.routes`. Needs a signed-in user: a
/// purchase belongs to an account.
final List<RouteBase> purchasesRoutes = [
  GoRoute(
    path: paywallPath,
    builder: (_, _) => PaywallPage(
      cubit: base.di<PaywallCubit>(),
      config: base.di<PurchasesConfig>(),
      storeId: base.di<PurchaseStore>().id,
    ),
  ),
];

/// Adds [SubscriptionCubit], and the paywall behind [purchasesRoutes].
///
/// The backend decides what is paid for: see
/// doc/architecture/subscriptions.md for the two endpoints it needs.
class PurchasesIntegration extends FlutterBaseIntegration {
  const PurchasesIntegration(this.config, {this.store});

  final PurchasesConfig config;

  /// Another store in place of the phone's, for tests.
  final PurchaseStore Function()? store;

  @override
  String get name => 'Purchases';

  @override
  Future<void> registerDependencies(GetIt di) async {
    di
      ..registerLazySingleton<PurchasesConfig>(() => config)
      ..registerLazySingleton<PurchaseStore>(store ?? InAppPurchaseStore.new)
      ..registerLazySingleton<SubscriptionCubit>(
        () => SubscriptionCubit(
          di<PurchaseStore>(),
          SubscriptionRepository(
            SubscriptionRemoteDataSource(di<IRestClient>()),
          ),
          di<AuthenticationCubit>(),
          di<LocalStorage>(),
        ),
        dispose: (cubit) => cubit.close(),
      )
      ..registerLazySingleton<IStoreSubscription>(() => di<SubscriptionCubit>())
      ..registerFactory<PaywallCubit>(
        () => PaywallCubit(
          di<PurchaseStore>(),
          di<SubscriptionCubit>(),
          config.productIds,
        ),
      );
  }

  /// Not in [registerDependencies], which also runs in the background
  /// isolate.
  @override
  Future<void> onStarted(GetIt di) async => unawaited(di<SubscriptionCubit>().start());
}
