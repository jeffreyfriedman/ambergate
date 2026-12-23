# Ambergate

**An agent-first web browser engine, written in Windjammer.**

Ambergate loads, parses, styles and lays out real web pages for software that browses on someone's behalf: test
runners, crawlers, research tools and AI agents. It is built for them from the first line, and it grows, rung by rung,
toward a browser people use every day.

## Why another engine

- **Agent-first.** Headless by default, with a semantic page snapshot (text, structure, geometry, accessibility roles)
  as a first-class output next to pixels. Automation speaks the Chrome DevTools Protocol and WebDriver BiDi.
- **Deterministic record and replay.** Every page load is a pure pipeline fed by explicit ports: network, storage,
  clock, randomness, fonts, script engine. Record a session once and replay it byte for byte, on any machine, as a test,
  a bug report or a benchmark.
- **Capability-scoped sessions.** All outbound traffic leaves through one choke point that carries the session's
  grants. A session that may only reach `https://docs.example` cannot reach anything else, by construction.
- **Light builds.** A small core that builds fast on modest hardware, with heavy parts (a script engine, GPU
  compositing) behind ports so you only pay for what a session needs.
- **Spec-driven and measured.** Written from the WHATWG and W3C specifications, and scored against html5lib-tests and
  the web-platform-tests at pinned commits. Every milestone has numeric gates ([ROADMAP.md](ROADMAP.md)).

## Status

Early: this is the scaffold. The module layout, the ports and their in-memory adapters, the command line and the CI
gates are in place; the URL parser and the HTML tokenizer are the first pipeline stages under way. See
[ROADMAP.md](ROADMAP.md) for the ladder from M0 (parse and extract) to M6 (daily driver).

## Try it

Ambergate is a Windjammer package. With the pinned `wj` (see "Toolchain" below):

```sh
wj test --interpret                                   # run the test suite in the interpreter
wj run --interpret --bin ambergate . version           # ambergate 0.1.0
wj run --interpret --bin ambergate . parse-html tests/shell/fixtures/page.html
wj run --interpret --bin ambergate . extract tests/shell/fixtures/page.html --format markdown   # or a URL; text|markdown|outline|json
wj run --interpret --bin ambergate . layout tests/shell/fixtures/page.html --viewport 800x600   # box tree with x, y, w, h
tools/fetch-conformance.sh                            # html5lib-tests and WPT subsets into .cache/
```

Reads are bounded by the project directory (the nearest `wj.toml` above the working directory), so `extract` works from any
subdirectory. Symbolic links are resolved first: a link that leaves a granted directory is denied, and a dangling link or a
link loop is refused. A `file://host/...` URL with a host other than `localhost` is refused, and `--allow file:///` (the whole
disk) is a usage error. One toolchain limit: a link that leaves the whole project is stopped by the runtime's own `fs.read`
gate (exit 126) before the program can print a message. Reading a file while running from a directory outside the project is stopped by
the same gate. A project reached through a symbolic-link spelling of its directory (on macOS, `/tmp/x` for `/private/tmp/x`)
is read by the real path only: the other spelling is refused, and the refusal names the project directory to use. A hard link cannot be told apart from an ordinary file, so a hard link inside a granted directory is read
like any other file in it. The commands above are checked by `tests/shell/readme_test.wj`, which runs each one from the
repository root.

## Toolchain

`wj.toml` pins the compiler by its source key (`[toolchain] wj`, the ten hex digits after `+` in `wj --version`). CI
builds the public Windjammer commit named by `WINDJAMMER_REF` in `.github/workflows/ci.yml` and checks that the binary
reports the pinned key. Any `wj` whose `--version` shows that key is the right one.

## Learn more

- [ARCHITECTURE.md](ARCHITECTURE.md): ports at the edges, a staged pipeline in the core, and why.
- [MODULE_MAP.md](MODULE_MAP.md): every module and what it owns.
- [CONTRIBUTING.md](CONTRIBUTING.md): how to build, test and send a change.

## License

Dual-licensed under [MIT](LICENSE-MIT) or [Apache 2.0](LICENSE-APACHE), at your option.
