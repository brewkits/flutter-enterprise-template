#!/usr/bin/env bash
# From a fresh clone to a workspace that builds, tests and runs:
#
#   bash tools/setup.sh
#
# Safe to run again: an .env or Firebase file that exists is left alone.
# With no .env, the app is pointed at tools/mock_server on this machine, so
# `bash tools/run_demo.sh` then works with no backend and no accounts.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
WANTED="$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)"

# The pinned Flutter: through fvm when it is there, else the one on the PATH.
if command -v fvm >/dev/null 2>&1; then
  fvm install "$WANTED" --skip-pub-get </dev/null
  RUN=(fvm exec)
elif command -v flutter >/dev/null 2>&1; then
  RUN=()
else
  echo "ERROR: neither fvm nor flutter found. Install fvm (https://fvm.app), then run this again." >&2
  exit 1
fi
HAVE="$(${RUN[@]+"${RUN[@]}"} flutter --version --machine </dev/null | sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')"
if [ "$HAVE" != "$WANTED" ]; then
  echo "ERROR: this repository needs Flutter $WANTED, found ${HAVE:-none}. Install fvm (https://fvm.app), then run this again." >&2
  exit 1
fi

CORE_ENV=packages/flutter_base_core/environment/.env
if [ -f "$CORE_ENV" ]; then
  echo "env: $CORE_ENV already present, leaving it untouched"
else
  # 127.0.0.1 is this machine for a simulator and a desktop, and for Android
  # through the `adb reverse` that run_demo.sh sets up.
  LOCAL_ENV="$(mktemp)"
  trap 'rm -f "$LOCAL_ENV"' EXIT
  sed 's#10\.0\.2\.2#127.0.0.1#' apps/flutter_base_app/environment/.env.mock > "$LOCAL_ENV"
  ENV_FILE="$LOCAL_ENV" bash tools/setup_env.sh
  # Compiled from .env; build_runner does not always notice that it changed.
  rm -f packages/flutter_base_core/lib/constants/flavor.g.dart
fi
bash tools/setup_firebase_config.sh

${RUN[@]+"${RUN[@]}"} dart pub get </dev/null
${RUN[@]+"${RUN[@]}"} dart run melos run ci:setup </dev/null
(cd tools/mock_server && ${RUN[@]+"${RUN[@]}"} dart pub get </dev/null)

cat <<'DONE'

✅ Ready.
   Run the demo against the mock server:  bash tools/run_demo.sh
   Run every test:                        fvm exec dart run melos run test:all
   Start your own app:                    doc/guides/new_app_on_base.md
DONE
