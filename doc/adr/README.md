# Architecture decision records

The records use two number series. The four-digit series (`0001` to `0006`)
holds the first, foundational decisions. The three-digit series (`001` onward)
holds the decisions made since, and new records continue it (next: `025`).
The files keep their numbers so that links and references in code, pull
requests and other docs stay valid; refer to a record by its file name.

## Foundations

| Record | Decision |
|---|---|
| [ADR-0001](0001-use-bloc-state-management.md) | BLoC and Cubit for presentation state |
| [ADR-0002](0002-use-go-router-navigation.md) | GoRouter for navigation |
| [ADR-0003](0003-distributed-dependency-injection.md) | Injectable for dependency registration |
| [ADR-0004](0004-feature-first-architecture.md) | Code organized by feature packages |
| [ADR-0005](0005-envied-secret-management.md) | Typed build configuration with Envied |
| [ADR-0006](0006-gitflow-branching-strategy.md) | Short-lived branches and reviewed pull requests |

## Since then

| Record | Decision |
|---|---|
| [ADR-001](001-effect-relay-over-event-bus.md) | EffectRelay for side effects instead of an event bus |
| [ADR-002](002-token-cache-in-memory-only.md) | Access-token cache kept in memory |
| [ADR-003](003-basecubit-withInitialData-constructor.md) | `BaseCubit.withInitialData()` instead of emitting in the constructor |
| [ADR-004](004-hmac-server-time-calibration.md) | Request-signing timestamps calibrated from API responses |
| [ADR-005](005-isp-repository-split.md) | Separate authentication and profile repository contracts |
| [ADR-006](006-stale-response-generation-counter.md) | Stale asynchronous responses discarded |
| [ADR-007](007-ssl-certificate-pinning.md) | Server certificate fingerprints pinned in production |
| [ADR-008](008-ota-module-federation-options.md) | Downloadable content kept separate from executable updates |
| [ADR-009](009-logsink-observability-bridge.md) | Application logs routed through a sink interface |
| [ADR-010](010-hmac-per-session-signing-keys.md) | API requests signed with a per-session key |
| [ADR-011](011-realtime-over-sse.md) | Realtime events over Server-Sent Events |
| [ADR-012](012-outbox-dependency-groups.md) | Outbox dependency groups |
| [ADR-013](013-outbox-delivery-notices.md) | Outbox delivery notices and writes that follow the outbox |
| [ADR-014](014-error-model.md) | One error model with stable codes |
| [ADR-015](015-optional-integrations.md) | Firebase, Sentry and device security as optional integrations |
| [ADR-016](016-public-api-snapshot.md) | Public API snapshot and version rules |
| [ADR-017](017-consent-before-telemetry.md) | Ask before sending analytics and crash reports |
| [ADR-018](018-public-key-pins-on-top-of-ca-checks.md) | Public-key pins, checked on top of the normal certificate checks |
| [ADR-019](019-session-end-and-account-scoped-outbox.md) | One way to end a session, and an outbox scoped to its account |
| [ADR-020](020-request-chain-order.md) | The order of the request chain, and what each interceptor owes the others |
| [ADR-021](021-validation-answers-with-codes.md) | Validation rules answer with error codes |
| [ADR-022](022-flutter-base-core-is-split.md) | `flutter_base_core` split into utils, storage and network |
| [ADR-023](023-social-login-and-purchases.md) | Social login and subscriptions as optional packages; the backend decides |
| [ADR-024](024-an-app-owns-its-home-and-sign-in.md) | An app owns its home and sign-in; guests; storage keys and error codes of its own |
| [ADR-025](025-turning-a-purpose-off.md) | Turning a purpose off empties its part of the outbox |
