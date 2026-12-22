#!/bin/sh
# Fetches the html5lib-tests tokenizer conformance data at a pinned upstream
# commit into the gitignored cache (.cache/html5lib-tests). The data is never
# vendored. CI and local runs both call this script.
set -eu
PIN=c5495c539ca8a79c3c5107f5f14010bcff9a35d5
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$ROOT/.cache/html5lib-tests"
STAMP="$DEST/.pin"
if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$PIN" ]; then
  echo "html5lib-tests already at $PIN"
  exit 0
fi
rm -rf "$DEST"
mkdir -p "$DEST/tokenizer"
BASE="https://raw.githubusercontent.com/html5lib/html5lib-tests/$PIN"
for f in README.md contentModelFlags.test domjs.test entities.test escapeFlag.test \
  namedEntities.test numericEntities.test pendingSpecChanges.test test1.test test2.test \
  test3.test test4.test unicodeChars.test unicodeCharsProblematic.test xmlViolation.test; do
  curl -fsSL --retry 3 -o "$DEST/tokenizer/$f" "$BASE/tokenizer/$f"
done
echo "$PIN" > "$STAMP"
echo "fetched html5lib-tests tokenizer data at $PIN"
