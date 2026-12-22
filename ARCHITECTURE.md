# Architecture

Ambergate is **hexagonal at the edges and a staged pipeline in the core.** Ports and adapters sit wherever the engine
meets the outside world or a swappable engine; inside, a page load is a sequence of stages, each a pure function of its
inputs and the ports it is handed.

## The core pipeline

```
bytes ──► html tokenizer ──► tree builder ──► DOM ──► CSS parse ──► cascade / style
                                               │                         │
                                               ▼                         ▼
          accessibility tree ◄── paint / composite ◄── display list ◄── layout (box tree, fragments)
```

| Stage | Module | Input | Output |
|---|---|---|---|
| Fetch and decode | `net`, `html` (encoding sniffing) | URL, Fetcher | bytes, then a decoded character stream |
| Tokenize | `html` | characters | HTML tokens (WHATWG tokenizer state machine) |
| Build the tree | `html`, `dom` | tokens | DOM: an arena of nodes addressed by ids |
| Parse CSS | `css` | style sheets, `style` attributes | rules, selectors, declarations |
| Cascade | `style` | DOM, rules | computed style per node (a side table keyed by node id) |
| Layout | `layout` | DOM, computed styles, FontSource | box tree, then fragments with geometry |
| Display list | `paint` | fragments | paint-ordered drawing commands |
| Paint and composite | `paint` | display list, RenderSurface | pixels |
| Accessibility | `paint` (derived) | DOM, fragments | accessibility tree with roles, names and bounds |

Rules that hold for every stage:

- **Data in, data out.** A stage reads its inputs and returns a new value. It keeps no hidden global state and reaches
  the world only through ports passed to it.
- **Arenas, not pointer graphs.** The DOM, the box tree and the fragment tree are arenas of records addressed by
  integer ids. Parent, child and sibling links are ids; later stages attach data in side tables keyed by those ids.
  That gives cheap snapshots, cheap diffing for incremental updates, no reference cycles, and trees that serialize
  directly into a recording.
- **Deterministic.** With the same inputs and the same port answers, a stage produces the same output. Time and
  randomness are ports too (Clock, Entropy), so a page load can be recorded as "inputs plus port answers" and replayed
  exactly, and the Trace of the replay must equal the Trace of the recording.

## The ports

Ports are defined in `src/ports/`, each with an in-memory adapter used by tests and by replay. Real adapters live with
the front end that chooses them.

| Port | Responsibility | In-tree adapter | Real adapters (later) |
|---|---|---|---|
| `Fetcher` | every outbound request (HTTP, later TLS, WebSocket) | `MemoryFetcher`, `GuardedFetcher` | sockets plus TLS; a recording proxy |
| `Storage` | cookies, localStorage, sessionStorage, IndexedDB, HTTP cache, offline data and sync, as named areas with atomic batches | `MemoryStorage` | files; an embedded database adapter for persistent profiles and offline sync |
| `JsEngine` | evaluating script in a page realm | `NoScript` | an embedded engine chosen per session; later our own |
| `FontSource` | font data by family, weight and style | `MemoryFontSource` | system fonts, bundled fonts, web fonts |
| `RenderSurface` | where finished frames go | `CaptureSurface` | PNG writer, window, GPU surface |
| `Clock` | all time | `ManualClock` | the system clock |
| `Entropy` | all randomness | `SeededEntropy` | the operating system generator |
| `Trace` | a structured record of what each stage did | `MemoryTrace` | a tracing exporter; session recordings |

### One outbound choke point

Nothing in the engine opens a connection except through the session's `Fetcher`. A session wraps its Fetcher in a
`GuardedFetcher` that carries the session's **capability grants** (today: the origins, files and read directories it may reach) and refuses every
other request before the inner Fetcher sees it. Subresources, redirects, script-initiated fetches and, later,
WebSockets and workers all pass the same gate, so "this agent may only touch these origins" is enforced in one place
and is testable with an in-memory Fetcher. Grants are parsed and normalized when the session is built and compared as parsed URLs, never as string prefixes: an
http(s) request needs an equal origin tuple, and a `file:` request needs the exact normalized file or a place under a
granted directory, so `..`, percent-encoded dots and encoded separators cannot step outside a grant. The command
line reads a file in two steps, each with its own gate: the session grant (the target, plus `--allow fs.read=<dir>`
for more read directories; the working directory is always readable) and the program's own `fs.read` capability from
`wj.toml`, which the file adapter checks again on the final path and reports as a plain error. Reading outside the
project therefore takes both `--allow fs.read=<dir>` and a wider `fs.read` in `wj.toml`.
The grants grow with the engine (methods, cookies, storage areas, script
on or off) without new choke points.

## Why not pure hexagonal

Pure hexagonal architecture would put an interface between every pair of stages. A browser core is not a set of
interchangeable services; it is a data pipeline with hot loops: the tokenizer touches every character, selector
matching runs for every element and rule, layout and painting visit every box. Interfaces there cost dispatch in the
innermost loops, hide the data layout we need to make those loops fast, and add swappability nobody needs (there is
one correct HTML tokenizer). So ports stand only where something genuinely varies: the outside world (network, disk,
time, randomness, screens) and engines we want to choose per session (script, fonts, storage backends). Between
stages, the contract is plain data: tokens, the DOM arena, style tables, fragments, display lists.

## Why not ECS or actors first

An entity-component-system fits workloads with many similar entities updated every frame by independent systems.
A document is a tree whose semantics are order-dependent (the cascade, tree construction, inline layout), and most
of its work is a dependency chain of stages rather than parallel systems over flat components. The id-addressed arenas
keep the useful part of ECS (data-oriented storage, side tables keyed by id) without making tree order an afterthought.

An actor-first design (every frame, worker or subsystem as a message-passing process) buys isolation and concurrency
at the price of nondeterministic interleavings and harder replay. We start single-threaded per page with explicit
ports, which keeps every load reproducible; isolation comes from capability grants first, then from one process per
site and operating-system sandboxing on later milestones. Parallelism will be added inside stages (style and layout
are naturally parallel over subtrees) where it does not change results.

## Building on Windjammer packages

Ambergate uses Windjammer's own libraries wherever they fit, and improves them when they do not:

- **windjammer-ui**: its layout engine for flex and grid containers (block and inline flow are ours), its text shaping
  and line layout, its paint backends (CPU for headless screenshots, GPU for windows) and its accessibility tree
  bridge. A windowed shell for people (milestone M5) is built on windjammer-ui.
- **windjammer-ecosystem packages**: candidates include the tracing package behind the Trace port, cookie and MIME
  helpers inside `net`, and the command-line argument parser for the shell.

## Module boundaries

`src/lib.wj` is the root. Each pipeline stage is one module (`url`, `html`, `dom`, `css`, `style`, `layout`, `paint`,
`net`, `js`); `ports` defines the interfaces; `agent` (DevTools Protocol, WebDriver BiDi, snapshots, record and replay)
and `shell` (the command line, later a windowed browser) are front ends that assemble a session from ports and run the
pipeline. Dependencies point inward: front ends depend on stages, stages depend on `dom` and `ports`, and `ports`
depends on nothing. [MODULE_MAP.md](MODULE_MAP.md) lists what each module owns.
