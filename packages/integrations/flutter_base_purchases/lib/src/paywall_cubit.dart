import 'dart:async';

import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_error/core_error.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';
import 'package:flutter_base_purchases/src/subscription_cubit.dart';

/// The plans on sale, and what the user does with them.
class PaywallCubit extends BaseCubit<List<StoreProduct>> {
  PaywallCubit(this._store, this.subscription, this._productIds) {
    _notices = subscription.notices.listen((code) {
      dispatchEffect(
        ShowToastEffect(
          message: '',
          type: switch (code) {
            ApiCode.subscriptionActive => ToastType.success,
            ApiCode.purchasePending || ApiCode.purchaseBeingConfirmed || ApiCode.nothingToRestore => ToastType.info,
            _ => ToastType.error,
          },
          errorData: ErrorMessage(message: '', apiCode: code),
        ),
      );
    });
  }

  final PurchaseStore _store;
  final SubscriptionCubit subscription;

  /// In the order they are shown.
  final List<String> _productIds;
  late final StreamSubscription<ApiCode> _notices;

  Future<void> load() => requestData(
    request: () async {
      var products = const <StoreProduct>[];
      try {
        if (await _store.isAvailable()) products = await _store.products(_productIds.toSet());
      } on Object catch (e) {
        Log.w('Paywall: the store did not list the plans', error: e);
      }
      if (products.isEmpty) throw ApiException(message: '', code: ApiCode.storeUnavailable);
      return [
        for (final id in _productIds) ...products.where((p) => p.id == id),
      ];
    },
  );

  @override
  Future<void> close() async {
    await _notices.cancel();
    return super.close();
  }
}
