# Release Process

This page is about shipping an **app**. Releasing the flutter_base
**packages** that apps depend on is in
[releasing_the_library.md](releasing_the_library.md).

Release details depend on the configured CI workflows and store accounts. Verify commands and required secrets in the current workflow files before each release.

## Before release

- Check on real Android and iOS phones what tests cannot show: background sync, push, biometrics, permissions, deep links and an upgrade over the previous version.
- Make sure CI runs and the secrets exist: [ci_and_release_setup.md](ci_and_release_setup.md).

- Confirm the target version, build number, flavor, bundle identifiers, and endpoint configuration.
- Review dependency and changelog changes.
- Run the required analysis, tests, code generation checks, and platform builds.
- Confirm production TLS pins, Firebase configuration, permissions, and signing credentials.
- Verify that no debug endpoints, test accounts, local configuration, or sensitive logs are included.
- Confirm migration compatibility and a rollback or forward-fix plan.

## Build and distribute

Use the repository's release workflow or the documented Fastlane lane for the target platform. Protect signing and store credentials in CI secrets. Check the produced artifact's application identifiers, version, flavor, and signing identity before upload.

### Android production workflow (`.github/workflows/release_production.yml`)

Pushing a `v*` tag runs it. It needs these repository secrets:

| Secret | What it holds |
|---|---|
| `ENV_PRODUCTION` | The full production `.env` (`env=production`, real `apiUrl`, keys). Written with `tools/setup_env.sh`. |
| `GOOGLE_SERVICES_JSON_B64` | base64 of the production `google-services.json`. |
| `ANDROID_KEYSTORE_B64` | base64 of the upload keystore (`.jks`). |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Keystore credentials. |
| `FIREBASE_APP_ID_ANDROID`, `FIREBASE_SERVICE_ACCOUNT` | Optional: upload Dart symbols to Crashlytics. |

The workflow stops before building when:

- `tools/check_build_env.dart --flavor production` fails. The app takes its flavor from `env=` in the `.env`, not from `--flavor`, so this is what keeps a dev config out of a production build.
- `tools/check_ssl_config.dart --release` finds no pinned fingerprints. `RestClient` refuses every connection while the list is empty.
- A signing or Firebase secret is missing (an unsigned or sample-config build is never produced).

Release builds are obfuscated (`--obfuscate --split-debug-info`). The Dart symbols are kept as a workflow artifact for 90 days; keep a copy for as long as the release is in users' hands, or crash stack traces cannot be read. The Crashlytics Gradle plugin uploads the R8 mapping file during the Android release build.

## After release

- Monitor crash, API, and rollout signals that are configured for the application.
- Record the release commit, artifact versions, and any incidents.
- Keep a rollback or hotfix path available.
- Remove temporary release credentials or access when they are no longer needed.
