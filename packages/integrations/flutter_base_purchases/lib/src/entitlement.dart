import 'package:equatable/equatable.dart';

/// What the signed-in user has paid for, as the backend says.
class Entitlement extends Equatable {
  const Entitlement({
    required this.accountToken,
    this.active = false,
    this.productId,
    this.expiresAt,
    this.willRenew = false,
  });

  factory Entitlement.fromJson(Map<String, dynamic> json) => Entitlement(
    accountToken: json['account_token'] as String,
    active: json['active'] as bool? ?? false,
    productId: json['product_id'] as String?,
    expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
    willRenew: json['will_renew'] as bool? ?? false,
  );

  /// The opaque id the app gives the store when this user buys. A UUID.
  final String accountToken;
  final bool active;
  final String? productId;

  /// The end of the paid time, with any grace period the backend grants.
  final DateTime? expiresAt;
  final bool willRenew;

  bool isActiveAt(DateTime now) => active && (expiresAt?.isAfter(now) ?? true);

  Map<String, dynamic> toJson() => {
    'account_token': accountToken,
    'active': active,
    'product_id': productId,
    'expires_at': expiresAt?.toUtc().toIso8601String(),
    'will_renew': willRenew,
  };

  @override
  List<Object?> get props => [
    accountToken,
    active,
    productId,
    expiresAt,
    willRenew,
  ];
}
