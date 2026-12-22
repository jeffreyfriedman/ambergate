# src/encoding module map

The WHATWG Encoding Standard and the HTML encoding sniffing algorithm, written from the specification text. Bytes
and code points are `Vec<int>`.

| Module | Role |
| --- | --- |
| `labels.wj` | `get_encoding` (strip ASCII whitespace, ASCII-lowercase, look up), `group_of`, `is_utf16`, `all_names` |
| `labels_table.wj` | GENERATED label and name tables (do not edit; `tools/gen_encoding_tables.wj`) |
| `single_byte_table.wj` | GENERATED single-byte indexes (do not edit) |
| `single_byte.wj` | reads one index out of the generated table |
| `decoder.wj` | the streaming `Decoder` (options fatal and ignore_bom, BOM rule, reset), `decode_all` |
| `dec_utf8.wj`, `dec_utf16.wj`, `dec_single.wj` | the per-encoding decode steps (UTF-8, UTF-16LE/BE, single-byte, x-user-defined, replacement) |
| `encoder.wj` | UTF-8 and single-byte encoders, HTML numeric-reference mode, fatal mode, `output_encoding` |
| `prescan.wj` | meta prescan of the first 1024 bytes (UTF-16 `<?x` check, abort on a cut-off attribute, XML-encoding fallback), attribute reading, extract-from-content |
| `sniff.wj` | `sniff` (BOM, transport, prescan, default windows-1252) with `Confidence`, `change_encoding`, `decode_text` |
| `text.wj` | small string and code point helpers |
| `conformance.wj` | the WPT `encoding/` data-driven runner behind `scripts/encoding_report.wj` |

Regenerate the tables: `tools/fetch-encoding-data.sh`, then
`wj run --interpret --allow fs.write=./src/encoding tools/gen_encoding_tables.wj`. Freshness check: the same script
with `--check` (CI runs it).

Follow-ups: the multi-byte legacy decoders and encoders (gbk, gb18030, Big5, EUC-JP, ISO-2022-JP, Shift_JIS,
EUC-KR). Their labels resolve and sniff; `Decoder::supports` is false for them.
