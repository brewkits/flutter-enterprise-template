/// Stateful fake backend for proving flutter_base's resilience properties.
library;

export 'src/auth.dart' show AuthService, AuthSession, MockUser, SigningKey, TokenPair;
export 'src/billing.dart' show Billing, StoreSubscription;
export 'src/chaos.dart' show ChaosState;
export 'src/config.dart' show ServerConfig;
export 'src/envelope.dart' show ApiFailure, Codes, errorBody, okBody;
export 'src/hmac_verifier.dart' show HmacVerifier;
export 'src/idempotency.dart' show IdempotencyStore;
export 'src/identity.dart' show Identity, IdentityProviders;
export 'src/jwt.dart' show Jwt;
export 'src/ledger.dart' show Account, Ledger, Txn, minorUnitsFor;
export 'src/server.dart' show ApiRoute, MockServer, kApiRoutes;
export 'src/shop.dart' show MenuItem, Shop, ShopCodes, ShopEvent, ShopOrder;
