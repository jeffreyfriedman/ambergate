# Module map

One line per module: what it owns, where its tests live. Read the module's own doc comment (`src/<module>/mod.wj`)
for the detail. Keep this file in step with the code: a new module or a moved responsibility updates it in the same
change.

| Module | Owns | Status | Tests |
|---|---|---|---|
| `src/lib.wj` | the library root: declares the modules | in place | |
| `src/main.wj` | the `ambergate` program: hands its arguments to `shell::run_cli` | in place | `tests/shell/` |
| `src/ports/` | the interfaces to the world and to swappable engines (Fetcher, Storage, JsEngine, FontSource, RenderSurface, Clock, Entropy, Trace), capability grants, and the in-memory adapters | in place | `tests/ports/` |
| `src/url/` | WHATWG URL parsing and serialization, hosts, origins, percent-encoding | under way | `tests/url/` |
| `src/html/` | encoding sniffing, the HTML tokenizer and the tree builder | tokenizer and tree builder in; encoding sniffing under way | `tests/html/` |
| `src/dom/` | the DOM arena (nodes addressed by ids), mutation, traversal | in place | `tests/dom/` |
| `src/css/` | CSS syntax, rules, selectors and value grammars | under way | `tests/css/` |
| `src/extract/` | extraction over the DOM: rendered text, deterministic Markdown, the accessibility outline with accessible names | in place | `tests/extract/` |
| `src/fuzz/` | the parser fuzzing library: a seedable mutator over the Entropy port, oracles (tree links, serialize-parse-serialize, URL and CSS round trips, Markdown fences, step budgets), a delta-debugging minimizer, case files; the runner is `tools/fuzz` | in place | `tests/fuzz/` |
| `src/style/` | selector matching, the cascade, inheritance and computed values | planned | `tests/style/` |
| `src/layout/` | the box tree, block and inline flow, flex and grid through windjammer-ui, fragments with geometry | planned | `tests/layout/` |
| `src/paint/` | display lists, painting and compositing through windjammer-ui, the accessibility tree | planned | `tests/paint/` |
| `src/net/` | the Fetch algorithm above the Fetcher port: redirects, CORS, caching, cookies, MIME sniffing | planned | `tests/net/` |
| `src/js/` | DOM bindings, the event loop, timers and microtasks over the JsEngine port | planned | `tests/js/` |
| `src/agent/` | DevTools Protocol and WebDriver BiDi, semantic snapshots, session record and replay, session grants | planned | `tests/agent/` |
| `src/shell/` | front ends for people: the command line today (`cli.wj`), a windowed browser later | in place (CLI) | `tests/shell/` |
| `src/conformance/` | shared conformance-data resolver: a suite's directory at the pin in tools/fetch-conformance.sh, or an error naming the fetch command | in place | `tests/conformance/` |
| `tools/` | repository tools, a project of their own: the spelling gate, the private-names gate, the conformance fetcher | in place | self-tests in CI |
