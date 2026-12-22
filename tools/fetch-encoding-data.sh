#!/bin/sh
# Fetches the WHATWG Encoding Standard's data files (encodings.json: the encodings and their labels; indexes.json:
# the index tables) at a pinned commit of whatwg/encoding into the gitignored .cache/encoding/.
# src/encoding/labels_table.wj and src/encoding/single_byte_table.wj are generated from them by
# tools/gen_encoding_tables.wj. The fetched data is never committed.
#
# Regenerate the tables:
#   tools/fetch-encoding-data.sh
#   wj run --interpret --allow fs.write=./src/encoding tools/gen_encoding_tables.wj
# Freshness check (fails when a committed table differs from what the pinned data generates):
#   tools/fetch-encoding-data.sh && wj run --interpret tools/gen_encoding_tables.wj --check
#
# Works from any clone location: every path is derived from this script's own directory.
set -eu
PIN=12e5ae955f719d0cbb597547af9e1c68b28db923
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST="$ROOT/.cache/encoding"
if [ "$(cat "$DEST/.pin" 2>/dev/null || true)" = "$PIN" ] && [ -f "$DEST/indexes.json" ] && [ -f "$DEST/encodings.json" ]; then
  echo "encoding data at $PIN already in $DEST"
  exit 0
fi
mkdir -p "$DEST"
for f in encodings.json indexes.json; do
  curl -fsSL --retry 3 -o "$DEST/$f.part" "https://raw.githubusercontent.com/whatwg/encoding/$PIN/$f"
  mv "$DEST/$f.part" "$DEST/$f"
done
echo "$PIN" > "$DEST/.pin"
echo "fetched encodings.json and indexes.json at $PIN"
