# src/html module map

WHATWG HTML tokenizer (spec 13.2.5), written from the spec. A tree builder drives it
through `Tokenizer::next_token()`, `set_state`, `set_last_start_tag` and `set_allow_cdata`.
No global state: one `Tokenizer` value owns everything.

| Module | Role |
|---|---|
| `token.wj` | `Token`, `Attribute`, `ParseError` types |
| `state.wj` | `State` enum (every spec state) and `State::from_name` |
| `input.wj` | Preprocessing (CRLF), code point classes, input-stream error checks |
| `errors.wj` | Spec parse-error codes and `is_known_error_code` |
| `core.wj` | `Tokenizer` struct, consume/reconsume/lookahead, error positions, token building |
| `dispatch.wj` | `step`: maps the current `State` to its handler |
| `st_text.wj` | Data, RCDATA, RAWTEXT, script data, PLAINTEXT, tag open, tag name |
| `st_script.wj` | Script data escape and double-escape states |
| `st_attr.wj` | Attribute states and self-closing start tag |
| `st_comment.wj` | Bogus comment, markup declaration open, comment, CDATA states |
| `st_pi.wj` | Processing instruction states |
| `st_doctype.wj` | DOCTYPE states |
| `st_charref.wj` | Character reference states, numeric end, C1 replacements |
| `conformance.wj` | html5lib-tests tokenizer runner (temporary under src/, t-39dcaa) (`run_file`, `actual_tokens`), imported by `tests/html/` and `scripts/html_report.wj` |
| `entities.wj` | Longest-prefix named reference lookup |
| `entities_table.wj` | GENERATED named reference table (do not edit) |

## Generated table

`scripts/fetch-entities.sh` downloads `entities.json` at a pinned commit of the
whatwg/html-build repository into the gitignored `.cache/`. Then
`wj run --interpret --allow fs.write=./src/html/entities_table.wj tools/gen_entities.wj`
regenerates `entities_table.wj` (2231 entries).

## Conformance

`tools/fetch-conformance.sh html5lib` downloads the html5lib-tests files at a pinned
commit into `.cache/`. `tests/html/conformance_test.wj` runs them (`wj test --interpret`);
`wj run --interpret scripts/html_report.wj` prints the per-file report.
Error columns count UTF-16 code units, as the data does.
