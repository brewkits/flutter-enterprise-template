#!/usr/bin/env bash
# Writes the (gitignored) Android signing config from CI secrets.
#
#   ANDROID_KEYSTORE_B64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD
#   tools/setup_android_signing.sh
#
# Shared by every CI file. Each had its own copy, and all of them put the
# keystore where Gradle does not look: build.gradle.kts resolves `storeFile`
# against android/. Refuses to replace an existing key.properties, so it
# cannot overwrite a developer's own.
set -euo pipefail

ANDROID_DIR="$(cd "$(dirname "$0")/.." && pwd)/apps/flutter_base_app/android"

for v in ANDROID_KEYSTORE_B64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD; do
  if [ -z "${!v:-}" ]; then
    echo "ERROR: $v is not set; the release would be unsigned." >&2
    exit 1
  fi
done
if [ -e "$ANDROID_DIR/key.properties" ]; then
  echo "ERROR: $ANDROID_DIR/key.properties already exists; not replacing it." >&2
  exit 1
fi

umask 077
printf '%s' "$ANDROID_KEYSTORE_B64" | base64 --decode > "$ANDROID_DIR/release.jks"
{
  echo "storeFile=release.jks"
  echo "storePassword=$ANDROID_KEYSTORE_PASSWORD"
  echo "keyAlias=$ANDROID_KEY_ALIAS"
  echo "keyPassword=$ANDROID_KEY_PASSWORD"
} > "$ANDROID_DIR/key.properties"
echo "signing: wrote release.jks and key.properties in $ANDROID_DIR"
