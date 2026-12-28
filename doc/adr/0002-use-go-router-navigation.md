# ADR-0002: Use GoRouter for app navigation

**Status:** Accepted
**Date:** 2026-04-09

## Context

The app needs declarative routing, nested navigation, and a shared place to configure route guards and deep links.

## Decision

Use `go_router` for app-level navigation. Keep route definitions with their feature where practical and compose them in the app router. Do not navigate from domain or data layers.

## Consequences

- Routes and navigation policy are discoverable in the presentation layer.
- Route changes require app-shell integration and may touch shared router files.
- Features should not assume that route names are a stable external API unless they are documented as such.

## Alternatives considered

Flutter's Navigator API and other routing packages remain viable choices. GoRouter is the selected project convention; evaluate major migrations against deep-linking, restoration, testing, and upgrade needs.

## References

- [GoRouter package](https://pub.dev/packages/go_router)
- [`app_router.dart`](../../packages/flutter_base_runtime/lib/router/app_router.dart)
