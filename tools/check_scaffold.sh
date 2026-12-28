#!/usr/bin/env bash
# Proves the bricks still make packages that build and pass their tests:
# generates one package from each feature brick (tools/create_feature.dart)
# and an app (tools/create_app.dart), analyzes and tests them, then removes
# them and restores pubspec.yaml.
#
#   bash tools/check_scaffold.sh      (from anywhere; needs flutter and dart)
set -euo pipefail

cd "$(dirname "$0")/.."
cp pubspec.yaml /tmp/flutter_base_pubspec.backup
NATIVE_COPY="$(mktemp -d)"

cleanup() {
  rm -rf "$NATIVE_COPY"
  rm -rf packages/features/feature_scaffold_check packages/features/feature_scaffold_check_simple apps/scaffold_check_app
  cp /tmp/flutter_base_pubspec.backup pubspec.yaml
  dart pub get > /dev/null || true
}
trap cleanup EXIT

dart run tools/create_app.dart --name scaffold_check_app --org com.example
dart run tools/create_feature.dart --name scaffold_check --app apps/scaffold_check_app
dart run tools/create_feature.dart --name scaffold_check_simple --template feature_simple

for pkg in feature_scaffold_check feature_scaffold_check_simple; do
  echo "── $pkg"
  (cd "packages/features/$pkg" && flutter analyze --no-pub --fatal-infos && flutter test --no-pub)
done
echo "── scaffold_check_app"
(cd apps/scaffold_check_app && flutter analyze --no-pub --fatal-infos && flutter test --no-pub)
# Its native folders are changed once, however often the script runs.
cp -r apps/scaffold_check_app/android "$NATIVE_COPY"
dart run tools/create_app.dart --native apps/scaffold_check_app
diff -r apps/scaffold_check_app/android "$NATIVE_COPY/android"
# The generated packages must follow the layering rules too (domain/ never
# imports data/ or presentation/, ...), or every new feature starts in breach.
dart run tools/enforce_architecture.dart
echo "✅ The bricks make packages and an app that analyze clean, pass their tests and follow the architecture rules."
