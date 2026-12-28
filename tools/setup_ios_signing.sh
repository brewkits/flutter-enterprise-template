#!/usr/bin/env bash
# Installs the iOS signing certificate and profile from CI secrets on a CI Mac.
#
#   IOS_CERTIFICATE_BASE64 IOS_CERTIFICATE_PASSWORD IOS_PROVISIONING_PROFILE_BASE64
#   tools/setup_ios_signing.sh            install, in a keychain of its own
#   tools/setup_ios_signing.sh --remove   take it away again
#   tools/setup_ios_signing.sh --settings <profile> [<certificate name>]
#                                         only write the Xcode settings
#
# Xcode gets the team, the profile and the certificate through
# ios/Flutter/LocalSigning.xcconfig, which this writes.
#
# The profile must match the build: App Store for TestFlight, ad hoc for
# Firebase App Distribution.
set -euo pipefail

TMP="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
KEYCHAIN="$TMP/app-signing.keychain-db"
PROFILE="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/flutter_base_ci.mobileprovision"
# Where Xcode 15 and older look. Flutter looks only in the first one, for the
# profile to export the IPA with.
OLD_PROFILE="$HOME/Library/MobileDevice/Provisioning Profiles/flutter_base_ci.mobileprovision"
SETTINGS="$(cd "$(dirname "$0")/.." && pwd)/apps/flutter_base_app/ios/Flutter/LocalSigning.xcconfig"

# Tells Xcode to sign with profile $1 and certificate $2.
write_settings() {
  local plist name team
  plist="$(mktemp "$TMP/profile.XXXXXX")"
  security cms -D -i "$1" > "$plist" 2>/dev/null || true
  name="$(plutil -extract Name raw -o - "$plist" 2>/dev/null)" || name=""
  team="$(plutil -extract TeamIdentifier.0 raw -o - "$plist" 2>/dev/null)" || team=""
  rm -f "$plist"
  if [ -z "$name" ] || [ -z "$team" ]; then
    echo "ERROR: not a provisioning profile, or one without a name or team." >&2
    return 1
  fi
  cat > "$SETTINGS" <<EOF
// Written by tools/setup_ios_signing.sh.
CODE_SIGN_STYLE = Manual
DEVELOPMENT_TEAM = $team
PROVISIONING_PROFILE_SPECIFIER = $name
CODE_SIGN_IDENTITY = $2
CODE_SIGN_IDENTITY[sdk=iphoneos*] = $2
EOF
  echo "signing: Xcode signs with \"$name\", team $team"
}

if [ "${1:-}" = "--settings" ]; then
  [ -f "${2:-}" ] || { echo "ERROR: no such profile: ${2:-}" >&2; exit 64; }
  write_settings "$2" "${3:-Apple Distribution}"
  exit 0
fi

if [ "${1:-}" = "--remove" ]; then
  security delete-keychain "$KEYCHAIN" 2>/dev/null || true
  rm -f "$PROFILE" "$OLD_PROFILE" "$SETTINGS"
  exit 0
fi

for v in IOS_CERTIFICATE_BASE64 IOS_CERTIFICATE_PASSWORD IOS_PROVISIONING_PROFILE_BASE64; do
  if [ -z "${!v:-}" ]; then
    echo "ERROR: $v is not set; the build cannot be signed." >&2
    exit 1
  fi
done

umask 077
CERTIFICATE="$(mktemp "$TMP/certificate.XXXXXX")"
trap 'rm -f "$CERTIFICATE"' EXIT
printf '%s' "$IOS_CERTIFICATE_BASE64" | base64 --decode > "$CERTIFICATE"

PASSWORD="$(uuidgen)"
security create-keychain -p "$PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
security import "$CERTIFICATE" -P "$IOS_CERTIFICATE_PASSWORD" -f pkcs12 -k "$KEYCHAIN" -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -k "$PASSWORD" "$KEYCHAIN" > /dev/null
security list-keychains -d user -s "$KEYCHAIN" login.keychain-db

mkdir -p "$(dirname "$PROFILE")" "$(dirname "$OLD_PROFILE")"
printf '%s' "$IOS_PROVISIONING_PROFILE_BASE64" | base64 --decode > "$PROFILE"
cp "$PROFILE" "$OLD_PROFILE"
# The certificate's own name: older ones are "iPhone Distribution: ...".
IDENTITY="$(security find-identity -v -p codesigning "$KEYCHAIN" | sed -nE 's/.*"(.*)"/\1/p' | head -1)"
if [ -z "$IDENTITY" ]; then
  echo "ERROR: IOS_CERTIFICATE_BASE64 holds no valid signing certificate (expired, or without its key)." >&2
  exit 1
fi
write_settings "$PROFILE" "$IDENTITY"
echo "signing: certificate and profile installed"
