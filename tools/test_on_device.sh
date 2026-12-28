#!/usr/bin/env bash
# The demo's end-to-end tests on an Android emulator or iOS simulator:
#
#   tools/test_on_device.sh <device id>
#
# Not a phone: the demo app on it is removed, with its data, before each test.
# The mock server runs inside the app, except for the last one, which kills
# the app. The app must be built for apiUrl=http://127.0.0.1:8787; with no
# .env, `bash tools/setup.sh` does that.
set -euo pipefail

device="${1:?usage: $0 <emulator or simulator id>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
grep -q '^apiUrl=http://127.0.0.1:8787$' "$root/packages/flutter_base_core/environment/.env" ||
  { echo "ERROR: packages/flutter_base_core/environment/.env must have apiUrl=http://127.0.0.1:8787" >&2; exit 1; }
run=()
if command -v fvm >/dev/null 2>&1; then run=(fvm exec); fi

# Every test starts as a first start does: with the consent sheet.
if [[ "$device" == emulator-* ]]; then
  clean() {
    "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s "$device" \
      uninstall dev.brewkits.flutterbase.flutter_base_demo_app >/dev/null 2>&1 || true
  }
elif xcrun simctl list devices booted 2>/dev/null | grep -q "($device)"; then
  clean() {
    xcrun simctl uninstall "$device" dev.brewkits.flutterbase.flutterBaseDemoApp || true
    # iOS's question about notifications outlives the app that asked, and
    # keeps the next one inactive: no consent sheet.
    xcrun simctl shutdown "$device"
    xcrun simctl boot "$device"
    xcrun simctl bootstatus "$device" >/dev/null
  }
else
  echo "ERROR: $device is not an emulator, nor a booted iOS simulator" >&2
  exit 2
fi

cd "$root/examples/demo_app"
# One at a time: each is an app of its own, and they share port 8787.
for test in quay_on_device_test accounts_test; do
  clean
  ${run[@]+"${run[@]}"} flutter test "integration_test/$test.dart" -d "$device" </dev/null
done
clean
bash "$root/tools/test_kill_and_relaunch.sh" "$device"
