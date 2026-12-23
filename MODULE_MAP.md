# Module map

One line per module: what it owns, where its tests live. Read the module's own doc comment (`src/<module>/mod.wj`)
for the detail. Keep this file in step with the code: a new module or a moved responsibility updates it in the same
change.

| Module | Owns | Status | Tests |
|---|---|---|---|
| `src/lib.wj` | the library root: declares the modules | in place | |
| `src/main.wj` | the `ambergate` program: hands its arguments to `shell::run_cli` | in place | `tests/shell/` |
| `src/ports/` | the interfaces to the world and to swappable engines (Fetcher, Storage, JsEngine, FontSource, TextMeasure, RenderSurface, Clock, Entropy, Trace), capability grants, and the in-memory adapters | in place | `tests/ports/` |
| `src/url/` | WHATWG URL parsing and serialization, hosts, origins, percent-encoding | under way | `tests/url/` |
| `src/encoding/` | WHATWG Encoding Standard (labels, UTF-8, UTF-16, single-byte decoders and encoders) and HTML encoding sniffing (BOM, transport charset, meta prescan, change the encoding) | in; the multi-byte legacy encodings are follow-ups | `tests/encoding/` |
| `src/html/` | the HTML tokenizer and the tree builder, plus parsing from bytes (`parse_bytes.wj`) | in | `tests/html/` |
| `src/dom/` | the DOM arena (nodes addressed by ids), mutation, traversal | in place | `tests/dom/` |
| `src/css/` | CSS syntax, rules, Selectors Level 4 parsing, serialization and specificity, value grammars | under way | `tests/css/` |
| `src/extract/` | extraction over the DOM: rendered text, deterministic Markdown, the accessibility outline with accessible names | in place | `tests/extract/` |
| `src/fuzz/` | the parser fuzzing library: a seedable mutator over the Entropy port, oracles (tree links, serialize-parse-serialize, URL and CSS round trips, Markdown fences, step budgets), a delta-debugging minimizer, case files; the runner is `tools/fuzz` | in place | `tests/fuzz/` |
| `src/style/` | selector matching (right-to-left, iterative) and query helpers; the cascade (origins, importance, style attribute, specificity, order), the CSS-wide keywords (`inherit`, `initial`, `unset`, `revert`), inheritance and specified values behind `StyleMap` (property registry in `properties.wj`, UA sheet as data in `ua_sheet.wj`); computed values, `var()`, `calc()`, `@layer`, `revert-layer`, shorthand expansion and value validation are follow-ups | selector matching and specified values in place | `tests/style/` |
| `src/layout/` | the box tree, block and inline flow, flex and grid through windjammer-ui, fragments with geometry | planned | `tests/layout/` |
| `src/font/` | TrueType (glyf) reader: cmap formats 4 and 12, head, hhea, hmtx, maxp, loca, kern, simple and composite outlines; an analytic-coverage scanline rasterizer for quadratic outlines (1/256 px, no hinting); the `TextMeasure` implementation; a generated test font | in place | `tests/font/` |
| `src/paint/` | the RGBA8 framebuffer, display lists (fill, solid border, clip), exact-coverage rasterization, glyph runs drawn with antialiased coverage (`Text` item), PNG encode (8-bit RGBA) and decode (every color type and bit depth, Adam7, PLTE and tRNS) with our own CRC-32, Adler-32, inflate (stored, fixed, dynamic) and deflate (stored, fixed); images, compositing through windjammer-ui and the accessibility tree are follow-ups | raster and PNG in; the rest planned | `tests/paint/` |
| `src/net/` | the Fetch algorithm above the Fetcher port (requests, responses, redirects with the 20-hop limit and the 301/302/303/307/308 method rules, `data:` and `about:blank`), MIME type parsing and serialization, content sniffing, `data:` URL processing; CORS, cookies and the HTTP cache are follow-ups | fetch, MIME, sniffing in; CORS, cookies, cache planned | `tests/net/` |
| `src/js/` | DOM bindings, the event loop, timers and microtasks over the JsEngine port | planned | `tests/js/` |
| `src/agent/` | DevTools Protocol and WebDriver BiDi, semantic snapshots, session record and replay, session grants | planned | `tests/agent/` |
| `src/shell/` | front ends for people: the command line (`cli.wj`, `extract_cmd.wj` for `ambergate extract`, `file_fetcher.wj` for the `file:` adapter), a windowed browser later; `render_cmd.wj` for `ambergate render --display-list <file> --out <file.png>` | in place (CLI) | `tests/shell/` |
| `src/conformance/` | shared conformance-data resolver: a suite's directory at the pin in tools/fetch-conformance.sh, or an error naming the fetch command | in place | `tests/conformance/` |
| `tools/` | repository tools, a project of their own: the spelling gate, the private-names gate, the conformance fetcher | in place | self-tests in CI |
