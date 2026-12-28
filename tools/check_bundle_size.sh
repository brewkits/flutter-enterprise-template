#!/usr/bin/env bash
# Fails when the release app is too large to download.
#
#   tools/check_bundle_size.sh [max_size_mb] [flavor]
#
# For an app bundle this is about what an arm64 phone downloads from Play: the
# compressed files without the other architectures and without BUNDLE-METADATA
# (debug symbols and the R8 map, which stay in Play). The .aab itself is three
# times that and says nothing about the user's download.
set -euo pipefail

MAX_SIZE_MB=${1:-32}
FLAVOR=${2:-production}
OUT="$(cd "$(dirname "$0")/.." && pwd)/apps/flutter_base_app/build/app/outputs"
AAB="$OUT/bundle/${FLAVOR}Release/app-${FLAVOR}-release.aab"
APK="$OUT/flutter-apk/app-${FLAVOR}-release.apk"

if [ -f "$AAB" ]; then
  FILE="$AAB"
  SIZE=$(unzip -lv "$AAB" | awk '
    $1 !~ /^[0-9]+$/ || NF < 8 { next }
    $8 ~ /^BUNDLE-METADATA\// { next }
    $8 ~ /^base\/lib\// && $8 !~ /^base\/lib\/arm64-v8a\// { next }
    { total += $3 }
    END { printf "%d", total }')
elif [ -f "$APK" ]; then
  FILE="$APK"
  SIZE=$(wc -c < "$APK" | tr -d ' ')
else
  echo "❌ No $FLAVOR release bundle or APK found. Run 'flutter build appbundle' first." >&2
  exit 1
fi

[ "$SIZE" -gt 0 ] || { echo "❌ Could not read the size of $FILE" >&2; exit 1; }
SIZE_MB=$(awk -v s="$SIZE" 'BEGIN { printf "%.1f", s / 1048576 }')
echo "📦 $FILE"
echo "   Download size: ${SIZE_MB} MB (limit: ${MAX_SIZE_MB} MB)"
if [ "$SIZE" -gt $((MAX_SIZE_MB * 1024 * 1024)) ]; then
  echo "❌ Larger than the limit." >&2
  exit 1
fi
echo "✅ Within the limit."
