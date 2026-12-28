# Troubleshooting

## Generated files are missing

Bootstrap the workspace and run the repository's code-generation script from the root. Check the Melos scripts and package `build.yaml` files for the current command and generators.

## Environment configuration is missing

Run `bash tools/setup_env.sh` to create local environment files from the checked-in example. Confirm the generated files exist in both app and core environment directories. Do not fill them with production credentials or commit local copies.

## Firebase initialization fails

Confirm that placeholder configuration was created for local builds or that the correct native Firebase files are supplied for the selected flavor. Check the app identifier and project configuration. Never use production data to test a local build.

## Dependency injection reports an unregistered type

Check the registration annotation, package dependencies, micro-package module, and app-level composition. Regenerate code after changing registrations, then verify the package is included in the app shell.

## Requests fail or repeat

Check the active base URL and flavor, connectivity state, TLS policy, request headers, HMAC configuration, retry behavior, and token refresh path. Use sanitized debug logs and synthetic request data. Do not disable TLS checks in production.

## Database migration fails

Check the current and target schema versions, migration registration, and whether the migration handles existing data. Test an upgrade from the affected schema rather than only testing a fresh database.

## Tests or builds differ from CI

Compare Flutter/Dart versions, platform toolchains, environment setup, generated files, and the exact failing command. Reproduce in a clean checkout before changing caches or deleting local data.
