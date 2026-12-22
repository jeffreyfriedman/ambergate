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
run_mutant src/style/matcher.wj "if comb == COMB_DESCENDANT { return (false, steps) }" "" selector-descendant-exhaustion-not-global tests/style/steps_test.wj
run_mutant src/style/matcher.wj "                    if comb == COMB_DESCENDANT { return (false, steps) }
" "" selector-descendant-retry-exhaustion-not-global tests/style/steps_test.wj
run_mutant src/style/matcher.wj "have == ascii_lower(want)" "ascii_lower(have) == ascii_lower(want)" selector-element-name-lowercases-both-sides tests/style/review_test.wj
run_mutant src/style/sel_conformance.wj 'else if key == "unexpected" {' 'else if key == "unexpected-x" {' selector-table-reader-stops-at-unexpected-key tests/style/sel_conformance_test.wj
run_mutant src/style/matcher.wj "let mut skip_siblings = false" "let mut skip_siblings = true" selector-failed-step-keeps-sibling-choice-points tests/style/review_test.wj
run_mutant src/style/matcher.wj "                    if comb == COMB_DESCENDANT { return (false, steps) }
                    skip_siblings = true" "                    return (false, steps)
                    skip_siblings = true" selector-resumed-exhaustion-fails-globally tests/style/review_test.wj
run_mutant src/style/matcher.wj "            if !advanced && (comb == COMB_DESCENDANT || comb == COMB_SUBSEQUENT) {" "            if !advanced && (comb == COMB_DESCENDANT || comb == COMB_SUBSEQUENT || comb == COMB_NEXT) {" selector-failed-next-step-treated-as-exhausted tests/style/review_test.wj
# Private-names gate: with the tracker-id check disabled, its self-test must go red.
run_mutant tools/private_names_gate.wj "if tracker_at(c, i) {
                return line_no" "if false && tracker_at(c, i) {
                return line_no" tracker-id-check-disabled tools/private_names_gate.wj
if [ "$FAIL" -ne 0 ]; then echo "must-fail gate: FAILED"; exit 1; fi
echo "must-fail gate: ok"
