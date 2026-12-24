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
| `conformance.wj` | html5lib-tests tokenizer runner (temporary under src/) (`run_file`, `actual_tokens`), imported by `tests/html/` and `scripts/html_report.wj` |
| `entities.wj` | Longest-prefix named reference lookup |
| `entities_table.wj` | GENERATED named reference table (do not edit) |

## Tree builder (spec 13.2.6)

`parse_bytes.wj` parses from bytes: it sniffs the encoding (`src/encoding`), decodes, parses, and reparses with the meta's encoding when the first guess was tentative and differs (`parse_document_bytes`). `parse.wj` is the entry point (`parse_document`, `parse_fragment`, each with a `_scripting` variant). A `TreeBuilder`
(`tree_state.wj`) is passed through free functions; stack entries carry a parallel key list (local name, or
`svg <name>` / `math <name>` for foreign elements) so special, scope and implied-end checks are plain string matches.

| Module | Role |
|---|---|
| `tree_token.wj` | `TbToken`, the flat token the builder consumes; conversion from `Token`, character-run splitting |
| `tree_sets.wj` | Special, formatting, scope-boundary and implied-end sets |
| `tree_state.wj` | `TreeBuilder` and the insertion-mode constants |
| `tree_stack.wj` | Stack of open elements: push/pop, scope checks, implied end tags, clear-back-to helpers |
| `tree_depth.wj` | End-of-parse pass that enforces the 512-deep nesting cap on whatever path attached a node (adoption agency, template contents) |
| `tree_insert.wj` | Appropriate place (foster parenting, template contents), element, text and comment insertion, RCDATA/RAWTEXT/script entry |
| `tree_format.wj` | Active formatting elements: markers, Noah's Ark, reconstruction |
| `tree_adoption.wj` | The adoption agency algorithm |
| `tree_foreign.wj` | Foreign content: SVG/MathML name and attribute adjustments, integration points, breakout |
| `tree_quirks.wj` | Quirks mode from the DOCTYPE |
| `tree_reset.wj` | Reset the insertion mode appropriately |
| `tree_m_early.wj` | initial, before html, before head, in head, in head noscript, after head |
| `tree_m_body.wj`, `tree_m_body_end.wj` | in body: start tags, end tags and the any-other-end-tag steps |
| `tree_m_table.wj` | in table, table text, caption, column group, table body, row, cell |
| `tree_m_select.wj` | in select, in select in table |
| `tree_m_misc.wj` | text, in template, after body, frameset modes, after after modes |
| `tree_driver.wj` | Mode dispatch, foreign-or-HTML routing, the token loop with tokenizer feedback |
| `tree_select.wj` | selectedcontent mirrors the selected option after a parse |
| `tree_conformance.wj` | WPT tree construction `.dat` runner (temporary under src/) imported by `tests/html/` and `scripts/html_tree_report.wj` |

Tests: `tests/html/tree_*_test.wj`. `tree_conformance_test.wj` holds per-file floors and the 95% gate. The
`scripted_*` files need page scripts to run, so the parser alone cannot pass them. The robustness tests assert
linear stack-scan counts on 100,000 unclosed divs and 100,000 misnested formatting tags.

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
