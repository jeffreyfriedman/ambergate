#!/bin/sh
# Fetch conformance test data at pinned upstream commits into the gitignored cache (.cache/conformance/).
# The data is never vendored: CI and local runs both call this script, and the pins below decide what they test.
#
#   html5lib       html5lib-tests: tokenizer/, encoding/ and serializer/ (tree construction moved to WPT)
#   wpt            WPT subsets: html/syntax/parsing/resources (tree-construction .dat files), url/resources,
#                  encoding/resources
#
#   selectors      WPT css/selectors/parsing (selector parse and serialization tests) and the data-driven
#                  dom/nodes selector matching tests (selectors.js and its test document), at the WPT pin
#
# Usage: tools/fetch-conformance.sh [all|html5lib|wpt|css|selectors]...   (default: all)
# Prints one line per suite, `<suite> <directory>`. A suite already in the cache at its pin is not fetched again.
# Works from any clone location: every path is derived from this script's own directory. Needs git and network
# access to github.com only.
set -eu

HTML5LIB_TESTS_COMMIT="c5495c539ca8a79c3c5107f5f14010bcff9a35d5"
WPT_COMMIT="db49fbe837e09ba20962e232f6cd5c5085e5cde3"
CSS_PARSING_TESTS_COMMIT="203ce36bffd617db7f118c551e32794561fb273d"
CSS_PARSING_FILES="An+B blocks_contents component_value_list declaration_list one_component_value one_declaration one_rule rule_list stylesheet stylesheet_bytes"
WPT_DIRS="html/syntax/parsing/resources url/resources encoding/resources mimesniff/mime-types/resources fetch/data-urls/resources"
SELECTORS_PATHS="css/selectors/parsing dom/nodes/selectors.js dom/nodes/ParentNode-querySelector-All-content.html dom/nodes/ParentNode-querySelector-All.js dom/nodes/ParentNode-querySelector-All.html"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="$ROOT/.cache/conformance"

# checkout <dir> <repo-url> <commit> [sparse dirs...]: a shallow, blob-filtered fetch of one commit, then removes .git.
checkout() {
  dir="$1"; url="$2"; commit="$3"; shift 3
  rm -rf "$dir"
  mkdir -p "$dir"
  git -c init.defaultBranch=main init -q "$dir"
  if [ $# -gt 0 ]; then
    git -C "$dir" sparse-checkout set --no-cone "$@"
  fi
  git -C "$dir" fetch -q --depth 1 --filter=blob:none "$url" "$commit"
  git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
  got="$(git -C "$dir" rev-parse HEAD)"
  [ "$got" = "$commit" ] || { echo "fetch-conformance: $url gave $got, want $commit" >&2; exit 1; }
  rm -rf "$dir/.git"
}

html5lib() {
  dir="$CACHE/html5lib-tests/$HTML5LIB_TESTS_COMMIT"
  if [ ! -f "$dir/.complete" ]; then
    checkout "$dir" https://github.com/html5lib/html5lib-tests.git "$HTML5LIB_TESTS_COMMIT"
    [ -d "$dir/tokenizer" ] || { echo "html5lib-tests: no tokenizer/ in $dir" >&2; exit 1; }
    touch "$dir/.complete"
  fi
  echo "html5lib $dir"
}

wpt() {
  dir="$CACHE/wpt/$WPT_COMMIT"
  if [ ! -f "$dir/.complete" ]; then
    # shellcheck disable=SC2086 # WPT_DIRS is a list of paths
    checkout "$dir" https://github.com/web-platform-tests/wpt.git "$WPT_COMMIT" $WPT_DIRS
    for d in $WPT_DIRS; do
      [ -d "$dir/$d" ] || { echo "wpt: no $d in $dir" >&2; exit 1; }
    done
    touch "$dir/.complete"
  fi
  echo "wpt $dir"
}

# css: the community css-parsing-tests JSON files, in .cache/conformance/css/<pin> (src/conformance/cache.wj resolves it).
css() {
  dir="$CACHE/css/$CSS_PARSING_TESTS_COMMIT"
  if [ ! -f "$dir/.complete" ]; then
    rm -rf "$dir"
    mkdir -p "$dir"
    base="https://raw.githubusercontent.com/SimonSapin/css-parsing-tests/$CSS_PARSING_TESTS_COMMIT"
    for f in $CSS_PARSING_FILES; do
      enc=$(printf '%s' "$f" | sed 's/+/%2B/')
      curl -fsSL --retry 3 -o "$dir/$f.json" "$base/$enc.json"
    done
    touch "$dir/.complete"
  fi
  echo "css $dir"
}

# selectors: the selector tests of WPT, in .cache/conformance/selectors/<WPT pin>.
selectors() {
  dir="$CACHE/selectors/$WPT_COMMIT"
  if [ ! -f "$dir/.complete" ]; then
    # shellcheck disable=SC2086 # SELECTORS_PATHS is a list of paths
    checkout "$dir" https://github.com/web-platform-tests/wpt.git "$WPT_COMMIT" $SELECTORS_PATHS
    for p in $SELECTORS_PATHS; do
      [ -e "$dir/$p" ] || { echo "selectors: no $p in $dir" >&2; exit 1; }
    done
    touch "$dir/.complete"
  fi
  echo "selectors $dir"
}

[ $# -eq 0 ] && set -- all
for suite in "$@"; do
  case "$suite" in
    all) html5lib; wpt; css; selectors ;;
    html5lib) html5lib ;;
    wpt) wpt ;;
    css) css ;;
    selectors) selectors ;;
    *) echo "fetch-conformance: unknown suite: $suite (all, html5lib, wpt, css, selectors)" >&2; exit 2 ;;
  esac
done
