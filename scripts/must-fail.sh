#!/bin/sh
# Mutation gate: each mutant plants a bug in the DOM core or the HTML tree builder and its suite must turn red.
# The file is restored after every mutant. Usage: [MUST_FAIL_ONLY=tests/html] scripts/must-fail.sh [wj-binary]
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
    if "$WJ" test --interpret -j 2 --timeout 20 "$target" >/dev/null 2>&1; then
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
# HTML tree builder: each mutant must turn its focused test file red.
run_mutant src/html/tree_adoption.wj "pub const OUTER_LOOP_LIMIT: int = 8" "pub const OUTER_LOOP_LIMIT: int = 9" adoption-outer-loop-limit tests/html/tree_adoption_test.wj
run_mutant src/html/tree_adoption.wj "pub const OUTER_LOOP_LIMIT: int = 8" "pub const OUTER_LOOP_LIMIT: int = 7" adoption-outer-loop-limit-low tests/html/tree_adoption_test.wj
run_mutant src/html/tree_insert.wj "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: tb.open[table] }" "loc = InsertLocation { parent: tb.dom.parent(tb.open[table]), before: NodeId::none() }" foster-parent-placement tests/html/tree_foster_test.wj
run_mutant src/html/tree_insert.wj "if tb.foster && is_table_part_key(tb.key_of(target)) {" "if false && is_table_part_key(tb.key_of(target)) {" foster-parenting-disabled tests/html/tree_foster_test.wj
run_mutant src/html/tree_quirks.wj 'p.starts_with("-//w3c//dtd xhtml 1.0 frameset//") || p.starts_with("-//w3c//dtd xhtml 1.0 transitional//")' 'p.starts_with("-//w3c//dtd xhtml 1.0 frameset//")' quirks-xhtml-transitional tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj 'p == "-//w3o//dtd w3 html strict 3.0//en//" || ' '' quirks-exact-public-id tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj 'if !has_system && (p.starts_with("-//w3c//dtd html 4.01 frameset//")' 'if has_system && (p.starts_with("-//w3c//dtd html 4.01 frameset//")' quirks-401-system-id-polarity tests/html/tree_quirks_test.wj
run_mutant src/html/tree_quirks.wj '"-//ietf//dtd html//",' '"-//zzz//",' quirks-prefix-table-entry tests/html/tree_quirks_test.wj
if [ "$FAIL" -ne 0 ]; then echo "must-fail gate: FAILED"; exit 1; fi
echo "must-fail gate: ok"
