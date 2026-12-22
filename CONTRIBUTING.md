# Contributing to Ambergate

Thank you for helping build an engine. A few rules keep it fast to review and safe to depend on.

## Build and test

- Use the `wj` that matches the `[toolchain] wj` key in `wj.toml` (README, "Toolchain").
- `wj check .` and `wj test --interpret` must pass. Every behavior gets a test under `tests/<module>/`.
- `tools/fetch-conformance.sh` fetches the conformance data (html5lib-tests, WPT subsets) at pinned commits into the
  ignored `.cache/` directory. Never commit that data.

## Writing code

- **From the specifications.** Implement from the WHATWG, W3C and IETF texts. Other engines are a source of design
  ideas only: do not copy, vendor or translate their code.
- **Respect the architecture.** Pipeline stages are pure functions of their inputs and the ports they receive; only
  `src/ports/` defines ports. Read [ARCHITECTURE.md](ARCHITECTURE.md) before adding a dependency between modules.
- **One module, one responsibility.** Add or update the module's line in [MODULE_MAP.md](MODULE_MAP.md) in the same
  change.
- **American English** in code and docs (the one house exception is "grey"). CI runs `tools/us_english_gate.wj`.

## Pull requests

- One topic per pull request, with its tests and, for parser work, the conformance numbers before and after.
- CI must be green: tests, the spelling gate, the private-names gate and the conformance fetch. The private-names
  gate reads its terms from a maintainers' secret; on pull requests from forks it skips, and a maintainer runs it.
- By contributing you agree that your work is licensed under MIT or Apache 2.0, at the user's option.
