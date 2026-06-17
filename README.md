# ctx — Project Chronicles

> **Track *why* code exists, not just *what* it does.**

```
ctx init                  →  .ctx/LAYOUT.md (architecture)
                             .ctx/CHRONICLES.md (scars + constraints)
ctx setup opencode        →  adds rules to AGENTS.md — AI knows about ctx
ctx check src/foo.ts      →  "This file has a chunked upload because of 10MB limit"
ctx add src/foo.ts "...   →  records the why for next time
```

## Why

AI assistants are great at reading code. They're terrible at reading **intent**.

- **Without ctx:** An AI sees a while-loop and "fixes" it to `.map()`, breaking the early-exit logic.
- **With ctx:** The AI reads "while loop intentional — early exit on first match" and leaves it alone.

**ctx** is a lightweight ritual: before editing a file, check its chronicles. After fixing something painful, write one.

## Design

- **Silent success = no entry.** If it worked the first time, nothing gets recorded. Only scars.
- **Entries are tagged by file path.** `ctx check` finds them in O(1) grep. No token burn.
- **One `.ctx/` per project.** Committed to the repo. Shared with the team and the AI.
- **Bash + awk. Zero dependencies.** Works everywhere.
- **`ctx setup` wires your AI tool.** One command tells opencode, Cursor, or Claude about ctx.

## Install

```bash
npm install -g ctx-sh
```

Or manually:

```bash
curl -fsSL https://raw.githubusercontent.com/pantorn/ctx/main/ctx.sh -o /usr/local/bin/ctx
chmod +x /usr/local/bin/ctx
```

## Quick start — 3 commands

```bash
cd my-project

# 1. Create the chronicles
ctx init

# 2. Tell your AI assistant about them
ctx setup opencode     # if you use opencode
ctx setup cursor       # if you use Cursor
ctx setup claude       # if you use Claude Code

# 3. Use it
ctx check src/lib/upload.ts
# → "No chronicles for src/lib/upload.ts"
# → AI moves fast, nothing to worry about

# After fixing something painful:
ctx add src/lib/upload.ts "Cloudflare Workers 10MB limit forced chunked upload"

# Next time:
ctx check src/lib/upload.ts
# → ## 2026-06-17: Cloudflare Workers 10MB limit forced chunked upload
# → Files: src/lib/upload.ts
```

## Commands

| Command | Description |
|---|---|
| `ctx init` | Create `.ctx/` with templates |
| `ctx check <file>` | Show chronicles for a file |
| `ctx add <file> <msg>` | Append a chronicle entry |
| `ctx add <file>` | Read entry from stdin (Ctrl+D when done) |
| `ctx setup opencode` | Add ctx rules to `AGENTS.md` |
| `ctx setup cursor` | Create `.cursor/rules/ctx.mdc` |
| `ctx setup claude` | Add ctx rules to `CLAUDE.md` |
| `ctx setup aider` | Add ctx rules to `.aider.custom-rules.md` |
| `ctx tree` | Show project tree (excludes `.ctx/`) |
| `ctx layout` | Show architecture overview |
| `ctx help` | Full help text |

## Multi-line entries

```bash
ctx add src/lib/upload.ts <<'EOF'
Workers payload limit is 10MB. Nginx returns 413 before Worker logs fire,
masking the real error. ChunkedUploadService handles this transparently.

If you refactor: must preserve silent-fail handling.
EOF
```

## What `ctx setup` does

Each setup command creates or appends to the relevant config file so your
AI assistant automatically knows to use ctx.

### opencode → `AGENTS.md`

Adds a "ctx — Project Chronicles" section. The AI reads this at session start.

### Cursor → `.cursor/rules/ctx.mdc`

Creates a Cursor rule file with `{{filepath}}` auto-fill. The AI checks
chronicles before every edit.

### Claude Code → `CLAUDE.md`

Adds a "ctx — Project Chronicles" section to your Claude instructions.

### Aider → `.aider.custom-rules.md`

Same pattern, for aider users.

All setup commands are idempotent — running them twice won't duplicate entries.

## The `.ctx/` format

```
my-project/
  .ctx/
    LAYOUT.md        ← Architecture overview. ~200 tokens. Read once.
    CHRONICLES.md    ← Scars + constraints. Lazy-loaded by file path.
```

### CHRONICLES.md

```markdown
# Chronicles

## 2026-06-17: Image upload fails (src/lib/upload.ts)
Files: src/lib/upload.ts src/api/upload.ts

Workers payload limit is 10MB. Nginx returns 413 before Worker logs fire.
**Fix:** ChunkedUploadService splits into 5MB slices.
```

## Publishing (maintainer)

```bash
npm version patch
npm publish
```

## License

MIT
