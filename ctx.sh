#!/usr/bin/env bash
set -euo pipefail

VERSION="0.5.0"
CTX_DIR=".ctx"
WHY="$CTX_DIR/WHY.md"
MISTAKES="$CTX_DIR/mistakes"

# ── Colors ──────────────────────────────────────────────
GREEN='\033[0;32m';  BLUE='\033[0;34m';  YELLOW='\033[1;33m'
CYAN='\033[0;36m';   RED='\033[0;31m';   NC='\033[0m'

info()  { echo -e "${BLUE}ℹ${NC} $1"; }
ok()    { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }
fail()  { echo -e "${RED}✗${NC} $1"; exit 1; }

# ── Helpers ─────────────────────────────────────────────

ensure_why() {
  if [ ! -f "$WHY" ]; then
    fail "No .ctx/ found in this project. Run 'ctx init' first."
  fi
}

slugify() {
  echo "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | tr -cs 'a-z0-9' '-' \
    | sed 's/^-//;s/-$//' \
    | cut -c1-60
}

is_setup() {
  local file="$1"
  local marker="${2:-ctx.*Project Mistakes}"
  [ -f "$file" ] && grep -q "$marker" "$file" 2>/dev/null
}

# ── Init ────────────────────────────────────────────────

cmd_init() {
  if [ -d "$CTX_DIR" ]; then
    warn ".ctx/ already exists. Skipping creation."
    exit 0
  fi

  mkdir -p "$MISTAKES"
  mkdir -p "$CTX_DIR/rules"
  mkdir -p "docs/adr"

  # Create template WHY.md
  cat > "$WHY" << 'WHY_EOF'
# Why

> Past mistakes and constraints. Why code is the way it is.
> Silent success = no entry. Only write when something hurt.
> Each entry lists affected files so `ctx check <filepath>` can find them.

WHY_EOF

  # Create default tech-stack.md
  cat > "$CTX_DIR/tech-stack.md" << 'STACK_EOF'
# Tech Stack

> Opinionated defaults. Edit per project. Deviations require an ADR.
> The PM reads this during grill-with-docs. The Engineer follows it.
> The Reviewer enforces it.

## Framework
- **Next.js 15** (App Router, RSC)

## Styling
- **Tailwind CSS v4** (`@import "tailwindcss"`)

## Components
- **shadcn/ui** — base primitives (buttons, dialogs, forms)
- **21st.dev** — website components (heroes, navbars, landing sections)
  - Install: `npx shadcn@latest add "https://21st.dev/r/{author}/{name}"`
- **Agent Elements** — chat/agent UI (AgentChat, tool cards, streaming)
  - Install: `npx shadcn@latest add https://agent-elements.21st.dev/r/{name}.json`

## State & Data
- **Server state:** RSC + Server Actions (default)
- **Client state:** Zustand (when needed)
- **Async data:** TanStack Query (client-side fetching)

## Forms & Validation
- **React Hook Form** + **Zod**

## Auth
- **Better Auth**

## Database
- **Postgres** + **Drizzle ORM**

## Testing
- **Vitest** (unit/integration)
- **Playwright** (e2e)

## Animation
- **GSAP** (scroll-triggered, complex sequences)
- **Framer Motion** (component-level, simple transitions)

## Deployment
- **Vercel**

## Deviations
If a project needs something NOT on this list (maps, charts, video, etc.),
document it as an ADR in `docs/adr/` with justification.
STACK_EOF

  # Create .gitkeep for adr directory
  touch "docs/adr/.gitkeep"

  # Create default ctx.config.json
  cat > "ctx.config.json" << 'CONFIG_EOF'
{
  "legacyCode": false,
  "database": "greenfield",
  "tdd": true,
  "typescript": true
}
CONFIG_EOF

  # Create rule templates
  cat > "$CTX_DIR/rules/legacy-true.md" << 'RULE_EOF'
## Legacy Code Mandate
Respect existing patterns, preserve API compatibility, and avoid breaking change overrides.
RULE_EOF

  cat > "$CTX_DIR/rules/legacy-false.md" << 'RULE_EOF'
## Zero Legacy Mandate
You have absolute authority to delete code, refactor v1/v2 routes, and rewrite modules for performance. There are no users yet.
RULE_EOF

  cat > "$CTX_DIR/rules/database-production.md" << 'RULE_EOF'
## Database Schema Mandate
Only use safe, backward-compatible migrations. Never run raw drop table queries on active databases.
RULE_EOF

  cat > "$CTX_DIR/rules/database-greenfield.md" << 'RULE_EOF'
## Greenfield Database Mandate
Feel free to rewrite columns, drop tables, change schemas, and execute clean db seed scripts to optimize structures.
RULE_EOF

  cat > "$CTX_DIR/rules/tdd.md" << 'RULE_EOF'
## Test-Driven Development (TDD)
Follow the Red-Green-Refactor loop. Write a failing test first, then implement only the minimum lines of code required to pass the test.
RULE_EOF

  cat > "$CTX_DIR/rules/typescript.md" << 'RULE_EOF'
## TypeScript Guidelines
- Strict typing is mandatory. Never use `any`.
- Prefer absolute path imports using `@/` or configured tsconfig aliases.
RULE_EOF

  ok ".ctx/ initialized with tech-stack, config, rules, and docs/adr/"
  
  # Automatically compile the AGENTS.md
  cmd_compile
}

# ── Compile ─────────────────────────────────────────────

cmd_compile() {
  local config_file="ctx.config.json"
  if [ ! -f "$config_file" ]; then
    fail "No $config_file found. Run 'ctx init' first."
  fi

  local agents_file="AGENTS.md"
  
  # Start fresh AGENTS.md with base rules
  cat > "$agents_file" << 'AGENTS_EOF'
## ctx — Project Mistakes

- Before editing a file, run `ctx check <filepath>` for past mistakes.
- After fixing something painful, run `ctx add <filepath> <reason>`.
- For full post-mortems, run `ctx story <filepath> "Title"`.

> Install: `npm install -g ctx-sh`. Files: `.ctx/WHY.md`, `.ctx/mistakes/`
AGENTS_EOF

  # Parse function to read JSON keys (zero dependencies)
  parse_json_val() {
    local key="$1"
    local file="$2"
    grep -i "\"$key\"" "$file" | head -n1 | sed -E 's/.*:[[:space:]]*([^,[:space:]]+).*/\1/' | tr -d '"' | tr -d "'" | tr -d ',' | tr '[:upper:]' '[:lower:]'
  }

  local legacy_val
  legacy_val=$(parse_json_val "legacyCode" "$config_file")
  local db_val
  db_val=$(parse_json_val "database" "$config_file")
  local tdd_val
  tdd_val=$(parse_json_val "tdd" "$config_file")
  local ts_val
  ts_val=$(parse_json_val "typescript" "$config_file")

  # Compile legacyCode rules
  echo "" >> "$agents_file"
  if [ "$legacy_val" = "true" ]; then
    if [ -f "$CTX_DIR/rules/legacy-true.md" ]; then
      cat "$CTX_DIR/rules/legacy-true.md" >> "$agents_file"
    fi
  else
    if [ -f "$CTX_DIR/rules/legacy-false.md" ]; then
      cat "$CTX_DIR/rules/legacy-false.md" >> "$agents_file"
    fi
  fi

  # Compile database rules
  echo "" >> "$agents_file"
  if [ "$db_val" = "production" ]; then
    if [ -f "$CTX_DIR/rules/database-production.md" ]; then
      cat "$CTX_DIR/rules/database-production.md" >> "$agents_file"
    fi
  elif [ "$db_val" = "greenfield" ]; then
    if [ -f "$CTX_DIR/rules/database-greenfield.md" ]; then
      cat "$CTX_DIR/rules/database-greenfield.md" >> "$agents_file"
    fi
  fi

  # Compile TDD rules
  if [ "$tdd_val" = "true" ]; then
    echo "" >> "$agents_file"
    if [ -f "$CTX_DIR/rules/tdd.md" ]; then
      cat "$CTX_DIR/rules/tdd.md" >> "$agents_file"
    fi
  fi

  # Compile TypeScript rules
  if [ "$ts_val" = "true" ]; then
    echo "" >> "$agents_file"
    if [ -f "$CTX_DIR/rules/typescript.md" ]; then
      cat "$CTX_DIR/rules/typescript.md" >> "$agents_file"
    fi
  fi

  # Inline tech-stack
  if [ -f "$CTX_DIR/tech-stack.md" ]; then
    echo "" >> "$agents_file"
    echo "## Tech Stack" >> "$agents_file"
    echo "" >> "$agents_file"
    # Strip the H1 header (first line) to avoid double title
    tail -n +2 "$CTX_DIR/tech-stack.md" >> "$agents_file"
  fi

  # Document convention pointer
  echo "" >> "$agents_file"
  cat >> "$agents_file" << 'CONV_EOF'
## Document Convention

- **README.md** — What is this app? (human-maintained)
- **CONTEXT.md** — Domain glossary. PM creates via grill-with-docs.
- **docs/adr/** — Architecture Decision Records. Append-only, per significant decision.
- **.ctx/tech-stack.md** — Stack defaults. Edit per project.
- **.ctx/WHY.md** — Past mistakes. `ctx check <filepath>` before editing.
CONV_EOF

  ok "AGENTS.md compiled successfully based on $config_file"
}

# ── Check ───────────────────────────────────────────────

cmd_check() {
  local file="$1"; shift
  ensure_why

  local entry=""
  local in_entry=0
  local match=0
  local has_any=0

  while IFS= read -r line; do
    if [[ "$line" =~ ^##\  ]]; then
      if [ "$match" -eq 1 ]; then
        echo -n "$entry"
        echo ""
        has_any=1
      fi
      entry="$line"$'\n'
      in_entry=1
      match=0
      continue
    fi

    if [ "$in_entry" -eq 1 ]; then
      entry+="$line"$'\n'
      if [[ "$line" =~ ^Files:.*$file ]] || [[ "$line" == *"$file"* ]]; then
        match=1
      fi
    fi
  done < "$WHY"

  if [ "$match" -eq 1 ]; then
    echo -n "$entry"
    has_any=1
  fi

  if [ "$has_any" -eq 0 ]; then
    echo "📍 No past mistakes for $file"
  fi
}

# ── Add (quick entry) ───────────────────────────────────

cmd_add() {
  local file="$1"; shift
  local message="$*"

  ensure_why

  if [ -z "$message" ]; then
    info "Paste your note (Ctrl+D when done):"
    message=$(cat)
  fi

  if [ -z "$message" ]; then
    fail "No message provided. Usage: ctx add <filepath> <reason>"
  fi

  {
    echo ""
    echo "## $(date +%Y-%m-%d): $message"
    echo "Files: $file"
    echo ""
  } >> "$WHY"

  ok "Added to WHY.md"
}

# ── Story (full post-mortem) ────────────────────────────

cmd_story() {
  local file="${1:-}"
  local title="${2:-}"

  if [ -z "$file" ] || [ -z "$title" ]; then
    fail "Usage: ctx story <filepath> \"Title\" <<'STORY'"
  fi

  ensure_why

  # Read story from stdin
  local story_content
  story_content=$(cat)

  if [ -z "$story_content" ]; then
    fail "No story content. Pipe or type the full post-mortem."
  fi

  # Generate slug and file path
  local today
  today=$(date +%Y-%m-%d)
  local slug
  slug=$(slugify "$title")
  local story_file="$MISTAKES/$today-$slug.md"

  # Create story file
  mkdir -p "$MISTAKES"
  cat > "$story_file" << STORY_EOF
# $title

**File:** $file
**Date:** $today

$story_content
STORY_EOF

  # Add entry to WHY.md with link
  {
    echo ""
    echo "## $today: $title"
    echo "Files: $file"
    echo "→ Full story: $story_file"
    echo ""
  } >> "$WHY"

  ok "Full story saved to $story_file"
  ok "Short entry added to WHY.md — linked."
}

# ── Tree ────────────────────────────────────────────────

cmd_tree() {
  if command -v eza &>/dev/null; then
    eza -T --git-ignore --ignore-glob '.ctx' "$@"
  elif command -v tree &>/dev/null; then
    tree -I '.ctx|node_modules|.git|target|dist|build' --dirsfirst "$@"
  else
    find . -not -path './.ctx/*' -not -path './.git/*' -not -path './node_modules/*' \
           -not -name '*.lock' | sort | head -200
  fi
}

# ── Setup ───────────────────────────────────────────────

setup_opencode() {
  local file="AGENTS.md"
  local marker="ctx.*Project Mistakes"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Mistakes

- Before editing a file, run `ctx check <filepath>` for past mistakes.
- After fixing something painful, run `ctx add <filepath> <reason>`.
- For full post-mortems, run `ctx story <filepath> "Title"`.

> Install: `npm install -g ctx-sh`. Files: `.ctx/WHY.md`, `.ctx/mistakes/`
EOF
  ok "ctx rules added to $file"
}

setup_cursor() {
  local dir=".cursor/rules"
  local file="$dir/ctx.mdc"

  if [ -f "$file" ]; then
    warn "ctx already set up in $file."
    return
  fi

  mkdir -p "$dir"

  cat > "$file" << 'EOF'
---
description: ctx — past mistakes for this file
globs:
---

Before editing a file, run `ctx check {{filepath}}` for past mistakes.
After fixing something painful, run `ctx add {{filepath}} <reason>`.
EOF
  ok "ctx rules created at $file"
}

setup_claude() {
  local file="CLAUDE.md"
  local marker="ctx.*Project Mistakes"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Mistakes

- Before editing, `ctx check <filepath>` for past mistakes.
- After fixing something painful, `ctx add <filepath> <reason>`.
EOF
  ok "ctx rules added to $file"
}

setup_aider() {
  local file=".aider.custom-rules.md"
  local marker="ctx.*Project Mistakes"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Mistakes

- Before editing, run `ctx check <filepath>` for past mistakes.
- After fixing something painful, run `ctx add <filepath> <reason>`.
EOF
  ok "ctx rules added to $file"
}

cmd_setup() {
  local tool="${1:-}"

  if [ -z "$tool" ]; then
    echo "Usage: ctx setup <tool>"
    echo ""
    echo "Available:"
    echo "  opencode    Add rules to AGENTS.md"
    echo "  cursor      Create .cursor/rules/ctx.mdc"
    echo "  claude      Add rules to CLAUDE.md"
    echo "  aider       Add rules to .aider.custom-rules.md"
    exit 0
  fi

  case "$tool" in
    opencode) setup_opencode ;;
    cursor)   setup_cursor ;;
    claude)   setup_claude ;;
    aider)    setup_aider ;;
    *)        fail "Unknown: $tool. Try: opencode, cursor, claude, aider" ;;
  esac
}

# ── Version ─────────────────────────────────────────────

cmd_version() {
  echo "ctx v$VERSION"
}

# ── Help ────────────────────────────────────────────────

cmd_help() {
  cat << 'HELP'
ctx — past mistakes, documented

Track WHY code is the way it is. Silent success = no entry.
Only write when something hurt and you learned something.

USAGE:
  ctx init              Create .ctx/ + tech-stack + docs/adr/ + AGENTS.md
  ctx check <file>      Show past mistakes for a file
  ctx add <file> <msg>  Quick note to WHY.md
  ctx add <file>        (stdin) Quick note from stdin
  ctx story <file> "T"  Full post-mortem (reads stdin)
  ctx compile           Compile local AGENTS.md (merges tech-stack + rules)
  ctx setup <tool>      Wire AI (opencode|cursor|claude|aider)
  ctx tree              Show project tree
  ctx help              This message

EXAMPLES:
  ctx init
  ctx check src/lib/upload.ts

  # Quick note
  ctx add src/lib/upload.ts "Workers 10MB limit forced chunked upload"

  # Full post-mortem
  ctx story src/lib/upload.ts "Workers 10MB limit" <<'STORY'
  ## What we tried
  1. Increased body parser — didn't help.
  2. Checked Worker logs — nothing. Error never arrived.
  3. Found 413 in nginx logs — nginx eats it before Worker runs.

  ## Root cause
  Workers hard limit 10MB. Nginx masks the error.

  ## Fix
  Split into 5MB chunks. ChunkedUploadService in lib/chunked.ts.
  STORY

LAYOUT:
  .ctx/
    WHY.md           ← short entries, linked to full stories
    tech-stack.md    ← opinionated stack defaults
    mistakes/        ← full post-mortems, one per scar
    rules/           ← config-driven rule templates
  docs/
    adr/             ← architecture decision records (append-only)
  AGENTS.md          ← compiled: mistakes + stack + rules

MORE:
  https://github.com/pantorn/ctx
HELP
}

# ── Main ────────────────────────────────────────────────

main() {
  local cmd="${1:-help}"; shift 2>/dev/null || true

  case "$cmd" in
    init)    cmd_init "$@" ;;
    compile) cmd_compile "$@" ;;
    check)   cmd_check "$@" ;;
    add)     cmd_add "$@" ;;
    story)   cmd_story "$@" ;;
    setup)   cmd_setup "$@" ;;
    tree)    cmd_tree "$@" ;;
    version|--version|-v) cmd_version ;;
    help|--help|-h|"") cmd_help ;;
    *)       fail "Unknown command: $cmd. Try 'ctx help'." ;;
  esac
}

main "$@"
