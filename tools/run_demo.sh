#!/usr/bin/env bash
# Starts tools/mock_server and runs an app of examples/ against it. Quitting
# the app stops the server. Needs `bash tools/setup.sh` first.
#
#   bash tools/run_demo.sh                 # demo_app; flutter asks which device
#   bash tools/run_demo.sh -d <device id>  # any `flutter run` option works
#   bash tools/run_demo.sh shop_app        # or news_app
#
# Sign in as alice@example.com / password123 (news_app: any email, code 123456).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=8787
APP=demo_app
case "${1:-}" in demo_app|shop_app|news_app) APP="$1"; shift ;; esac
API="$(sed -n 's/^apiUrl=//p' "$ROOT/packages/flutter_base_core/environment/.env" 2>/dev/null || true)"
if [ "$APP" = demo_app ] && [ "$API" != "http://127.0.0.1:$PORT" ]; then
  echo "ERROR: the app is built for apiUrl=${API:-nothing}, not for the mock server on this machine." >&2
  echo "Move packages/flutter_base_core/environment/.env away and run: bash tools/setup.sh" >&2
  exit 1
fi
RUN=()
if command -v fvm >/dev/null 2>&1; then RUN=(fvm exec); fi

# shop_app and news_app have no android/ and ios/ in git: made here, once.
if [ ! -d "$ROOT/examples/$APP/android" ] || [ ! -d "$ROOT/examples/$APP/ios" ]; then
  TEMPLATE="$(mktemp -d)"
  (cd "$TEMPLATE" && ${RUN[@]+"${RUN[@]}"} flutter create --no-pub --platforms=android,ios \
    --org com.example --project-name "$APP" "$APP" >/dev/null) </dev/null
  for platform in android ios; do
    [ -d "$ROOT/examples/$APP/$platform" ] || cp -R "$TEMPLATE/$APP/$platform" "$ROOT/examples/$APP/"
  done
  rm -rf "$TEMPLATE"
  (cd "$ROOT" && ${RUN[@]+"${RUN[@]}"} dart run tools/create_app.dart --native "examples/$APP") </dev/null
fi

if curl -fs "http://127.0.0.1:$PORT/__stats" >/dev/null 2>&1; then
  echo "mock server: already running on port $PORT"
else
  (cd "$ROOT/tools/mock_server" && exec ${RUN[@]+"${RUN[@]}"} dart run bin/mock_server.dart --port "$PORT") </dev/null &
  SERVER=$!
  # fvm runs dart as a child of its own, which a kill of fvm alone leaves.
  trap 'pkill -P "$SERVER" 2>/dev/null || true; kill "$SERVER" 2>/dev/null || true' EXIT
  for _ in $(seq 60); do
    curl -fs "http://127.0.0.1:$PORT/__stats" >/dev/null 2>&1 && break
    kill -0 "$SERVER" 2>/dev/null || { echo "ERROR: the mock server did not start." >&2; exit 1; }
    sleep 1
  done
fi

# On Android 127.0.0.1 is the device itself: forward the port to this machine.
ADB="$(command -v adb || echo "${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb")"
if [ -x "$ADB" ]; then
  DEVICE=""
  previous=""
  for arg in "$@"; do
    case "$previous" in -d|--device-id) DEVICE="$arg" ;; esac
    previous="$arg"
  done
  for serial in $("$ADB" devices | awk '$2 == "device" {print $1}'); do
    if [ -z "$DEVICE" ] || [ "$DEVICE" = "$serial" ]; then
      "$ADB" -s "$serial" reverse "tcp:$PORT" "tcp:$PORT" >/dev/null
    fi
  done
fi

cd "$ROOT/examples/$APP"
if [ "$APP" = demo_app ]; then
  set -- --dart-define=OTA_MANIFEST_URL="http://127.0.0.1:$PORT/cdn/modules/manifest.json" "$@"
fi
${RUN[@]+"${RUN[@]}"} flutter run "$@"
