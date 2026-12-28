# ADR-0003: Use Injectable for dependency registration

**Status:** Accepted
**Date:** 2026-04-09

## Context

The monorepo contains app-level services and feature packages. Manual registration can become difficult to maintain as the dependency graph grows.

## Decision

Use `get_it` with `injectable` code generation. Features expose their registrations through generated micro-package modules, and the app composes those modules during startup. Dependencies should be registered behind interfaces when callers need an implementation boundary.

## Consequences

- Registration is generated from annotations, so code generation must run after relevant changes.
- Startup composition remains an app-shell responsibility.
- Generated files are derived artifacts; do not edit them by hand.
- Dependency injection does not replace ownership, lifecycle, or error-handling decisions.

## Alternatives considered

Manual factories and other service locators were considered. The project uses generated `get_it` registration for consistency with its current package setup.
