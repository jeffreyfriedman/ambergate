#!/bin/sh
# Mutation gate: each mutant plants a bug in the DOM core, the HTML tree builder or the extraction stage and its
# suite must turn red. The file is restored after every mutant.
# Usage: [MUST_FAIL_ONLY=tests/html] scripts/must-fail.sh [wj-binary]
set -u
WJ="${1:-wj}"
cd "$(dirname "$0")/.." || exit 2
FAIL=0
run_mutant() {
    file="$1"; from="$2"; to="$3"; name="$4"; target="${5:-tests/dom}"
    # MUST_FAIL_ONLY=tests/html runs just the mutants whose test target starts with that prefix.
    case "$target" in "${MUST_FAIL_ONLY:-}"*) ;; *) return ;; esac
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
    elif "$WJ" test --interpret -j 2 --timeout 20 "$target" >/dev/null 2>&1; then
        echo "MUTANT $name: SURVIVED (suite stayed green)"; FAIL=1
    else
        echo "MUTANT $name: killed"
    fi
    mv "$file.orig" "$file"
}
run_mutant src/dom/tree.wj "doc.prevs[node] = last" "doc.prevs[node] = -1" append-prev-link
run_mutant src/dom/tree.wj "doc.prevs[before] = node" "doc.prevs[before] = before" insert-before-prev-link
run_mutant src/dom/tree.wj "if last >= 0 { doc.nexts[last] = node }" "if last >= 0 { doc.nexts[last] = -1 }" append-next-link
run_mutant src/dom/insert.wj "remove_node(doc, n, false)
        if !node_document" "if !node_document" insert-skips-detach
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
run_mutant src/html/tree_insert.wj "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: tb.open[table] }" "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: NodeId::none() }" foster-parent-placement tests/html/tree_foster_test.wj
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
run_mutant src/css/serialize.wj '"#${serialize_name(value, is_id)}"' '"#${serialize_name(value, false)}"' css-id-hash-start-escape tests/css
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
# Private-names gate: with the tracker-id check disabled, its self-test must go red.
run_mutant tools/private_names_gate.wj "if tracker_at(c, i) {
                return line_no" "if false && tracker_at(c, i) {
                return line_no" tracker-id-check-disabled tools/private_names_gate.wj
if [ "$FAIL" -ne 0 ]; then echo "must-fail gate: FAILED"; exit 1; fi
echo "must-fail gate: ok"
