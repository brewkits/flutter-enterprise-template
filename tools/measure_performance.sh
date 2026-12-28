#!/usr/bin/env bash
# Measures the demo app on a connected phone, in profile mode: how smoothly it
# draws, how much memory it takes and, on Android, how fast it starts. Fails
# when a number is over its limit.
#
#   tools/measure_performance.sh <device id>       (fvm flutter devices)
#
# Use a mid-range phone, unplugged from power saving, and close other apps.
# The app's data on that phone is erased. An emulator or simulator draws with
# the computer's processor: its numbers are printed, never a pass.
set -euo pipefail

DEVICE="${1:-}"
[ -n "$DEVICE" ] || { sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 64; }

# Limits. Lower them as the app gets better; do not raise them.
MAX_START_MS=2000    # median cold start to the first screen
MAX_BUILD_P90_MS=8   # half a frame at 60 Hz
MAX_RASTER_P90_MS=8
MAX_LATE_PERCENT=5   # frames that missed the display's refresh
MAX_MEMORY_MB=350

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RUN=()
if command -v fvm >/dev/null 2>&1; then RUN=(fvm exec); fi
flutter_() { ${RUN[@]+"${RUN[@]}"} flutter "$@" </dev/null; }
ADB="$(command -v adb || echo "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb")"
APP=dev.brewkits.flutterbase.flutter_base_demo_app
cd "$ROOT/examples/demo_app"

START=""
ANDROID=no
if [ -x "$ADB" ] && "$ADB" -s "$DEVICE" get-state >/dev/null 2>&1; then
  ANDROID=yes
  "$ADB" -s "$DEVICE" uninstall "$APP" >/dev/null 2>&1 || true
fi

rm -f build/performance.json
TEST=(--profile -d "$DEVICE" --driver=test_driver/performance_test.dart --target=integration_test/performance_test.dart)
if [ "$ANDROID" = yes ]; then
  # Installed first, with its permissions: the system's question about
  # notifications would lie over the app while it is measured.
  flutter_ build apk --profile --target-platform android-arm64 --target=integration_test/performance_test.dart
  APK=build/app/outputs/flutter-apk/app-profile.apk
  "$ADB" -s "$DEVICE" install -g "$APK" >/dev/null
  TEST+=(--use-application-binary="$APK")
fi
flutter_ drive "${TEST[@]}"
[ -f build/performance.json ] || { echo "❌ The run left no measurements." >&2; exit 1; }

if [ "$ANDROID" = yes ]; then
  flutter_ build apk --release --target-platform android-arm64
  "$ADB" -s "$DEVICE" uninstall "$APP" >/dev/null 2>&1 || true
  "$ADB" -s "$DEVICE" install build/app/outputs/flutter-apk/app-release.apk >/dev/null
  # As the store's profile and a few days of use would leave it.
  "$ADB" -s "$DEVICE" shell cmd package compile -m speed-profile -f "$APP" >/dev/null
  START="$(for i in $(seq 11); do
    "$ADB" -s "$DEVICE" shell am force-stop "$APP" </dev/null; sleep 2
    # The first one is thrown away: it creates the database and its key.
    "$ADB" -s "$DEVICE" shell am start -W -n "$APP/.MainActivity" </dev/null | sed -n "s/^TotalTime: /$i /p"; sleep 3
  done | awk '$1 > 1 {print $2}' | sort -n | awk '{v[NR]=$1} END {print v[int((NR+1)/2)]}')"
fi

REAL=yes
case "$DEVICE" in emulator-*) REAL=no ;; esac
if command -v xcrun >/dev/null 2>&1 && xcrun simctl list devices 2>/dev/null | grep -q "$DEVICE"; then REAL=no; fi

START="$START" REAL="$REAL" python3 - build/performance.json \
  "$MAX_START_MS" "$MAX_BUILD_P90_MS" "$MAX_RASTER_P90_MS" "$MAX_LATE_PERCENT" "$MAX_MEMORY_MB" <<'PY'
import json, os, sys

m = json.load(open(sys.argv[1]))
start, build, raster, late, memory = map(float, sys.argv[2:])
rows = [
    ("frames drawn late, %", m["late_percent"], late),
    ("building a frame, p90 ms", m["build_p90_ms"], build),
    ("drawing a frame, p90 ms", m["raster_p90_ms"], raster),
    ("memory after use, MB", m["memory_mb"], memory),
]
if os.environ["START"]:
    rows.insert(0, ("cold start, median ms", float(os.environ["START"]), start))
print(f"\n{m['frames']} frames, {m['frame_budget_ms']:.1f} ms each (p99: build {m['build_p99_ms']:.1f}, draw {m['raster_p99_ms']:.1f})")
over = False
for name, value, limit in rows:
    ok = value <= limit
    over |= not ok
    print(f"{'✅' if ok else '❌'} {name:26} {value:8.1f}   limit {limit:g}")
if not os.environ["START"]:
    print("   cold start: not measured here; see Xcode, Product, Profile, App Launch.")
if os.environ["REAL"] == "no":
    print("\n⚠️  An emulator or simulator: these numbers say nothing about a phone.")
    sys.exit(0)
sys.exit(1 if over else 0)
PY
