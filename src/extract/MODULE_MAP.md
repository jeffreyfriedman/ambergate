# src/extract module map

The extraction stage over the DOM arena. It reads the DOM only through its public API, walks it iteratively, and is
a pure function of the DOM (plus a base URL for Markdown). Rules that need computed style are approximated by tag
name until src/style exists; the header of each file says which.

| Module | Role |
|---|---|
| `strings.wj` | Code point classes, white space collapsing, padding and run helpers |
| `html.wj` | Tag-name facts: hidden, block, preformatted, heading level, attribute access |
| `walk.wj` | Iterative enter/exit tree walk with subtree skipping |
| `text.wj` | `innerText`-style rendering (rendered text collection steps without CSS) |
| `collect.wj` | Raw descendant text with hidden subtrees skipped |
| `resolve.wj` | Relative URL resolution through src/url |
| `md_escape.wj` | Markdown escaping, link destinations, code spans |
| `md_writer.wj` | Block, container, span and table state of the Markdown output |
| `markdown.wj` | DOM to Markdown driver |
| `accname.wj` | Accessible names from aria-labelledby, aria-label, native sources, content and title |
| `outline.wj` | Roles, the flat outline tree with stable ids, text and JSON renderings |
| `testkit.wj` | Fixture builders for tests |
