#!/bin/sh
# Fetches the community css-parsing-tests data at a pinned upstream commit into
# the gitignored cache (.cache/css-parsing-tests). The data is never vendored.
# CI and local runs both call this script.
set -eu
PIN=203ce36bffd617db7f118c551e32794561fb273d
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$ROOT/.cache/css-parsing-tests"
STAMP="$DEST/.pin"
if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$PIN" ]; then
  echo "css-parsing-tests already at $PIN"
  exit 0
fi
rm -rf "$DEST"
mkdir -p "$DEST"
BASE="https://raw.githubusercontent.com/SimonSapin/css-parsing-tests/$PIN"
for f in An+B blocks_contents component_value_list declaration_list one_component_value \
  one_declaration one_rule rule_list stylesheet stylesheet_bytes; do
  enc=$(printf '%s' "$f" | sed 's/+/%2B/')
  curl -fsSL --retry 3 -o "$DEST/$f.json" "$BASE/$enc.json"
done
echo "$PIN" > "$STAMP"
echo "fetched css-parsing-tests at $PIN"
