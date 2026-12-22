# src/url module map

WHATWG URL Standard in pure Windjammer, written from the spec. Algorithms work on `Vec<int>` code
points (`-1` is the spec's EOF).

| Module | Role |
| --- | --- |
| `codepoints.wj` | string/code point conversion, ASCII classes, UTF-8 encode/decode |
| `encode.wj` | percent-encode sets (one `EncodeSet` enum), percent-encode (also after encoding with a document encoding, via `src/encoding`) and percent-decode |
| `punycode.wj` | RFC 3492 encode/decode |
| `idna.wj` | domain to ASCII: ASCII fast path, case/width folding, Punycode labels (see GAPS.md) |
| `host.wj` | host parser: domain, IPv4 (all number forms), IPv6 with compression, opaque hosts |
| `record.wj` | `Url` record, URL serializer, API getters |
| `parser.wj` | the basic URL parser state machine (all 21 states, state override) |
| `setters.wj` | URL API setters (value in, updated record out) |
| `origin.wj` | origin of a URL, ASCII-serialized |
| `form.wj` | application/x-www-form-urlencoded parse/serialize and `SearchParams` |
| `conformance.wj` | WPT runners: urltestdata, setters_tests, toascii |

Conformance: `tools/fetch-conformance.sh wpt` (the pin lives only there; `src/conformance/cache.wj` resolves it) downloads WPT `url/resources/*.json` at a pinned commit into
the gitignored `.cache/`; `wj run --interpret scripts/wpt_url.wj` prints every failing case and the
pass/total lines; `tests/url/wpt_test.wj` gates urltestdata and setters at their exact counts.
