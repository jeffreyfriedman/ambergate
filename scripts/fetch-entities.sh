#!/bin/sh
# Fetches the WHATWG named character reference data (entities.json, as built
# by whatwg/html-build) at a pinned commit into the gitignored cache.
# src/html/entities_table.wj is generated from it by scripts/gen_entities.wj.
set -eu
PIN=283a3531a61106d07d9a7d9fb3e6f3b9bfd33d70
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$ROOT/.cache/entities"
mkdir -p "$DEST"
curl -fsSL --retry 3 -o "$DEST/entities.json" \
  "https://raw.githubusercontent.com/whatwg/html-build/$PIN/entities/out/entities.json"
echo "$PIN" > "$DEST/.pin"
echo "fetched entities.json at $PIN"
