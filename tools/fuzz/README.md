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
outline that is not valid JSON; a NUL in extracted text; a tree-builder scan site that exceeds its step budget
(quadratic behavior counts); with `--time-budget-ms`, a case that takes too long.

The round trip covers containers, block and phrasing elements, void elements, raw-text parents (`style`, `script`,
`xmp`, `iframe`, `noembed`, `noframes`) and `template`; the exclusions and their reasons are in the header of
`round_trip_applies` in `src/fuzz/oracle_html.wj`. The generator builds well-formed markup from that subset so the
branches are reached at every seed (`tests/fuzz` counts the hits at seed 1).

Output is deterministic: standard output is a pure function of the options, so two runs with the same seed and
`--iterations` print the same bytes. Elapsed time is printed to stderr only with `--timing`. A `--minutes` run stops on
the clock, so its case count varies.

Options are checked: an unknown option or target, a missing value or a number that does not parse is a usage error
(exit 2).

Findings are minimized with delta debugging and written under `.wj-cache/fuzz/findings/` (ignored by git). When a
finding is fixed, copy its case file to `tests/fuzz/corpus/`; `tests/fuzz` replays that directory on every run.
Slow paths that are known live in `tests/fuzz/known.txt`, one `target kind <= ceiling  # construct` line each. For the
step budget the kind names the scan site (`tree-steps-<site>`, sites in `src/html/tree_sites.wj`) and the ceiling is
steps per input unit. A listed finding within its ceiling is reported as KNOWN and does not fail a run; any other site,
unattributed work, or a listed site past its ceiling fails it. Only tree construction is step-counted: the tokenizer,
URL and CSS targets have no counter, so a quadratic path there shows up only under `--time-budget-ms`.

The runner is a project of its own because it is the one part that writes files, which needs a write grant for
`.wj-cache` only. The library in `src/fuzz/` never touches the file system.
