# src/dom module map

WHATWG DOM Standard core, written from the spec. The DOM is an arena: one `Document` value owns
every node in parallel vectors; nodes are addressed by `NodeId` (slot index + generation, so a
stale id is detected); tree links are slot indexes. There is no pointer graph and no reference
counting. Every structural mutation goes through `tree::link_before`/`tree::unlink` and emits
mutation records into `Document.records` (feed for MutationObserver and the record/replay log).

| Module | Role |
|---|---|
| `node.wj` | Plain types: `NodeId`, `Attr`, `DomError`, `MutationRecord`, `IterState`, node-type and namespace constants |
| `names.wj` | valid element/attribute local name, prefix and doctype name rules (current DOM Standard), XML Name, validate-and-extract, ASCII lowercase |
| `utf16.wj` | UTF-16 offset helpers for CharacterData |
| `document.wj` | The arena: slot storage, arena numbering, generation-checked ids and owners, template host slots, factories (unchecked), read accessors |
| `tree.wj` | Link primitives, subtree walks on indexes, mutation log, `take_records` |
| `traverse.wj` | Tree order, ancestors, comparison, textContent getter, element queries |
| `iter_steps.wj` | NodeIterator pre-removing steps |
| `insert.wj` | Pre-insert validity, insert, replace, remove, adopt, replace-all, before/after/replaceWith |
| `create.wj` | Name-validating node factories |
| `attrs.wj` | Attribute get/set/remove/toggle, namespaced variants |
| `tokens.wj` | DOMTokenList semantics over an attribute |
| `chardata.wj` | CharacterData ops, splitText, textContent setter, normalize |
| `clone.wj` | cloneNode, isEqualNode, release (free a subtree) |
| `iter.wj` | NodeIterator, TreeWalker |
| `serialize.wj` | html5lib tree-construction test format serializer |
| `html_ops.wj` | Tree-builder operations: appropriate place, foster parenting, insert character, insert processing instruction, move children |
| `testkit.wj` | fixture builders, deep-chain builders and the link-invariant checker used by `tests/dom/` and `tests/slow/` |
