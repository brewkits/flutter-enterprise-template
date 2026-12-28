#!/usr/bin/env bash
# Materialise the (gitignored) Firebase configs for CI/local builds.
#
#   GOOGLE_SERVICES_JSON_B64=<base64 google-services.json>      -> Android
#   GOOGLE_SERVICE_INFO_PLIST_B64=<base64 GoogleService-Info.plist> -> iOS
#   tools/setup_firebase_config.sh
#
# Without a secret (forks, external PRs, fresh clones) each file falls back to
# its clearly-marked sample (*.example) so the project still *compiles*;
# Firebase will not connect, which is fine for analyze/build verification but
# never for a distributable build. Set STRICT=1 to fail instead of falling back.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ANDROID_DIR="$ROOT/apps/flutter_base_app/android/app"
IOS_DIR="$ROOT/apps/flutter_base_app/ios/Runner"

# materialise <label> <target> <sample> <base64-or-empty>
materialise() {
  local label="$1" target="$2" sample="$3" b64="${4:-}"
  if [ -n "$b64" ]; then
    printf '%s' "$b64" | base64 --decode > "$target"
    echo "$label: written from secret"
  elif [ -f "$target" ]; then
    echo "$label: already present — leaving it untouched"
  elif [ "${STRICT:-0}" = "1" ]; then
    echo "ERROR: $label secret not set and STRICT=1" >&2
    exit 1
  else
    cp "$sample" "$target"
    echo "WARNING: $label: using SAMPLE placeholder (Firebase disabled)" >&2
  fi
}

materialise "google-services.json" \
  "$ANDROID_DIR/google-services.json" \
  "$ANDROID_DIR/google-services.json.example" \
  "${GOOGLE_SERVICES_JSON_B64:-}"

# iOS is only required when building iOS: in STRICT mode it is enforced only
# if the iOS secret is provided or REQUIRE_IOS=1, so Android-only release jobs
# don't need an iOS secret.
if [ -n "${GOOGLE_SERVICE_INFO_PLIST_B64:-}" ] || [ "${REQUIRE_IOS:-0}" = "1" ] || [ "${STRICT:-0}" != "1" ]; then
  materialise "GoogleService-Info.plist" \
    "$IOS_DIR/GoogleService-Info.plist" \
    "$IOS_DIR/GoogleService-Info.plist.example" \
    "${GOOGLE_SERVICE_INFO_PLIST_B64:-}"
fi
