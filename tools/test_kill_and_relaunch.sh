#!/usr/bin/env bash
# A sale made while the server cannot be reached survives the end of the
# process, and is delivered once: starts the demo, sells, kills the app,
# starts it again, and asks the mock server what it got.
#
#   tools/test_kill_and_relaunch.sh emulator-5554
#   tools/test_kill_and_relaunch.sh <iOS simulator id>
#
# Never a phone: it uninstalls the demo app first, with its data. The app must
# be built for apiUrl=http://127.0.0.1:8787 (see tools/run_demo.sh).
set -euo pipefail

device="${1:-}"
root="$(cd "$(dirname "$0")/.." && pwd)"
server="http://127.0.0.1:8787"
target=integration_test/kill_and_relaunch.dart
run=()
if command -v fvm >/dev/null 2>&1; then run=(fvm exec); fi
adb_() { "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb" -s "$device" "$@" </dev/null; }

grep -q "^apiUrl=$server$" "$root/packages/flutter_base_core/environment/.env" ||
  { echo "ERROR: packages/flutter_base_core/environment/.env must have apiUrl=$server" >&2; exit 1; }
curl -fs "$server/__stats" >/dev/null 2>&1 && { echo "ERROR: something already listens on port 8787" >&2; exit 1; }

cd "$root/examples/demo_app"
if [[ "$device" == emulator-* ]]; then
  id=dev.brewkits.flutterbase.flutter_base_demo_app
  ${run[@]+"${run[@]}"} flutter build apk --debug --target "$target" </dev/null
  install_app() {
    adb_ uninstall "$id" >/dev/null 2>&1 || true
    # -g: the question about notifications would lie over the app.
    adb_ install -r -g build/app/outputs/flutter-apk/app-debug.apk >/dev/null
    adb_ reverse tcp:8787 tcp:8787 >/dev/null
  }
  start_app() { adb_ shell am start -n "$id/.MainActivity" >/dev/null; }
  kill_app() { adb_ shell am force-stop "$id"; }
elif xcrun simctl list devices booted 2>/dev/null | grep -q "($device)"; then
  ${run[@]+"${run[@]}"} flutter build ios --simulator --debug --target "$target" </dev/null
  bundle=build/ios/iphonesimulator/Runner.app
  id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$bundle/Info.plist")"
  install_app() {
    xcrun simctl uninstall "$device" "$id" || true
    xcrun simctl install "$device" "$bundle"
  }
  start_app() { xcrun simctl launch "$device" "$id" >/dev/null; }
  kill_app() { xcrun simctl terminate "$device" "$id"; }
else
  echo "usage: $0 emulator-NNNN | <id of a booted iOS simulator>" >&2
  exit 2
fi

(cd "$root/tools/mock_server" && exec ${run[@]+"${run[@]}"} dart run bin/mock_server.dart) </dev/null >/dev/null &
pid=$!
stop() {
  pkill -P "$pid" 2>/dev/null || true
  kill "$pid" 2>/dev/null || true
  # Left in place, it takes the port the other tests' own server needs.
  [[ "$device" != emulator-* ]] || adb_ reverse --remove tcp:8787 2>/dev/null || true
}
trap stop EXIT
for _ in $(seq 60); do curl -fs "$server/__stats" >/dev/null 2>&1 && break; sleep 1; done

# Waits until the app says $1.
heard() {
  for _ in $(seq 180); do
    events="$(curl -fs "$server/__telemetry" || true)"
    if grep -q 'e2e.failed' <<<"$events"; then echo "FAILED: $events" >&2; exit 1; fi
    if grep -q "$1" <<<"$events"; then echo "✓ $1"; return; fi
    sleep 1
  done
  echo "FAILED: never heard $1" >&2
  exit 1
}
orders() { curl -fs "$server/__shop" | grep -o '"payment_txn_id":"[^"]*"' | wc -l | tr -d ' '; }

install_app
start_app
heard e2e.sold
[ "$(orders)" = 0 ] || { echo "FAILED: the server already has the sale" >&2; exit 1; }
kill_app
echo "✓ killed with the sale unsent"
curl -fs -X POST "$server/__chaos" -d '{"reset":true}' >/dev/null
start_app
heard e2e.restored
heard e2e.delivered
sleep 5 # a second delivery would come now
[ "$(orders)" = 1 ] || { echo "FAILED: $(orders) paid orders, expected 1" >&2; exit 1; }
kill_app
echo "✅ the sale survived the kill and was paid once"
