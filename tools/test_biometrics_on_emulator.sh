#!/usr/bin/env bash
# Runs examples/demo_app/integration_test/biometric_vault_test.dart on an
# Android emulator and answers its biometric prompts.
#
#   tools/test_biometrics_on_emulator.sh emulator-5554
#
# The emulator needs a PIN (ANDROID_PIN, default 1234) and one enrolled
# fingerprint (Settings, then `adb emu finger touch 1`). The test adds a second
# one, to see the token stop working; remove it before the next run.
#
# There is no iOS version: a simulator's Keychain hands a protected item out
# without any biometric check, so only an iPhone can show that it is protected.
set -euo pipefail

device="${1:-}"
# Never a physical phone: this adds a fingerprint in its Settings.
[[ "$device" == emulator-* ]] || { echo "usage: $0 emulator-NNNN (not a phone: a fingerprint is added to it)" >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"

adb_() { "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s "$device" "$@" </dev/null; }

# Taps the button whose text matches $1; fails when there is none.
tap() {
  adb_ shell uiautomator dump /sdcard/bio.xml >/dev/null 2>&1
  local b x1 y1 x2 y2
  b="$(adb_ shell cat /sdcard/bio.xml | tr '>' '\n' | grep -iE "text=\"($1)\"" | sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]".*/\1 \2 \3 \4/' | tail -1)" || true
  [ -n "$b" ] || return 1
  read -r x1 y1 x2 y2 <<<"$b"
  adb_ shell input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))
}

touch_finger() { adb_ emu finger touch "$1" >/dev/null; sleep 1; adb_ emu finger remove >/dev/null; }

on_screen() { adb_ shell uiautomator dump /sdcard/bio.xml >/dev/null 2>&1; adb_ shell cat /sdcard/bio.xml | grep -qiE "$1"; }

# Waits up to 20 s for text on the screen.
wait_for() { for _ in $(seq 1 10); do on_screen "$1" && return; sleep 1; done; echo "never saw '$1'" >&2; return 1; }

add_finger() {
  adb_ shell am force-stop com.android.settings
  adb_ shell am start -a android.settings.FINGERPRINT_ENROLL >/dev/null
  wait_for 're-enter your pin'
  adb_ shell input text "${ANDROID_PIN:-1234}"
  adb_ shell input keyevent KEYCODE_ENTER
  wait_for '"more"'
  until on_screen 'touch the sensor'; do tap 'more|i agree' || true; sleep 1; done
  until on_screen 'fingerprint added'; do touch_finger 2; done
  tap done
  sleep 1
  adb_ shell am start -n dev.brewkits.flutterbase.flutter_base_demo_app/.MainActivity >/dev/null
}

answer() {
  sleep 3 # the prompt has to be on screen
  case "$1" in
    match) touch_finger 1 ;;
    cancel) tap cancel ;;
    back) adb_ shell input keyevent KEYCODE_BACK ;;
    add-finger) add_finger ;;
  esac
}

cd "$root/examples/demo_app"
fvm flutter test integration_test/biometric_vault_test.dart -d "$device" 2>&1 </dev/null |
  while IFS= read -r line; do
    echo "$line"
    case "$line" in *BIO:done*) ;; *BIO:*) answer "${line##*BIO:}" & ;; esac
  done
