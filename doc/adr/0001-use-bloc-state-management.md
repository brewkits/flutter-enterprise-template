# ADR-0001: Use BLoC and Cubit for presentation state

**Status:** Accepted
**Date:** 2026-04-09

## Context

The app needs a consistent way to represent screen state and test user-driven transitions.

## Decision

Use `flutter_bloc`. Prefer Cubit for direct operations and straightforward state transitions. Use BLoC when event transformation or explicit event concurrency is needed. Do not add another state-management package without documenting the use case and migration impact.

## Consequences

- State transitions can be tested without rendering the full widget tree.
- The project has conventions and shared base classes that new features should follow where appropriate.
- Some screens may need more structure than a local `ValueNotifier` or widget state; use the simplest suitable option within the existing architecture.
- The choice does not by itself guarantee test coverage, performance, or consistency.

## Alternatives considered

Provider, Riverpod, and GetX were considered. This repository standardizes on `flutter_bloc` to avoid multiple competing patterns. This is a project consistency decision, not a claim that the alternatives are unsuitable in general.

## References

- [BLoC and Cubit guidelines](../guidelines/coding_guidelines_bloc_cubit.md)
