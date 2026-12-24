#!/bin/sh
# Mutation gate: each mutant plants a bug in the DOM core, the HTML tree builder or the extraction stage and its
# suite must turn red. The file is restored after every mutant. The gate fails closed: every test target is run once
# unmutated first and must be green, and a mutant run that times out (exit 124) is INVALID, never "killed".
# A mutant that breaks a run-time bound (an exponential or quadratic blowup) is listed with a sixth argument,
# `timeout`: for it alone the suite timing out against a green baseline is the kill.
# Usage: [MUST_FAIL_ONLY=tests/html] [MUST_FAIL_TIMEOUT=20] scripts/must-fail.sh [wj-binary]
set -u
WJ="${1:-wj}"
TIMEOUT="${MUST_FAIL_TIMEOUT:-20}"
cd "$(dirname "$0")/.." || exit 2
FAIL=0
CHECKED=" "
BAD=" "
# Runs a test target's unmutated baseline once; returns non-zero (and reports) when it is not green.
baseline_ok() {
    target="$1"
    case "$CHECKED" in *" $target "*) return 0 ;; esac
    case "$BAD" in *" $target "*) return 1 ;; esac
    "$WJ" test --interpret -j 2 --timeout "$TIMEOUT" "$target" >/dev/null 2>&1
    brc=$?
    if [ "$brc" -ne 0 ]; then
        echo "BASELINE $target: INVALID (unmutated suite exit $brc$([ "$brc" -eq 124 ] && echo ', timed out'); mutants on it prove nothing)"
        BAD="$BAD$target "; FAIL=1; return 1
    fi
    CHECKED="$CHECKED$target "
    return 0
}
run_mutant() {
    file="$1"; from="$2"; to="$3"; name="$4"; target="${5:-tests/dom}"; kill_by="${6:-}"
    # MUST_FAIL_ONLY=tests/html runs just the mutants whose test target starts with that prefix.
    case "$target" in "${MUST_FAIL_ONLY:-}"*) ;; *) return ;; esac
    if [ "$target" != "tools/private_names_gate.wj" ] && ! baseline_ok "$target"; then
        echo "MUTANT $name: INVALID (baseline not green)"; return
    fi
    cp "$file" "$file.orig"
    python3 - "$file" "$from" "$to" <<'PY'
import sys
p, a, b = sys.argv[1:4]
s = open(p).read()
if a not in s:
    sys.exit(3)
open(p, "w").write(s.replace(a, b, 1))
PY
    rc=$?
    if [ "$rc" -ne 0 ]; then
        mv "$file.orig" "$file"; echo "MUTANT $name: pattern not found"; FAIL=1; return
    fi
    if [ "$target" = "tools/private_names_gate.wj" ]; then
        # The gate's own self-test is its suite: killed only when it reports a self-test FAIL line.
        out=$(AMBERGATE_FORK_PR=true AMBERGATE_DENYLIST= "$WJ" run --interpret "$target" --self-test 2>&1)
        if echo "$out" | grep -q "self-test FAIL"; then
            echo "MUTANT $name: killed"
        else
            echo "MUTANT $name: SURVIVED (self-test stayed green)"; FAIL=1
        fi
    else
        "$WJ" test --interpret -j 2 --timeout "$TIMEOUT" "$target" >/dev/null 2>&1
        rc=$?
        if [ "$rc" -eq 0 ]; then
            echo "MUTANT $name: SURVIVED (suite stayed green)"; FAIL=1
        elif [ "$rc" -eq 124 ] && [ "$kill_by" = "timeout" ]; then
            echo "MUTANT $name: killed (timeout; its test bounds the run time and the baseline is green)"
        elif [ "$rc" -eq 124 ]; then
            echo "MUTANT $name: INVALID (suite timed out, so no assertion caught it)"; FAIL=1
        else
            echo "MUTANT $name: killed"
        fi
    fi
    mv "$file.orig" "$file"
}
run_mutant tools/private_names_gate.wj "line = strings.substring(line, 2, line.len())" "line = line" word-flag-not-stripped tools/private_names_gate.wj
run_mutant tools/private_names_gate.wj "return !term.word || after >= hay.len()" "return true || after >= hay.len()" word-flag-no-end-boundary tools/private_names_gate.wj
run_mutant tools/private_names_gate.wj "let bounded = !term.word || pos == 0" "let bounded = true || pos == 0" word-flag-no-start-boundary tools/private_names_gate.wj
run_mutant tools/private_names_gate.wj "let word = strings.starts_with(line, \"w!\")" "let word = false" word-flag-ignored tools/private_names_gate.wj
run_mutant src/dom/tree.wj "doc.prevs[node] = last" "doc.prevs[node] = -1" append-prev-link
run_mutant src/dom/tree.wj "doc.prevs[before] = node" "doc.prevs[before] = pr" insert-before-prev-link
run_mutant src/dom/tree.wj "if last >= 0 { doc.nexts[last] = node }" "if last >= 0 { doc.nexts[last] = -1 }" append-next-link
run_mutant src/dom/insert.wj "for n in nodes { remove_node(doc, n, true) }" "for n in nodes { }" insert-fragment-skips-detach
run_mutant src/dom/insert.wj "traverse::is_host_including_inclusive_ancestor(doc, node, parent)" "traverse::is_inclusive_ancestor(doc, node, parent)" template-cycle-host-walk
run_mutant src/dom/create.wj "if !names::is_valid_element_local_name(local)" "if !names::is_name(local)" create-element-old-name-rule
run_mutant src/dom/attrs.wj "if !names::is_valid_attribute_local_name(qname)" "if !names::is_name(qname)" set-attribute-old-name-rule
run_mutant src/dom/create.wj "if !names::is_valid_doctype_name(name)" "if !names::is_name(name)" doctype-old-name-rule
run_mutant src/dom/names.wj "if at < 0 && ch == ':' { at = k }" "if ch == ':' { at = k }" extract-splits-at-last-colon
run_mutant src/dom/document.wj "gen: self.owner_gens[id.index], arena" "gen: self.gens[o], arena" owner-id-not-generation-checked
run_mutant src/dom/document.wj "id.arena == self.arena && id.index >= 0" "id.index >= 0" node-id-ignores-arena
run_mutant src/dom/iter.wj " || parent.same(self.current) { return NodeId::none() }" " { return NodeId::none() }" walker-children-climb-past-current
run_mutant src/dom/insert.wj "tree::queue_child_list(doc, parent, added, removed, prev, reference)" "tree::queue_child_list(doc, parent, added, removed, prev, NodeId::none())" replace-child-record-next-sibling
run_mutant src/dom/serialize.wj "if pub_id.len() > 0 || sys_id.len() > 0 {" "if pub_id.len() > 0 {" doctype-system-id-only
run_mutant src/dom/names.wj "if element { is_valid_element_local_name(local) } else" "if false { is_valid_element_local_name(local) } else" extract-element-uses-attribute-rule
run_mutant src/dom/serialize.wj "push_children(doc, contents, depth + 2, nodes, depths)" "push_children(doc, contents, depth + 1, nodes, depths)" serialize-template-contents-depth tests/dom/deep_test.wj
run_mutant src/dom/clone.wj "tree::link_before(doc, to.index, cc.index, -1)" "tree::link_before(doc, to.index, cc.index, doc.firsts[to.index])" clone-reverses-children tests/dom/clone_test.wj
run_mutant src/extract/text.wj "self.pending_space = true" "self.pending_space = false" text-drops-whitespace-collapse tests/extract/text_test.wj
run_mutant src/extract/text.wj "if t == \"p\" { out.require(2) } else if html::is_block(t) { out.require(1) }
" "if html::is_block(t) { out.require(1) }
" text-paragraph-line-count tests/extract/text_test.wj
run_mutant src/extract/md_writer.wj "self.cur += md_escape::escape_word(w, ls, self.cell > 0, self.heading > 0)" "self.cur += w" markdown-skips-escape tests/extract/markdown_test.wj
run_mutant src/extract/markdown.wj "strings::spaces(marker.len() as int)" "strings::spaces(0)" markdown-list-nesting-indent tests/extract/markdown_test.wj
run_mutant src/extract/md_escape.wj "if c == 124 && cell { esc = true }" "" markdown-table-pipe-escape tests/extract/markdown_test.wj
run_mutant src/extract/accname.wj "let by_ref = labeled_by(doc, idx, el)
    if by_ref.len() > 0 { return by_ref }
    let al = strings::collapse_ws(html::attr(doc, el, \"aria-label\"))
    if al.len() > 0 { return al }" "let al = strings::collapse_ws(html::attr(doc, el, \"aria-label\"))
    if al.len() > 0 { return al }
    let by_ref = labeled_by(doc, idx, el)
    if by_ref.len() > 0 { return by_ref }" outline-name-precedence tests/extract/outline_test.wj
run_mutant src/extract/outline.wj "html::is_hidden(doc, n) || accname::is_aria_hidden(doc, n)" "html::is_hidden(doc, n)" outline-shows-aria-hidden tests/extract/outline_test.wj
run_mutant src/extract/md_escape.wj "if i == 0 && hash_only { esc = true }" "" markdown-heading-trailing-hash tests/extract/markdown_test.wj
run_mutant src/extract/md_escape.wj "if n == 0 && c == 32 && spaces < 3 { spaces += 1 }" "if false { spaces += 1 }" markdown-fence-indented-ticks tests/extract/markdown_test.wj
run_mutant src/extract/md_escape.wj "else if c == 124 && cell { out += \"%7C\" }" "" markdown-cell-destination-pipe tests/extract/markdown_test.wj
run_mutant src/extract/md_escape.wj "escape_word(strings::collapse_ws(s), false, cell, false)" "escape_word(strings::collapse_ws(s), false, false, false)" markdown-cell-alt-pipe tests/extract/markdown_test.wj
run_mutant src/extract/markdown.wj "code_span(if w.cell > 0 { flat.replace" "code_span(if false { flat.replace" markdown-cell-pre-pipe tests/extract/markdown_test.wj
# HTML tree builder: each mutant must turn its focused test file red.
run_mutant src/html/tree_adoption.wj "pub const OUTER_LOOP_LIMIT: int = 8" "pub const OUTER_LOOP_LIMIT: int = 9" adoption-outer-loop-limit tests/html/tree_adoption_test.wj
run_mutant src/html/tree_adoption.wj "pub const OUTER_LOOP_LIMIT: int = 8" "pub const OUTER_LOOP_LIMIT: int = 7" adoption-outer-loop-limit-low tests/html/tree_adoption_test.wj
run_mutant src/html/tree_format.wj "if !set.contains(attr_key(a)) { return false }" "let mut f = false; for q in attrs { tb.step(tree_sites::FORMAT_PUSH); if attr_key(q) == attr_key(a) && set.contains(attr_key(q)) { f = true } }; if !f { return false }" noahs-ark-pairwise-compare tests/html/tree_noah_test.wj
run_mutant src/html/tree_insert.wj "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: tb.open[table] }" "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: NodeId::none() }" foster-parent-placement tests/html/tree_foster_test.wj
run_mutant src/html/tree_insert.wj "if tb.template_count == 0 { -1 } else { last_key_index(tb, \"template\") }" "last_key_index(tb, \"template\")" foster-template-scan-always tests/html/tree_robust_test.wj
run_mutant src/html/tree_insert.wj "if tb.foster && is_table_part_key(tb.key_of(target)) {" "if false && is_table_part_key(tb.key_of(target)) {" foster-parenting-disabled tests/html/tree_foster_test.wj
run_mutant src/html/tree_quirks.wj 'p.starts_with("-//w3c//dtd xhtml 1.0 frameset//") || p.starts_with("-//w3c//dtd xhtml 1.0 transitional//")' 'p.starts_with("-//w3c//dtd xhtml 1.0 frameset//")' quirks-xhtml-transitional tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj 'p == "-//w3o//dtd w3 html strict 3.0//en//" || ' '' quirks-exact-public-id tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj 'if !has_system && (p.starts_with("-//w3c//dtd html 4.01 frameset//")' 'if has_system && (p.starts_with("-//w3c//dtd html 4.01 frameset//")' quirks-401-system-id-polarity tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj '"-//ietf//dtd html//",' '"-//zzz//",' quirks-prefix-table-entry tests/html/tree_quirks_test.wj
# The fuzzer's oracles and harness: each planted fault must turn tests/fuzz red.
run_mutant src/fuzz/oracle_tree.wj 'pub fn link_problem(d: Document) -> string {
' 'pub fn link_problem(d: Document) -> string {
    return ""
' fuzz-link-oracle-always-clean tests/fuzz
run_mutant src/fuzz/oracle_tree.wj 'if (f < 0) != (l < 0) {' 'if false {' fuzz-oracle-ignores-half-empty-child-list tests/fuzz
run_mutant src/fuzz/oracle_html.wj 'else if cp == 60 && !attribute { out += "&lt;" }' 'else if cp == 60 && !attribute { out += "<" }' fuzz-serializer-skips-text-escape tests/fuzz
run_mutant src/fuzz/oracle_html.wj 'else if cp == 34 && attribute { out += "&quot;" }' 'else if cp == 34 && attribute { out += "\"" }' fuzz-serializer-skips-attribute-quote tests/fuzz
run_mutant src/fuzz/oracle_text.wj 'if open_ch != "" { return' 'if false { return' fuzz-oracle-accepts-open-fence tests/fuzz
run_mutant src/fuzz/oracle_text.wj 'violation("outline-json", ' 'violation("outline-json-ignored", ' fuzz-oracle-renames-json-kind tests/fuzz
run_mutant src/fuzz/minimize.wj 'checks += 1
            if still(from_cps(candidate)) {
                cps = candidate
                parts' 'checks += 0
            if still(from_cps(candidate)) {
                cps = candidate
                parts' fuzz-minimizer-ignores-check-budget tests/fuzz
run_mutant src/fuzz/rng.wj '(self.src.next_u31() / 64) % n' 'self.src.next_u31() % 4' fuzz-rng-loses-range tests/fuzz
run_mutant src/fuzz/casefile.wj 'let input = text[at + 5..]' 'let input = text[at + 4..]' fuzz-casefile-input-offset tests/fuzz
run_mutant src/extract/markdown.wj 'if strike_depth == 0 {' 'if true {' markdown-nested-strike-fence tests/fuzz
run_mutant src/css/serialize.wj '"#${serialize_name(value, is_id)}"' '"#${serialize_name(value, false)}"' css-id-hash-start-escape tests/css/serialize_pairs_test.wj
# The step budget: a new quadratic scan must fail the run even with known.txt in force (known.txt covers no site that
# deep nesting uses), whether it reports no site or borrows the name of a site that is listed elsewhere.
run_mutant src/html/tree_stack.wj 'tb.keys.push(key)
    tb.on_stack.insert(el.index)' 'tb.keys.push(key)
    for _k in tb.keys { tb.scan_steps += 1 }
    tb.on_stack.insert(el.index)' fuzz-step-budget-new-quadratic-scan tests/fuzz
run_mutant src/html/tree_stack.wj 'tb.keys.push(key)
    tb.on_stack.insert(el.index)' 'tb.keys.push(key)
    for _k in tb.keys { tb.step(tree_sites::STACK_IN_SCOPE) }
    tb.on_stack.insert(el.index)' fuzz-step-budget-quadratic-scan-under-a-site-name tests/fuzz
run_mutant src/fuzz/known.wj 'if value <= k.ceiling { return KNOWN }' 'if true { return KNOWN }' fuzz-known-ignores-ceiling tests/fuzz
run_mutant src/fuzz/known.wj 'if k.target == target && k.kind == kind {' 'if k.target == target {' fuzz-known-matches-whole-target tests/fuzz
run_mutant src/fuzz/targets.wj 'let steps = if site == 0 { r.scan_steps - attributed } else { r.site_steps[site] }' 'let steps = if site == 0 { 0 } else { r.site_steps[site] }' fuzz-step-budget-drops-unattributed-work tests/fuzz
# Deterministic output: a wall-clock reading in the report must turn the same-seed test red.
run_mutant src/fuzz/session.wj '${r.total} cases, seed' '${r.total} cases in ${std::time::now().timestamp_millis()} ms, seed' fuzz-report-prints-wall-clock tests/fuzz
# The round-trip oracle's void, raw-text and template branches: each fault must turn tests/fuzz red.
run_mutant src/fuzz/oracle_html.wj 'if html && is_void(d.local_name(node)) {' 'if html && false && is_void(d.local_name(node)) {' fuzz-serializer-closes-void-elements tests/fuzz
run_mutant src/fuzz/oracle_html.wj 'out += d.data(node)
                raws += 1' 'out += escape(d.data(node), false)
                raws += 1' fuzz-serializer-escapes-raw-text tests/fuzz
run_mutant src/fuzz/oracle_html.wj 'from = d.template_contents(node)' 'from = node' fuzz-serializer-drops-template-contents tests/fuzz
# Selectors Level 4: matcher and specificity mutants must turn the focused suites red.
run_mutant src/style/matcher.wj "if comb == COMB_DESCENDANT || comb == COMB_CHILD { traverse::parent_element(doc, cur) }" "if comb == COMB_DESCENDANT || comb == COMB_NEXT { traverse::parent_element(doc, cur) }" selector-combinator-child-next-mixed tests/style/match_test.wj
run_mutant src/style/matcher.wj "let mut pos = 1
    let mut s = sibling_step(doc, el, backward)" "let mut pos = 0
    let mut s = sibling_step(doc, el, backward)" selector-nth-child-off-by-one tests/style/match_test.wj
run_mutant src/css/sel_specificity.wj 'if name == "where" { Specificity::zero() }' 'if name == "where" { of_list(list) }' selector-where-specificity tests/css/selector_parse_test.wj
run_mutant src/style/matcher.wj "let mut ci = mode == CASE_INSENSITIVE" "let mut ci = mode != CASE_SENSITIVE" selector-attr-value-case-sensitivity tests/style/attr_test.wj
run_mutant src/style/matcher.wj "if rel == COMB_CHILD { return traverse::parent_element(doc, cur).same(anchor) }" "if rel == COMB_CHILD { return true }" selector-has-child-anchor tests/style/match_test.wj
run_mutant src/style/matcher.wj "if cx.rel == COMB_NEXT && !sibling_comb_after(cx, -1) { return (false, steps) }" "" selector-has-next-sibling-reaches-all-siblings tests/style/review_test.wj
run_mutant src/style/matcher.wj "if doc.is_document(ctx.scope) { return doc.parent(el).same(ctx.scope) }" "if doc.is_document(ctx.scope) { return false }" selector-scope-document-query tests/style/review_test.wj
run_mutant src/style/matcher.wj "if comb == COMB_DESCENDANT { return (false, steps) }" "" selector-descendant-exhaustion-not-global tests/style/steps_test.wj timeout
run_mutant src/style/matcher.wj "                    if comb == COMB_DESCENDANT { return (false, steps) }
" "" selector-descendant-retry-exhaustion-not-global tests/style/steps_test.wj
run_mutant src/style/matcher.wj "have == ascii_lower(want)" "ascii_lower(have) == ascii_lower(want)" selector-element-name-lowercases-both-sides tests/style/review_test.wj
run_mutant src/style/sel_conformance.wj 'else if key == "unexpected" {' 'else if key == "unexpected-x" {' selector-table-reader-stops-at-unexpected-key tests/style/sel_conformance_test.wj
run_mutant src/style/matcher.wj "let mut skip_siblings = false" "let mut skip_siblings = true" selector-failed-step-keeps-sibling-choice-points tests/style/review_test.wj
run_mutant src/style/matcher.wj "                    if comb == COMB_DESCENDANT { return (false, steps) }
                    skip_siblings = true" "                    return (false, steps)
                    skip_siblings = true" selector-resumed-exhaustion-fails-globally tests/style/review_test.wj
run_mutant src/style/matcher.wj "            if !advanced && (comb == COMB_DESCENDANT || comb == COMB_SUBSEQUENT) {" "            if !advanced && (comb == COMB_DESCENDANT || comb == COMB_SUBSEQUENT || comb == COMB_NEXT) {" selector-failed-next-step-treated-as-exhausted tests/style/review_test.wj
# Fetch, MIME, sniffing and the extract command: each mutant must turn its suite red.
run_mutant src/net/fetch.wj "if req.redirect_count >= REDIRECT_LIMIT {" "if req.redirect_count > REDIRECT_LIMIT {" fetch-redirect-limit-off-by-one tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "return Err(network_error(\"too many redirects\"))" "return Ok(response)" fetch-redirect-limit-returns-response tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "status == 303 && method != \"GET\" && method != \"HEAD\"" "status == 304 && method != \"GET\" && method != \"HEAD\"" fetch-303-keeps-post tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "(status == 301 || status == 302) && method == \"POST\"" "(status == 301 || status == 302) && method == \"GET\"" fetch-301-302-keep-post tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "if !same_origin(url, target) {" "if false {" fetch-authorization-kept-cross-origin tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "match parse_relative(loc, url.serialize(false))" "match parse(loc)" fetch-location-not-resolved tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "if !target.has_fragment {" "if false {" fetch-fragment-not-inherited tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "if !is_http_scheme(target.scheme) {" "if false {" fetch-redirect-to-any-scheme tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "Err(FetchError::Denied(u)) => return Err(network_error(\"denied by capability grant: \${u}\"))," "Err(FetchError::Denied(u)) => return Ok(synthetic(u, \"text/plain\", []))," fetch-denied-becomes-empty-page tests/net/fetch_test.wj
run_mutant src/net/mime.wj "let name_cps = lower_ascii(slice(cps, name_start, pos))" "let name_cps = slice(cps, name_start, pos)" mime-parameter-name-case tests/net/mime_test.wj
run_mutant src/net/mime.wj "if ok && !seen.contains(name) {" "if ok {" mime-duplicate-parameter-last-wins tests/net/mime_test.wj
run_mutant src/net/mime.wj "if plain {
                out += self.values[i]" "if true {
                out += self.values[i]" mime-serialize-never-quotes tests/net/mime_test.wj
run_mutant src/net/mime.wj "type_name: from_cps(lower_ascii(type_cps))," "type_name: from_cps(type_cps)," mime-type-case tests/net/mime_test.wj
run_mutant src/net/mime.wj "} else if !m.has_param(\"charset\") && have_charset {" "} else if false {" mime-extract-charset-inheritance tests/net/mime_test.wj
run_mutant src/net/sniff.wj "t == 32 || t == 62" "t == 32" sniff-html-tag-terminator tests/net/sniff_test.wj
run_mutant src/net/sniff.wj "if matches_at(bytes, at, \"<?xml\") { return \"text/xml\" }" "if matches_at(bytes, at, \"<?xmx\") { return \"text/xml\" }" sniff-xml-signature tests/net/sniff_test.wj
run_mutant src/net/sniff.wj "let at = skip_ws(bytes)" "let at = 0" sniff-leading-whitespace tests/net/sniff_test.wj
run_mutant src/net/sniff.wj "(b >= 14 && b <= 26)" "(b >= 14 && b <= 25)" sniff-binary-byte-range tests/net/sniff_test.wj
run_mutant src/net/sniff.wj "if is_apache_bug_value(raw_content_type) { return text_or_binary(resource_header(bytes)) }" "" sniff-apache-bug tests/net/sniff_test.wj
run_mutant src/net/data_url.wj "if data.len() % 4 == 1 { return None }" "" data-url-base64-bad-length tests/net/data_url_test.wj
run_mutant src/net/data_url.wj "let mut pos = 5" "let mut pos = 4" data-url-scheme-prefix tests/net/data_url_test.wj
run_mutant src/net/request.wj "Some(m) => m.charset()," "Some(m) => \"\"," transport-encoding-dropped tests/net/fetch_test.wj
run_mutant src/shell/extract_cmd.wj "        origins.push(g)
    }" "        origins.push(\"https://other.example\")
    }" extract-allow-ignored tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "if o == \"null\" { [] } else { [o] }" "if o == \"null\" { [] } else { [o, \"https://other.example\"] }" extract-grant-too-wide tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "if kind.is_html() || kind.is_xml() {" "if false {" extract-html-not-parsed tests/shell/extract_test.wj
run_mutant src/shell/file_fetcher.wj "if request.method != \"GET\" {" "if false {" file-fetcher-any-method tests/shell/extract_test.wj
# Review fixes: the capability boundary, redirect credentials, header edge cases, Windows paths, linear parsing.
run_mutant src/ports/fetcher.wj "if g.starts_with(\"file://\") && g.ends_with(\"/\") && key.starts_with(g) { return true }" "if key.starts_with(g) { return true }" guard-file-grant-prefix-compare tests/ports/fetcher_test.wj
run_mutant src/ports/fetcher.wj "    if u.scheme == \"file\" {
        if u.opaque_path { return None }
        if has_encoded_separator(u.serialize_path()) { return None }" "    if u.scheme == \"file\" {
        if u.opaque_path { return None }" guard-allows-encoded-separator tests/ports/fetcher_test.wj
run_mutant src/ports/fetcher.wj "return Some(origin(u))
    }
    if u.scheme == \"file\" {
        if u.has_query" "return Some(value)
    }
    if u.scheme == \"file\" {
        if u.has_query" guard-grant-value-not-normalized tests/ports/fetcher_test.wj
run_mutant src/ports/fetcher.wj "if u.has_query || u.has_fragment || u.includes_credentials() { return None }" "" guard-grant-origin-with-userinfo tests/ports/fetcher_test.wj
run_mutant src/ports/fetcher.wj "        return Some(origin(u))
    }
    if u.scheme == \"file\" {
        if u.opaque_path { return None }" "        return Some(\"\${u.scheme}://\${u.host}\")
    }
    if u.scheme == \"file\" {
        if u.opaque_path { return None }" guard-origin-drops-port tests/ports/fetcher_test.wj
run_mutant src/shell/file_fetcher.wj "if u.serialize(true) != spelled && u.serialize(false) != spelled { return None }" "" file-adapter-accepts-unnormalized-url tests/shell/extract_test.wj
run_mutant src/shell/file_fetcher.wj "if lowered.contains(\"%2f\") || lowered.contains(\"%5c\") || lowered.contains(\"%00\") { return None }" "" file-adapter-accepts-encoded-separator tests/shell/extract_test.wj
run_mutant src/shell/file_fetcher.wj "if !self.readable.covers(request.url) {" "if false {" file-adapter-skips-own-capability-check tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "&& !grants(read_dirs).covers(url) {" "&& false {" extract-file-outside-read-dirs tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "if a.starts_with(\"fs.read=\") { read_dirs.push(g) }" "" extract-allow-fs-read-ignored tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "let rel = if has_drive(p) {" "let rel = if false {" file-url-windows-drive-relative tests/shell/extract_test.wj
run_mutant src/shell/extract_cmd.wj "else if is_unc(path) { \"file:\${escaped}\" }" "else if false { \"file:\${escaped}\" }" file-url-unc-treated-as-relative tests/shell/extract_test.wj
run_mutant src/net/fetch.wj "req.headers = headers::without(req.headers, \"cookie\")" "" fetch-cookie-kept-cross-origin tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "req.headers = headers::without(req.headers, \"proxy-authorization\")" "" fetch-proxy-authorization-kept-cross-origin tests/net/fetch_test.wj
run_mutant src/net/fetch.wj "if headers::count(got_headers, \"location\") > 1 {" "if headers::count(got_headers, \"location\") > 2 {" fetch-two-locations-followed tests/net/fetch_test.wj
run_mutant src/net/sniff.wj "{ return text_or_binary(resource_header(bytes)) }" "{ return text_or_binary(bytes) }" sniff-apache-bug-scans-whole-body tests/net/sniff_test.wj
run_mutant src/net/sniff.wj "if (bytes.len() as int) >= RESOURCE_HEADER_LEN { break }" "if (bytes.len() as int) > RESOURCE_HEADER_LEN { break }" sniff-resource-header-off-by-one tests/net/sniff_test.wj
run_mutant src/net/mime.wj "if ok && !seen.contains(name) {" "if ok && !mime.has_param(name) {" mime-parameter-scan-is-quadratic tests/net/mime_test.wj
# Review fixes, round 2: symbolic links, file URL hosts, whole-disk grants, the project read root.
run_mutant src/shell/file_fetcher.wj 'Ok(r) => plain_path(r),' 'Ok(_) => path,' file-adapter-reads-lexical-path tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'if self.has_grants && !self.resolved(self.granted, true).covers(real_url) {' 'if false {' file-adapter-skips-resolved-session-grants tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'if !self.resolved(self.readable, false).covers(real_url) {' 'if false {' file-adapter-skips-resolved-read-capability tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj '|| g == "file:///" || !safe { return Some(g) }' '|| g == "file:///" { return Some(g) }' file-adapter-resolves-grants-outside-the-capability tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'if real.starts_with("\\\\?\\") { return real[4..real.len()].to_string() }' 'if real.starts_with("\\\\?\\") { return real[3..real.len()].to_string() }' file-adapter-verbatim-prefix tests/shell/file_boundary_test.wj
run_mutant src/ports/fetcher.wj 'wrapped.inner.attach_grants(grants)' '' guard-does-not-attach-grants tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'if foreign_host_message(url) != "" { return None }' '' file-url-host-dropped tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'if host_message != "" { return Err(FetchError::Unavailable(host_message)) }' 'if false { return Err(FetchError::Unavailable(host_message)) }' file-adapter-host-check-skipped tests/shell/file_boundary_test.wj
run_mutant src/shell/file_fetcher.wj 'starts_with("file://localhost/") {' 'starts_with("file://localhostx/") {' file-url-localhost-refused tests/shell/file_boundary_test.wj
run_mutant src/shell/extract_cmd.wj 'if host_message != "" { return Err(failure("ambergate: ${host_message}", 1)) }' 'if false { return Err(failure("ambergate: ${host_message}", 1)) }' extract-host-check-skipped tests/shell/file_boundary_test.wj
run_mutant src/shell/extract_cmd.wj 'if grant == "file:///" { return true }' 'if false { return true }' allow-whole-disk-root-accepted tests/shell/file_boundary_test.wj
run_mutant src/shell/extract_cmd.wj 'cps.len() == 3 && is_drive_letter' 'cps.len() == 4 && is_drive_letter' allow-drive-root-accepted tests/shell/file_boundary_test.wj
run_mutant src/shell/cli.wj 'let root = if is_file_target(args) { project_dir(cwd) } else { cwd }' 'let root = cwd' cli-read-root-is-the-working-directory tests/shell/file_boundary_test.wj
run_mutant src/shell/cli.wj 'if fs.is_file(fs.join(dir, "wj.toml")) { return dir }' 'if false { return dir }' cli-project-dir-ignores-the-manifest tests/shell/file_boundary_test.wj
# Text encodings: each mutant must turn its focused test target red.
run_mutant src/encoding/decoder.wj "if !self.ignore_bom && out[0] == 65279 {" "if false && out[0] == 65279 {" encoding-bom-ignored tests/encoding
run_mutant src/encoding/dec_single.wj "                out.push(65533)
            } else {" "            } else {" encoding-single-byte-replacement-skipped tests/encoding
run_mutant src/encoding/dec_utf8.wj "            out.push(65533)
        }
    }
    if !stream" "        }
    }
    if !stream" encoding-utf8-replacement-skipped tests/encoding
run_mutant src/encoding/prescan.wj "pub const PRESCAN_LIMIT: int = 1024" "pub const PRESCAN_LIMIT: int = 512" encoding-prescan-stops-early tests/encoding
run_mutant src/encoding/labels_table.wj "latin1=windows-1252" "latin1=windows-1251" encoding-wrong-label tests/encoding
run_mutant src/encoding/sniff.wj "    let b = bom_sniff(bytes)
    if b.encoding != \"\" { return b }
    let t = get_encoding(transport)" "    let b = bom_sniff([])
    if b.encoding != \"\" { return b }
    let t = get_encoding(transport)" encoding-sniff-skips-bom tests/encoding
run_mutant src/encoding/sniff.wj "if target == current { return Change { encoding: current, reparse: false, certain: true } }" "" encoding-change-same-reparses tests/encoding
run_mutant src/encoding/encoder.wj 'push_text(out, "&#${cp};")' 'push_text(out, "?")' encoding-unmappable-not-escaped tests/encoding
run_mutant src/html/parse_bytes.wj "if !s.is_certain() {" "if false {" encoding-html-never-reparses tests/html/parse_bytes_test.wj
run_mutant src/encoding/prescan.wj "if a.ran_out { return get_xml_encoding(bytes) }
                if a.next < 0 {" "if a.next < 0 {" encoding-prescan-accepts-cut-off-attribute tests/encoding
run_mutant src/encoding/prescan.wj "if charset_state == 0 {" "if charset_state != 2 {" encoding-prescan-content-after-failed-charset tests/encoding
run_mutant src/url/encode.wj 'out += "%26%23${cps[i]}%3B"' 'out += "&%23${cps[i]};"' url-numeric-reference-shape tests/url/encoding_test.wj
run_mutant src/url/parser.wj 'if !self.url.is_special() || self.url.scheme == "ws" || self.url.scheme == "wss" { enc = "UTF-8" }' '' url-query-encoding-always-document tests/url/encoding_test.wj
run_mutant src/url/parser.wj 'if !self.url.is_special() || self.url.scheme == "ws" || self.url.scheme == "wss" { enc = "UTF-8" }' 'if !self.url.is_special() { enc = "UTF-8" }' url-query-ws-uses-document-encoding tests/url/encoding_test.wj
run_mutant src/encoding/prescan.wj "    get_xml_encoding(bytes)
}" '    ""
}' encoding-prescan-no-xml-fallback tests/encoding
run_mutant src/encoding/decoder.wj "self.bom_seen = seen" "" encoding-bom-seen-lost-after-fatal tests/encoding
run_mutant src/encoding/prescan.wj '    let end = find_byte(bytes, 0, 62)
    if end < 0 { return "" }' '    let end = bytes.len() as int' encoding-xml-search-ignores-first-gt tests/encoding
run_mutant src/encoding/prescan.wj "        if bytes[j] <= 32 { return \"\" }
" "" encoding-xml-label-with-space tests/encoding
# Private-names gate: with the tracker-id check disabled, its self-test must go red.
run_mutant tools/private_names_gate.wj "if tracker_at(c, i) {
                return line_no" "if false && tracker_at(c, i) {
                return line_no" tracker-id-check-disabled tools/private_names_gate.wj
# README examples: matching only a marker at column 0 lets an indented or prose example go unchecked.
run_mutant tests/shell/readme_test.wj 'if !line.contains(marker) { continue }' 'if !line.starts_with(marker) { continue }' readme-indented-example-not-checked tests/shell/readme_test.wj
# README examples: a prose example must end at its closing backtick, or the words after it become arguments.
run_mutant tests/shell/readme_test.wj 'tail.split("`").collect::<Vec<string>>()[0]' 'tail' readme-prose-example-runs-past-backtick tests/shell/readme_test.wj
# Outside-the-project refusal: the message must name the project directory, so an alias spelling can be told apart.
run_mutant src/shell/extract_cmd.wj 'the project directory ${root})' 'the project directory)' outside-message-omits-project-directory tests/shell/file_boundary_test.wj
# Selector query memo: not recording the answers makes `html div` over a deep chain quadratic again.
run_mutant src/style/matcher.wj "    for idx in path { memo.known[j][idx] = mark }" "" query-memo-answers-not-recorded tests/style/query_perf_test.wj timeout
# Selector query memo: a memo that is never pure sends every query down the quadratic chain walk; the step counts (not the timer) must see it.
run_mutant src/style/matcher.wj "    let mut pure = cx.rel == COMB_NONE && n >= 2" "    let mut pure = false" query-memo-never-pure tests/style/query_perf_test.wj timeout
# Markdown: adjacent struck runs must merge, or the output carries a four-tilde run that GFM pairs wrongly.
run_mutant src/extract/md_writer.wj 'self.strike_end == self.cur.len() as int && self.cur.ends_with("~~")' 'false' markdown-adjacent-strikes-not-merged tests/extract/markdown_test.wj
# Tilde oracle: skipping `<...>` link destinations only to the first `)` flags a tilde run inside a correct destination.
run_mutant src/fuzz/oracle_text.wj "if j < n && cs[j] == '<' {" "if false && j < n && cs[j] == '<' {" tilde-oracle-angle-destination-not-skipped tests/fuzz/oracle_test.wj
run_mutant src/fuzz/oracle_text.wj "if j < n && cs[j] == '<' {" "if false && j < n && cs[j] == '<' {" tilde-oracle-angle-destination-not-skipped-roundtrip tests/extract/markdown_test.wj
# Fuzz known list: a line for an unmeasured kind must be refused, or it exempts the whole oracle.
run_mutant src/fuzz/known.wj '    if !is_measured_kind(head[1]) { return None }
' '' known-line-for-unmeasured-kind-accepted tests/fuzz/budget_test.wj
# Paint: checksums, the border diagonal and the encoder must each turn their suite red.
run_mutant src/paint/checksum.wj "c = 0xEDB88320 ^ (c >> 1)" "c = 0xEDB88321 ^ (c >> 1)" paint-crc32-polynomial tests/paint/codec_test.wj
run_mutant src/paint/raster.wj "let horizontal = (2 * ay + 1) * vw < (2 * ax + 1) * hw" "let horizontal = (2 * ay + 1) * vw <= (2 * ax + 1) * hw" paint-border-diagonal-tie tests/paint/raster_test.wj
# Fonts: the coverage accumulator and the cmap segment search must each turn their suite red.
run_mutant src/font/scan.wj "acc_add(acc, base, stride, c, dyv * (SUB - xm))" "acc_add(acc, base, stride, c, dyv * xm)" font-coverage-edge-weight tests/font/scan_test.wj
run_mutant src/font/ttf.wj "if u16_at(d, end_codes + mid * 2) < cp { lo = mid + 1 } else { hi = mid }" "if u16_at(d, end_codes + mid * 2) <= cp { lo = mid + 1 } else { hi = mid }" font-cmap-segment-search-skips-end-code tests/font/font_test.wj
# Fonts: contour ends must strictly increase and the shared component budget must hold.
run_mutant src/font/outline.wj "if ends[c2] <= ends[c2 - 1] { return }" "if ends[c2] < ends[c2 - 1] { return }" font-contour-ends-not-strict tests/font/hostile_test.wj
run_mutant src/font/outline.wj "if budget[0] > MAX_COMPONENTS {" "if budget[0] > 100000000 {" font-component-budget-unbounded tests/font/hostile_test.wj timeout
# Fonts: the total point count across components is capped, not only each glyph.
run_mutant src/font/outline.wj "    if budget[1] > MAX_POINTS {" "    if false {" font-total-points-uncapped tests/font/hostile_test.wj
# Image decoding: the Paeth tie-break, the Adam7 pass origins and the sample scaling must each turn the independent PNG fixtures red.
run_mutant src/paint/png.wj "if pa <= pb && pa <= pc { a } else if pb <= pc { b } else { c }" "if pa <= pb && pa < pc { a } else if pb <= pc { b } else { c }" png-paeth-left-corner-tie tests/paint/png_decode_test.wj
run_mutant src/paint/png.wj "fn adam7_x0() -> Vec<int> { [0, 4, 0, 2, 0, 1, 0] }" "fn adam7_x0() -> Vec<int> { [0, 4, 0, 2, 0, 0, 0] }" png-adam7-pass-origin tests/paint/png_decode_test.wj
run_mutant src/paint/png.wj "(v * 255 + top / 2) / top" "v * 255 / top" png-sample-scaling-truncates tests/paint/png_decode_test.wj
# Image decoding limits: the per-side size bound and the header-derived inflate cap must each turn the hostile-PNG suite red.
run_mutant src/paint/png.wj "width > 2147483647 || height > 2147483647 || " "" png-dimension-bound-removed tests/paint/png_hostile_test.wj
run_mutant src/paint/png.wj "zlib_decompress(idat, expected_inflated_size(width, height, channels_for(color_type) * depth, interlace))" "zlib_decompress(idat, 16777216)" png-inflate-cap-is-fixed tests/paint/png_hostile_test.wj
if [ "$FAIL" -ne 0 ]; then echo "must-fail gate: FAILED"; exit 1; fi
echo "must-fail gate: ok"
