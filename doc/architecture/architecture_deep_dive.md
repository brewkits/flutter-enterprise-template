# Architecture Overview

This repository is a Melos-managed Flutter monorepo. The package layout separates the app shell, shared contracts and infrastructure, reusable UI, and feature implementations.

## Main areas

- `apps/flutter_base_app` composes the application, routes, dependency injection, and platform configuration.
- `packages/core` contains shared domain types, errors, contracts and base presentation support, and three packages with the implementations: `core_network`, `core_storage` and `core_utils`. They import only downwards ([ADR-022](../adr/022-flutter-base-core-is-split.md)).
- `packages/flutter_base_core` contains localization, services, server-driven UI and the DI module, and exports the three packages above under their old paths.
- `packages/flutter_base_ui` contains reusable widgets, themes, and UI utilities.
- `packages/features` contains feature packages such as authentication, home, settings, and splash.

Check each package's `pubspec.yaml` to see its actual dependencies. Package boundaries help make dependencies explicit; they do not prevent a package from depending on another package if that dependency is declared.

## Dependency direction

The app shell composes feature packages and shared packages. Features should depend on shared contracts or supported public interfaces rather than another feature's private implementation. Keep infrastructure details behind interfaces where that improves testing or allows implementations to change.

The repository includes architecture checks and generated dependency-injection modules. Run the documented generation and analysis commands after changing package registrations or boundaries.

## State and side effects

Presentation state uses `flutter_bloc`. Use state for durable screen data and the project's effect relay for one-time UI actions. Repositories and services own data access and cross-screen state where appropriate.

## Networking and storage

The shared core configures the Dio clients, interceptors, local database, and secure-storage abstraction. See [Networking and mock services](networking_and_mocking.md), [Database schema](database_schema.md), and [Security and privacy](../audits/security_and_privacy.md) for implementation details and limitations.

## Adding a feature

Follow the [feature creation guide](modular_feature_creation_guide.md), then update app dependencies, route composition, and generated DI as required. Shared manifests and router composition are common integration points and can still produce merge conflicts.
