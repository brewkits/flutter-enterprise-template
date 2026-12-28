# ADR-008: Keep downloadable content separate from executable updates

**Status:** Accepted  
**Date:** 2026-04-27

## Context

The project needs to distinguish content and layout updates from changes to native or Dart application code. Store and platform policies may restrict downloading executable code after installation.

## Decision

Use server-driven UI and configuration for content or layout changes that can be safely represented as data. Ship executable behavior through normal application releases unless a platform-compliant mechanism has been reviewed and approved. This ADR does not authorize downloading and executing arbitrary code.

## Consequences

- Content updates remain constrained by the widgets and actions implemented in the app.
- New executable behavior generally requires an app release.
- Remote payloads require schema validation, compatibility handling, and safe fallbacks.
- Security review must cover payload authentication, rollback, and data exposure.

## Alternatives considered

Deferred components, web content, server-driven UI, and native modules have different platform and operational constraints. Evaluate each against current platform policies and the product's threat model before adoption.
