#!/usr/bin/env bash
# Checks that an app in ANOTHER repository can use flutter_base by git tag:
# builds a throwaway release tree (tools/release_tree.sh) in a separate
# worktree, copies examples/blank_app outside the workspace with the
# dependency blocks from tools/consumer_deps.dart pointing at that tree, then
# runs pub get, analyze and the app's tests there.
#
# Catches what the workspace hides: an import whose package is not declared
# (the workspace resolves all members together), generated code missing from
# the tagged tree, and `any` dependencies that would resolve on pub.dev.
#
#   tools/check_consumer.sh            (needs a clean working tree)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
TREE="$WORK/tree"
APP="$WORK/consumer_app"
BRANCH="release/v0.0.0-consumer-check-$$"
cleanup() {
  git -C "$ROOT" worktree remove --force "$TREE" >/dev/null 2>&1 || true
  git -C "$ROOT" branch -D "$BRANCH" >/dev/null 2>&1 || true
  git -C "$ROOT" branch -D "${BRANCH}-base" >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

git -C "$ROOT" worktree add -q -b "${BRANCH}-base" "$TREE" HEAD
( cd "$TREE" && dart pub get >/dev/null && bash tools/release_tree.sh "0.0.0-consumer-check-$$" >/dev/null )

mkdir -p "$APP"
cp -r "$ROOT/examples/blank_app/lib" "$ROOT/examples/blank_app/test" "$APP/"
find "$APP" -name '*.dart' -exec sed -i.bak 's/package:blank_app/package:consumer_app/g' {} + && find "$APP" -name '*.bak' -delete

BLOCKS="$(cd "$ROOT" && dart run tools/consumer_deps.dart --ref "$BRANCH" \
  flutter_base_runtime flutter_base_core core_domain core_network_api flutter_base_ui 2>/dev/null \
  | sed "s#https://github.com/brewkits/flutter-enterprise-template#file://$TREE#")"
DEPS="$(printf '%s\n' "$BLOCKS" | sed -n '2,/^$/p')"
OVERRIDES="$(printf '%s\n' "$BLOCKS" | sed -n '/^dependency_overrides:/,$p')"

cat > "$APP/pubspec.yaml" <<YAML
name: consumer_app
publish_to: 'none'
environment:
  sdk: ^3.9.0
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  go_router: ^18.0.2
  get_it: ^9.3.0
$DEPS
dev_dependencies:
  flutter_test:
    sdk: flutter
$OVERRIDES
flutter:
  uses-material-design: true
YAML

cd "$APP"
flutter pub get >/dev/null
flutter analyze --no-fatal-infos lib test
flutter test
echo "✅ check:consumer — an app outside the workspace builds and passes its tests on the release tree."
