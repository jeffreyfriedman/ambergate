#!/bin/sh
# Mutation gate: each mutant plants a bug in the DOM core and the suite must turn red.
# The file is restored after every mutant. Usage: scripts/must-fail.sh [wj-binary]
set -u
WJ="${1:-wj}"
cd "$(dirname "$0")/.." || exit 2
FAIL=0
run_mutant() {
    file="$1"; from="$2"; to="$3"; name="$4"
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
    if "$WJ" test --interpret -j 2 --timeout 20 tests/dom >/dev/null 2>&1; then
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
if [ "$FAIL" -ne 0 ]; then echo "must-fail gate: FAILED"; exit 1; fi
echo "must-fail gate: ok"
