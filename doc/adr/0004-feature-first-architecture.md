# ADR-0004: Organize application code by feature packages

**Status:** Accepted
**Date:** 2026-04-09

## Context

The codebase needs boundaries that keep related presentation, domain, and data code together while allowing shared platform capabilities to be reused.

## Decision

Organize the app shell, shared core packages, UI package, and feature packages under `apps/` and `packages/`. A feature owns its implementation details. Shared contracts and genuinely reusable infrastructure belong in shared packages. Avoid direct imports into another feature's implementation.

## Consequences

- Package boundaries make dependencies explicit and support focused testing.
- Adding a feature still requires integration in app manifests, dependency injection, and routing.
- A monorepo does not eliminate merge conflicts; shared configuration files can still be edited concurrently.
- Architecture checks and code review are needed to keep boundaries meaningful.

## References

- [Architecture overview](../architecture/architecture_deep_dive.md)
- [Feature creation guide](../architecture/modular_feature_creation_guide.md)
