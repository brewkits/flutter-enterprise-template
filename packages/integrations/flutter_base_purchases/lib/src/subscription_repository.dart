import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:core_network_api/base_repository.dart';
import 'package:flutter_base_purchases/src/entitlement.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';

/// The backend's two endpoints (doc/architecture/subscriptions.md).
class SubscriptionRemoteDataSource extends BaseRemoteDataSource {
  SubscriptionRemoteDataSource(super.restClient);

  Future<Entitlement> entitlement() async {
    final result = await get('/v1/subscription');
    return Entitlement.fromJson(result.data as Map<String, dynamic>);
  }

  /// Not marked for the outbox: the store itself keeps a purchase that was
  /// not finished, also when the app is deleted.
  Future<Entitlement> redeem(String storeId, StorePurchase purchase) async {
    final result = await post(
      '/v1/subscription/purchases',
      data: {
        'store': storeId,
        'product_id': purchase.productId,
        'purchase_token': purchase.token,
      },
    );
    return Entitlement.fromJson(result.data as Map<String, dynamic>);
  }
}

class SubscriptionRepository extends BaseRepository {
  SubscriptionRepository(this._remote);

  final SubscriptionRemoteDataSource _remote;

  Future<Result<Entitlement>> entitlement() => executeApi(_remote.entitlement);

  Future<Result<Entitlement>> redeem(String storeId, StorePurchase purchase) =>
      executeApi(() => _remote.redeem(storeId, purchase));
}
