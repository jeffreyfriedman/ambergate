# src/css module map

CSS Syntax Module Level 3, written from the spec. Entry points live in `parse.wj`; the
tokenizer in `lexer.wj`. No global state. Conformance gate: the css-parsing-tests data
(`tools/fetch-conformance.sh css`, `tests/css/`).

| Module | Role |
|---|---|
| `conformance.wj` | The css-parsing-tests runner: canonical JSON rendering of results and per-file pass counts (used by `tests/css/`) |
| `token.wj` | `Token` enum (all token types, match tokens, unicode-range, `ParseError` markers) |
| `chars.wj` | Code point classes, escapes helpers, `hex_string`, ASCII case helpers |
| `input.wj` | Preprocessing: CR/FF/CRLF to LF, NUL and surrogates to U+FFFD |
| `lexer.wj` | `Lexer`, `tokenize`, `tokenize_spanned` (tokens plus source offsets), comment skipping and the main token dispatch |
| `lex_name.wj` | Valid escape, would-start-ident, escape and ident sequence consumption |
| `lex_num.wj` | Number (repr, exact value, integer/number flag), numeric tokens, unicode-range |
| `lex_str.wj` | String and url consumption, bad-url remnants |
| `cv.wj` | `CV` component values, `Item` parse results, `flatten` back to tokens |
| `stream.wj` | `Stream` over tokens; component value, function and simple block consumption |
| `parse_decl.wj` | Declaration consumption, `!important`, nested-rule disambiguation |
| `parse_rule.wj` | At-rules, qualified rules, rule lists |
| `parse.wj` | Entry points: stylesheet (text and bytes), rule list, rule, declaration, declaration list, block contents, component value, component value list |
| `anb.wj` | The An+B microsyntax |
| `serialize.wj` | Token and component value serialization with `/**/` separators |
| `selector.wj` | Selector data model: lists, complex selectors, compounds, simple selectors, namespaces, specificity triples |
| `sel_input.wj` | Selector parser state `P` over a token stream, with source spans for forgiving-list text |
| `sel_parse.wj` | Selector grammar: lists, complexes, compounds, combinators, attribute selectors, relative selectors, forgiving lists |
| `sel_pseudo.wj` | Pseudo-classes and pseudo-elements: `:is/:where/:not/:has`, `:nth-*` with `of S`, `:lang`, `:dir`, functional forms |
| `sel_serialize.wj` | Selector serialization per CSSOM |
| `sel_specificity.wj` | Specificity: `:is/:not/:has` take the most specific argument, `:where` is zero |
| `sel_conformance.wj` | WPT css/selectors parsing runner (extracts the helper calls from the HTML files; `tests/css/sel_conformance_test.wj`) |
| `encoding.wj` | Byte stream decoding: BOM, protocol, `@charset`, environment; utf-8, utf-16, windows-1252, iso-8859-2, iso-8859-5 |

## Deliberate behavior

- Follows the community test data where it predates the newest draft: declaration values keep
  surrounding whitespace (only the `!important` pair is removed); match tokens and
  unicode-range are real tokens.
- Block contents (nesting): a declaration is tried first; if it fails, the input is re-read as a
  qualified rule ending at `;`. A `{}` block in a value next to other tokens is not a declaration
  (`a:hover {c:1}`) unless the name is a custom property. Nested blocks are parsed by calling
  `parse_block_contents_of` on a block's values. The rule applies to `parse_declaration` too, and a
  declaration attempt is abandoned as soon as its value holds a `{}` block and anything else, so a long
  run of such attempts is linear.
- Nesting is unbounded: component value consumption and `flatten` use an explicit stack, so a million
  open `(` parse and serialize without recursion (`tests/css/depth_test.wj`).

## Selectors

Selectors Level 4 parsing lives here; matching lives in `src/style/`. Fetch the suite with
`tools/fetch-conformance.sh selectors`. Pseudo-elements are parsed and kept but never matched. Forgiving lists
(`:is`, `:where`, `:has` is not forgiving) keep an unparseable item as `Simple::Unparsed` with its source text.
Parsing conformance counts every `test_valid_selector`, `test_invalid_selector`, `test_valid_forgiving_selector`,
`assert_valid`, `assert_selector_serializes_to`, `assert_invalid_selector` and An+B case in the 21 non-tentative
css/selectors/parsing files: 380 of 380 pass (`tests/css/sel_report.wj`). A case passes only when the
classification, the serialization and the re-parse of that serialization all agree. Not run: `*.tentative.html`,
`CSS.supports` and `insertRule` behavior. The file list is hardcoded.

## Known gaps

Follow-ups (tracker epic t-35319e): unicode-range before selectors, the `@charset` 1024-byte limit,
ASCII-only label trimming, An+B overflow, and the style-engine API (source positions, error classes,
original custom-property text).

- Only the encodings listed above are decoded; other labels are treated as unknown.
- Number values use the standard decimal-to-float conversion of the representation.
