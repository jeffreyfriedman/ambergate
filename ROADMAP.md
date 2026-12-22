# Roadmap

Ambergate climbs a ladder. Each rung is useful on its own, and each has numeric gates: a rung is reached when its
numbers are met in CI, not when its features are written. Conformance numbers come from html5lib-tests and the
web-platform-tests (WPT) at the commits pinned in `tools/fetch-conformance.sh`.

| Rung | What it delivers | Gates |
|---|---|---|
| **M0 Parse and extract** | encoding sniffing, the HTML tokenizer and tree builder, the DOM, URL parsing, fetching over HTTP(S), DOM-to-Markdown, an accessibility-style outline (no CSS yet) | HTML tree construction tests **>= 95%**; WPT `url/` **>= 90%**, `encoding/` **>= 80%**; a 1,000-site corpus parses with **0 crashes**, and **24 h** of parser fuzzing finds nothing; Markdown extraction matches a reference rendering on **>= 90%** of a 100-page corpus |
| **M1 Styled static renderer** | CSS syntax, Selectors Level 4, the cascade, computed values, `var()` and `calc()`, block and inline flow with floats, flex, fonts, borders, backgrounds, images, headless PNG output | WPT `css/css-syntax` and `css/selectors` **>= 70%**, `css/css-flexbox` **>= 60%**; reftest subset **>= 50%**; screenshots of 100 static pages within the diff threshold of a reference browser on **>= 80%**; memory per static page **<= 1/5** of a mainstream headless browser |
| **M2 Agent alpha** | the JsEngine port with a first engine, DOM bindings, events, timers, fetch and XHR, the HTML event loop; a DevTools Protocol subset; semantic snapshots with geometry; session record and replay | WPT `dom/` **>= 70%**, `html/webappapis` subset **>= 50%**, **>= 300,000** WPT subtests passing in total; **30** Puppeteer and **30** Playwright smoke scripts pass; on a 100-URL corpus, memory **<= 1/4** and wall time **<= 2x** a mainstream headless browser; replay of any recorded session is **byte-identical** |
| **M3 Agent beta** | grid, tables, positioned layout, forms and validation, iframes, cookies and storage, shadow DOM, WebDriver BiDi, capability grants per session, WebMCP | **>= 1,000,000** WPT subtests; load and extraction equivalent to a reference browser on **>= 85%** of the top 1,000 sites; WebArena task success within **5 points** of the same agent on a reference browser |
| **M4 Agent 1.0** | one process per site, HTTP/2, service-worker basics, hardened networking, a security review, fuzzing in CI, published benchmarks | **>= 1,740,000** WPT subtests; WebArena within **2 points** of a reference browser; a **72 h** soak with no leaks; memory **<= 1/5** and CPU **<= 1/3** of a mainstream headless browser; **0** open critical fuzz findings |
| **M5 Human preview** | a windowed shell on windjammer-ui, GPU compositing, scrolling, text editing and IME, selection, developer tools over the DevTools Protocol, an operating-system sandbox | Speedometer 3 runs to completion; **100** daily-use sites usable in scripted tasks; screen-reader smoke tests pass through the platform accessibility bridge; **>= 1,900,000** WPT subtests |
| **M6 Daily driver** | media, canvas, WebGL and WebGPU, an extensions subset, sync, updates, our own script engine by default | **~2,200,000** WPT subtests; a Speedometer 3 score at or above the leading independent engine of the day; crash rate per 1,000 sessions under target; **30 days** of daily use by the team that builds it |

## Principles along the way

- **Pixels and geometry early.** Agents get layout boxes from M1, so they never have to fall back to another browser
  to find out where something is.
- **Security from the start.** Parser fuzzing from M0, the capability choke point from the first commit, process per
  site at M4, an operating-system sandbox at M5.
- **Light builds stay a feature.** Build time and memory on modest machines are measured and ratcheted like any other
  gate; heavy optional parts stay behind ports.
