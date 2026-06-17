# ctx — Project Chronicles

> **Track *why* code exists, not just *what* it does.**

```
ctx init       →  .ctx/LAYOUT.md (architecture)
                   .ctx/CHRONICLES.md (scars + constraints)

ctx check src/foo.ts  →  "This file has a chunked upload because of 10MB limit"
ctx add src/foo.ts "10MB limit forced chunked upload"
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

## Install

### npm (recommended)

```bash
npm install -g ctx-sh
```

### Manual

```bash
curl -fsSL https://raw.githubusercontent.com/pantorn/ctx/main/ctx.sh -o /usr/local/bin/ctx
chmod +x /usr/local/bin/ctx
```

## Usage

```bash
# Start a new chronicle for your project
cd my-project
ctx init

# Before editing a file, check for constraints
ctx check src/lib/upload.ts
# → "No chronicles for src/lib/upload.ts"
# → AI moves fast, nothing to worry about

# After fixing something painful, record it
ctx add src/lib/upload.ts "Cloudflare Workers 10MB limit forced chunked upload"

# Now the next AI session knows
ctx check src/lib/upload.ts
# → ## 2026-06-17: Cloudflare Workers 10MB limit forced chunked upload
# → Files: src/lib/upload.ts
```

### Multi-line entries

```bash
ctx add src/lib/upload.ts <<'EOF'
Workers payload limit is 10MB. Nginx returns 413 before Worker logs fire,
masking the real error. ChunkedUploadService handles this transparently.

If you refactor: must preserve silent-fail handling.
EOF
```

### Additional commands

| Command | Description |
|---|---|
| `ctx init` | Create `.ctx/` with templates |
| `ctx check <file>` | Show chronicles for a file |
| `ctx add <file> <msg>` | Append a chronicle entry |
| `ctx add <file>` | Read entry from stdin |
| `ctx tree` | Show project tree (excludes `.ctx/`) |
| `ctx layout` | Show architecture overview |
| `ctx help` | Full help text |

## AI Integration

### opencode / Cursor / Claude Code

Add this to your AI session rules (e.g. `AGENTS.md` or `.cursorrules`):

```markdown
## .ctx/ chronicles

When editing code:
1. Read `.ctx/LAYOUT.md` once per session for architecture context.
2. Before significant edits, run `ctx check <filepath>` to find constraints.
3. After resolving something that took >2 attempts, run `ctx add <filepath>`
   to record why.

`ctx` is installed globally. Files live in `.ctx/CHRONICLES.md`.
```

### VS Code / Cursor (AI rules)

Create `.cursor/rules/ctx.mdc`:

```markdown
---
description: ctx chronicles — constraints and past fixes
---

Before editing a file, run \`ctx check {{filepath}}\` to check for past
fixes and constraints. After fixing something painful, run
\`ctx add {{filepath}} <reason>\`.
```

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
