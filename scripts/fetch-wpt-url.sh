#!/bin/sh
# Fetch the WPT URL conformance data at a pinned commit into the gitignored cache.
# Usage: scripts/fetch-wpt-url.sh   (prints the cache directory on success)
# Location-agnostic: the cache lives next to this script's repo root, wherever it is cloned.
set -eu
WPT_COMMIT="$(tr -d " \n" < "$(dirname "$0")/wpt-url.commit")"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.cache/wpt-url/$WPT_COMMIT"
mkdir -p "$DIR"
for f in urltestdata.json setters_tests.json toascii.json; do
  if [ ! -s "$DIR/$f" ]; then
    curl -fsSL "https://raw.githubusercontent.com/web-platform-tests/wpt/$WPT_COMMIT/url/resources/$f" -o "$DIR/$f.part"
    mv "$DIR/$f.part" "$DIR/$f"
  fi
done
echo "$DIR"
