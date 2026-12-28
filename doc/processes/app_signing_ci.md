# App Signing in CI

Signing keys and store credentials are release secrets. Keep them in a protected CI secret store or a managed signing service; never commit them or print their contents in logs.

## Android

- Store the upload keystore, passwords, and key alias as protected secrets.
- Materialize the keystore only for the signing job, with restrictive file permissions.
- Verify the application ID, signing configuration, version, and artifact before upload.
- Delete temporary key files when the job finishes.

## iOS

- Use the organization's approved certificate and provisioning-profile workflow.
- Restrict access to certificates, private keys, App Store Connect credentials, and API keys.
- Verify bundle identifier, team, entitlements, provisioning profile, and export method.
- Avoid storing signing material in a developer workspace or build artifact.

## CI controls

- Limit release secrets to trusted branches and protected environments.
- Do not expose secrets to untrusted pull-request code.
- Rotate credentials after suspected exposure and document the rotation owner.
- Periodically verify that signing artifacts and backups have controlled access.

For Android every workflow calls `tools/setup_android_signing.sh`, which writes
`android/release.jks` and `android/key.properties` (both gitignored). For iOS,
`tools/setup_ios_signing.sh` installs the certificate in a keychain of its own
and the profile where Xcode and Flutter look, and writes `ios/Flutter/LocalSigning.xcconfig`
(gitignored) with the team, profile and certificate it read from them. No Team
ID needs to be entered anywhere. `--remove` deletes all of them.

On a developer's Mac Xcode signs automatically. To run on an iPhone, put
`DEVELOPMENT_TEAM = <your Team ID>` in `ios/Flutter/LocalSigning.xcconfig`.
Leave Signing & Capabilities in Xcode alone: it writes its choice into the
project, where it wins over CI's.

A signed iOS build of the reference app has not been made yet: it needs an
Apple Developer account. What was checked is that Xcode sees the team,
profile and certificate for every flavor once the script has run.

Check the active CI and Fastlane configuration for the exact variables and lanes used by this repository.
