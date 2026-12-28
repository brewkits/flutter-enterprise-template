#!/usr/bin/env bash
# Create the (gitignored) `.env` that envied compiles into the app.
#
# envied only reads files INSIDE the package that declares @Envied
# (packages/flutter_base_core/lib/constants/flavor.dart), so the file must live
# in packages/flutter_base_core/environment/.env. A copy is also kept in the
# app's environment/ folder, which is where developers and docs expect it.
#
#   tools/setup_env.sh              # from apps/flutter_base_app/environment/.env.example
#   ENV_FILE=/path/to/.env tools/setup_env.sh   # from a real file (e.g. CI secret)
#   ENV_FILE=apps/flutter_base_app/environment/.env.mock tools/setup_env.sh
#                                   # staging against tools/mock_server (demo)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_ENV_DIR="$ROOT/apps/flutter_base_app/environment"
CORE_ENV_DIR="$ROOT/packages/flutter_base_core/environment"
SOURCE="${ENV_FILE:-$APP_ENV_DIR/.env.example}"

[ -f "$SOURCE" ] || { echo "ERROR: env source not found: $SOURCE" >&2; exit 1; }
mkdir -p "$APP_ENV_DIR" "$CORE_ENV_DIR"
cp "$SOURCE" "$APP_ENV_DIR/.env"
cp "$SOURCE" "$CORE_ENV_DIR/.env"
echo "env: wrote $APP_ENV_DIR/.env and $CORE_ENV_DIR/.env from $(basename "$SOURCE")"
