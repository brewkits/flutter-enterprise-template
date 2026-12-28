# ADR-005: Split authentication and profile repository contracts

**Status:** Accepted  
**Date:** 2026-04-13

## Context

Authentication and profile consumers need different operations. A single broad repository contract makes each consumer depend on methods outside its responsibility and increases mock setup in tests.

## Decision

Expose `IAuthRepository` and `IUserRepository` from `feature_auth_api`. The implementation in `feature_auth` can implement both contracts as well as the package's broader data-layer repository interface. Consumers should depend on the smallest contract that meets their needs.

## Consequences

- Presentation and use-case packages can depend on stable API contracts without importing the repository implementation.
- The implementation remains in the feature package and may coordinate shared storage or remote sources.
- Adding a method to one contract should not expand unrelated consumers' dependencies.
- Avoid downcasting an injected API contract to the concrete implementation or to a sibling contract.

## References

- [`IAuthRepository`](../../packages/features/feature_auth_api/lib/domain/repositories/i_auth_repository.dart)
- [`IUserRepository`](../../packages/features/feature_auth_api/lib/domain/repositories/i_user_repository.dart)
- [`UserRepositoryImpl`](../../packages/features/feature_auth/lib/data/repository/user_repository.dart)
