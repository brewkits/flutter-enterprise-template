# Getting CI and releases running

The checks need nothing but a repository with GitHub Actions; a public one
gets standard runners for free. Releases need the secrets below, which only
the repository owner can add.

## 1. The checks

`ci.yml` runs on every push to `main` and every pull request. In a private
repository `build_ios` (macOS, 10 times the Linux rate) and `integration_test`
(an Android emulator) use the most minutes; limit them to `main` if that
matters (`if: github.event_name != 'pull_request'`).

The same checks locally, with the pinned Flutter (3.44.9):

```bash
melos bootstrap
bash tools/setup_env.sh
(cd packages/flutter_base_core && dart run build_runner build --delete-conflicting-outputs)
melos run gen
melos run analyze
melos run check:architecture
melos run test:all
melos run test:goldens
melos run test:mock_server
```

(The `flutter_base_core` build runs first because `melos run gen` alone
fails on a fresh clone: envied resolves `environment/.env` from the
workspace root.)

## 2. Secrets the workflows read

Add them under `https://github.com/<owner>/<repository>/settings/secrets/actions`
(or as organization secrets limited to this repository). Never commit them.

### `ci.yml` (every push and PR)

| Secret | Needed for | If missing |
|---|---|---|
| `CODECOV_TOKEN` | Coverage upload | Upload step fails or is skipped; tests still run. |

### `release_production.yml` (on a `v*` tag), Android

| Secret | What it holds |
|---|---|
| `ENV_PRODUCTION` | The whole production `.env` (`env=production`, real `apiUrl`, keys). |
| `GOOGLE_SERVICES_JSON_B64` | `base64 -i google-services.json` of the production Firebase app. |
| `ANDROID_KEYSTORE_B64` | `base64 -i upload-keystore.jks`. |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Keystore credentials. |
| `FIREBASE_APP_ID_ANDROID`, `FIREBASE_SERVICE_ACCOUNT` | Optional: Dart symbol upload to Crashlytics. |

The workflow refuses to build without a real production config and pinned
certificates (`tools/check_build_env.dart`, `tools/check_ssl_config.dart
--release`). Put the production certificate fingerprints in the env before
the first tag: `melos run get:ssl:fingerprint` prints them for a host.

### `cd.yml` (run by hand)

Test builds for Firebase App Distribution, and production iOS for TestFlight.
It uses the Android secrets above and:

| Secret | What it holds |
|---|---|
| `ENV_DEV`, `ENV_QC`, `ENV_STAGING` | The whole `.env` of that flavor, like `ENV_PRODUCTION`. |
| `GOOGLE_SERVICE_INFO_PLIST_B64` | base64 of the iOS `GoogleService-Info.plist`. |
| `FIREBASE_APP_ID_ANDROID`, `FIREBASE_APP_ID_IOS`, `FIREBASE_SERVICE_ACCOUNT` | Firebase App Distribution. The service account needs the App Distribution Admin role. |
| `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64` | iOS signing. The profile must match: ad hoc for App Distribution, App Store for TestFlight. |
| `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_B64` | App Store Connect API key (`base64 -i AuthKey_XXX.p8`) for TestFlight. |

A `v*` tag starts `release_production.yml` only.

## 3. Checklist for the owner

- [ ] `ci.yml` is green on `main`.
- [ ] `ci.yml` secret added (Codecov).
- [ ] `release_production.yml` secrets added, real SSL pins in `ENV_PRODUCTION`.
- [ ] First release run done on a fork or a pre-release tag.
