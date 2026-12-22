# src/css module map

CSS Syntax Module Level 3, written from the spec. Entry points live in `parse.wj`; the
tokenizer in `lexer.wj`. No global state. Conformance gate: the css-parsing-tests data
(`scripts/fetch-css-parsing-tests.sh`, `tests/css/`).

| Module | Role |
|---|---|
| `token.wj` | `Token` enum (all token types, match tokens, unicode-range, `ParseError` markers) |
| `chars.wj` | Code point classes, escapes helpers, `hex_string`, ASCII case helpers |
| `input.wj` | Preprocessing: CR/FF/CRLF to LF, NUL and surrogates to U+FFFD |
| `lexer.wj` | `Lexer`, `tokenize`, comment skipping and the main token dispatch |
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
| `encoding.wj` | Byte stream decoding: BOM, protocol, `@charset`, environment; utf-8, utf-16, windows-1252, iso-8859-2, iso-8859-5 |

## Deliberate behavior

- Follows the community test data where it predates the newest draft: declaration values keep
  surrounding whitespace (only the `!important` pair is removed); match tokens and
  unicode-range are real tokens.
- Block contents (nesting): a declaration is tried first; if it fails, the input is re-read as a
  qualified rule ending at `;`. A `{}` block in a value next to other tokens is not a declaration
  (`a:hover {c:1}`) unless the name is a custom property. Nested blocks are parsed by calling
  `parse_block_contents_of` on a block's values.

## Known gaps

- Only the encodings listed above are decoded; other labels are treated as unknown.
- Number values use the standard decimal-to-float conversion of the representation.
