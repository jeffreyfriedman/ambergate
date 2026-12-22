# Parser fuzzer

Deterministic, seedable fuzzing of the parsers and extraction. Every random choice comes from the Entropy port, so a
finding replays from `(target, seed, iteration)`, or from the case file the runner writes.

Targets: `tokenizer`, `tree-document`, `tree-fragment`, `url`, `css-tokenizer`, `css-parser`, `extract`.

```
wj run --interpret tools/fuzz --list
wj run --interpret tools/fuzz --seed 1 --iterations 400            # the fixed run CI does on every pull request
wj run --interpret tools/fuzz --target url --seed 9 --minutes 30   # a timed run of one target
wj run --interpret tools/fuzz --replay path/to/finding.case
```

Run it from the repository root. Seeds come from the pinned conformance suites when `tools/fetch-conformance.sh` has
fetched them, and from a built-in vocabulary otherwise.

What counts as a finding: a crash (the runner leaves a marker file, and the next start turns it into `crash-*.case`);
a tree whose parent, child and sibling links disagree; serialize, parse, serialize that changes the text for trees
the standard says survive the trip; a URL or CSS value that does not round-trip; unbalanced Markdown fences; an
outline that is not valid JSON; a NUL in extracted text; a parse that exceeds its step budget (quadratic behavior
counts); with `--time-budget-ms`, a case that takes too long.

Findings are minimized with delta debugging and written under `.wj-cache/fuzz/findings/` (ignored by git). When a
finding is fixed, copy its case file to `tests/fuzz/corpus/`; `tests/fuzz` replays that directory on every run.
Slow paths that are known and tracked live in `tests/fuzz/known.txt` as `target kind` lines; they are reported but do
not fail a run.

The runner is a project of its own because it is the one part that writes files, which needs a write grant for
`.wj-cache` only. The library in `src/fuzz/` never touches the file system.
