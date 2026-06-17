---
description: AI integration rules for ctx — project mistakes
---

## ctx — Project Mistakes

- Before editing a file, run `ctx check <filepath>` for past mistakes.
- After fixing something painful, run `ctx add <filepath> <reason>`.
- For full post-mortems, run `ctx story <filepath> "Title"` (reads stdin).
- `ctx check` greps `.ctx/WHY.md` — only matching entries returned. Zero token burn.
- Full stories in `.ctx/mistakes/` are never read unless you explicitly open one.

**Lazy-load principle:** You pay nothing unless you ask. `ctx check` is a single grep.
