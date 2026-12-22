# Known gaps in src/url

Domain to ASCII (`idna.wj`) implements the ASCII fast path, ASCII case folding, full-width ASCII,
ideographic full stops, common ignorable code points, per-character Unicode lowercasing, a
mathematical-alphanumerics fold, and Punycode round trips. Not yet implemented:

- The UTS #46 mapping and validity tables (disallowed code points beyond a small table-free subset,
  deviation and compatibility mappings such as `U+2260` decomposition).
- NFC/NFKC normalization (canonical reordering and composition, e.g. `o` + U+0301).
- CheckBidi and CheckJoiners label checks.
- Edge cases of `xn--` labels that WPT toascii.json expects to pass or fail by table lookup.

WPT toascii.json: 56 of 87 pass; every miss falls in the categories above. urltestdata.json
(987/987) and setters_tests.json (284/284) are fully green.

URLSearchParams `sort` compares UTF-16 code units. The record API has no `searchParams` link back
to the URL (the caller re-serializes with `SearchParams.to_query_string`).
