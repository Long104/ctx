---
description: AI integration rules for ctx — project chronicles
---

## ctx — Project Chronicles

ctx tracks **why code exists**, not just what it does. It's a lightweight
check/add ritual for AI-assisted development.

### Rules

1. **Read `.ctx/LAYOUT.md` once per session** — gives you the architecture
   map before you start working.
2. **Before editing a file, run `ctx check <filepath>`** — returns any past
   constraints, gotchas, or fixes for that file. If it returns "No chronicles
   found", you have a clean slate — move fast.
3. **After fixing something that took >2 attempts**, run
   `ctx add <filepath> "why this exists"` — records the constraint so neither
   you nor another AI hits the same wall twice.
4. **Use multi-line `ctx add` via heredoc** for detailed entries:

   ```bash
   ctx add src/lib/upload.ts <<'EOF'
   Constraint: Workers 10MB limit. Nginx masks 413 errors.
   Fix: ChunkedUploadService with 5MB slices.
   EOF
   ```

### Setup

If this project has a `.ctx/` directory but no ctx rules in the AI config,
run one of these to enable automatic ctx usage:

- `ctx setup opencode` — adds rules to `AGENTS.md`
- `ctx setup cursor` — creates `.cursor/rules/ctx.mdc`
- `ctx setup claude` — adds rules to `CLAUDE.md`

### What entries look like

```markdown
## 2026-06-17: Workers 10MB limit (src/lib/upload.ts)
Files: src/lib/upload.ts src/api/upload.ts

Workers payload limit is 10MB. Nginx returns 413 before Worker logs
fire, masking the real error. ChunkedUploadService handles this.

**If you refactor:** Must preserve silent-fail handling.
```

### Lazy-load principle

**Zero token burn.** `ctx check` is a single grep call. You only pay
when you ask. The `.ctx/` files are never auto-injected into context.

### What NOT to do

- Don't write entries for things that worked the first time.
- Don't delete old entries when a constraint changes — add a new one.
  History shows when and why the decision shifted.
- Don't treat entries as prohibitions. They're constraints, not walls.
  A better solution can replace an old approach — just add an entry about it.

### Commands reference

| Command | Purpose |
|---|---|
| `ctx check <file>` | Show chronicles for a file |
| `ctx add <file> <msg>` | Record a constraint/fix |
| `ctx setup <tool>` | Integrate with AI tool (opencode/cursor/claude) |
| `ctx layout` | Show architecture overview |
| `ctx tree` | Show project tree |
