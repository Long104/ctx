#!/usr/bin/env bash
set -euo pipefail

VERSION="0.1.0"
CTX_DIR=".ctx"
CHRONICLES="$CTX_DIR/CHRONICLES.md"
LAYOUT="$CTX_DIR/LAYOUT.md"

# ── Colors ──────────────────────────────────────────────
GREEN='\033[0;32m';  BLUE='\033[0;34m';  YELLOW='\033[1;33m'
CYAN='\033[0;36m';   RED='\033[0;31m';   NC='\033[0m'

info()  { echo -e "${BLUE}ℹ${NC} $1"; }
ok()    { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }
fail()  { echo -e "${RED}✗${NC} $1"; exit 1; }

# ── Helpers ─────────────────────────────────────────────

ensure_ctx() {
  if [ ! -f "$CHRONICLES" ]; then
    fail "No .ctx/ found in this project. Run 'ctx init' first."
  fi
}

is_setup() {
  local file="$1"
  local marker="${2:-ctx.*Project Chronicles}"
  [ -f "$file" ] && grep -q "$marker" "$file" 2>/dev/null
}

# ── Init ────────────────────────────────────────────────

cmd_init() {
  if [ -d "$CTX_DIR" ]; then
    warn ".ctx/ already exists. Skipping creation."
    exit 0
  fi

  mkdir -p "$CTX_DIR"

  cat > "$LAYOUT" << 'LAYOUT_EOF'
# Layout

> Architecture overview. Edit this to describe your project structure.
> The AI reads this once per session. Keep it concise (~200 tokens).

```
src/          — source code
```

## Entry points

## Key directories

## Data flow

## Conventions
LAYOUT_EOF

  cat > "$CHRONICLES" << 'CHRONICLES_EOF'
# Chronicles

> Record of constraints and past fixes.
> Silent success = no entry. Only write when something took >1 attempt.
> Each entry lists affected files so `ctx check <filepath>` can find them.

CHRONICLES_EOF

  ok ".ctx/ initialized"
  info "Edit $LAYOUT to describe your architecture"
  info "Run 'ctx check <file>' before significant edits"
  info "Run 'ctx add <file> <reason>' after resolving a painful fix"
  info "Run 'ctx setup <tool>' to integrate with your AI tool (opencode, cursor, claude, aider)"
}

# ── Check ───────────────────────────────────────────────

cmd_check() {
  local file="$1"; shift
  ensure_ctx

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
  done < "$CHRONICLES"

  if [ "$match" -eq 1 ]; then
    echo -n "$entry"
    has_any=1
  fi

  if [ "$has_any" -eq 0 ]; then
    echo "📍 No chronicles for $file"
  fi
}

# ── Add ─────────────────────────────────────────────────

cmd_add() {
  local file="$1"; shift
  local message="$*"

  ensure_ctx

  if [ -z "$message" ]; then
    info "Paste your entry (Ctrl+D when done):"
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
  } >> "$CHRONICLES"

  ok "Entry added to CHRONICLES.md"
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

# ── Layout ──────────────────────────────────────────────

cmd_layout() {
  if [ -f "$LAYOUT" ]; then
    cat "$LAYOUT"
  else
    fail "No LAYOUT.md found. Run 'ctx init' first."
  fi
}

# ── Setup ───────────────────────────────────────────────

SETUP_TEMPLATES=""

setup_opencode() {
  local file="AGENTS.md"
  local marker="ctx.*Project Chronicles"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file. Nothing to do."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Chronicles

This project uses `ctx` to track *why* code exists, not just *what* it does.

- **Before editing a file**, run `ctx check <filepath>` — returns past constraints and fixes for that file.
- **After fixing something painful**, run `ctx add <filepath> <reason>` — records the why for next time.
- **Architecture context** lives in `.ctx/LAYOUT.md` — read it once per session.

> Install: `npm install -g ctx-sh`
>
> Files: `.ctx/CHRONICLES.md`, `.ctx/LAYOUT.md`
EOF

  ok "ctx rules added to $file"
}

setup_cursor() {
  local dir=".cursor/rules"
  local file="$dir/ctx.mdc"

  if is_setup "$file" "ctx.*chronicles"; then
    warn "ctx already set up in $file. Nothing to do."
    return
  fi

  mkdir -p "$dir"

  cat > "$file" << 'EOF'
---
description: ctx chronicles — constraints and past fixes
globs:
---

Before editing a file, run `ctx check {{filepath}}` to check for past fixes
and constraints. After resolving something that took >2 attempts, run
`ctx add {{filepath}} <reason>` to record why.

Architecture overview is in `.ctx/LAYOUT.md` — read it once per session.
Chronicles are in `.ctx/CHRONICLES.md` — lazy-loaded by `ctx check`.
EOF

  ok "ctx rules created at $file"
}

setup_claude() {
  local file="CLAUDE.md"
  local marker="ctx.*Project Chronicles"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file. Nothing to do."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Chronicles

This project uses `ctx` to track why code exists, not just what it does.

- Before editing a file, run `ctx check <filepath>` to check for past constraints and fixes.
- After fixing something that took >2 attempts, run `ctx add <filepath> <reason>` to record why.
- Read `.ctx/LAYOUT.md` once per session for architecture context.

> Install: `npm install -g ctx-sh`
EOF

  ok "ctx rules added to $file"
}

setup_aider() {
  local file=".aider.custom-rules.md"
  local marker="ctx.*Project Chronicles"

  if is_setup "$file" "$marker"; then
    warn "ctx already set up in $file. Nothing to do."
    return
  fi

  cat >> "$file" << 'EOF'

## ctx — Project Chronicles

Before editing a file, run `ctx check <filepath>` to check for past constraints.
After fixing something that took >2 attempts, run `ctx add <filepath> <reason>`.
Read `.ctx/LAYOUT.md` once per session for architecture context.
EOF

  ok "ctx rules added to $file"
}

cmd_setup() {
  local tool="${1:-}"

  if [ -z "$tool" ]; then
    echo "Usage: ctx setup <tool>"
    echo ""
    echo "Available tools:"
    echo "  opencode    Add ctx rules to AGENTS.md"
    echo "  cursor      Create .cursor/rules/ctx.mdc"
    echo "  claude      Add ctx rules to CLAUDE.md"
    echo "  aider       Add ctx rules to .aider.custom-rules.md"
    echo ""
    echo "Examples:"
    echo "  ctx setup opencode"
    echo "  ctx setup cursor"
    echo "  ctx setup claude"
    exit 0
  fi

  case "$tool" in
    opencode) setup_opencode ;;
    cursor)   setup_cursor ;;
    claude)   setup_claude ;;
    aider)    setup_aider ;;
    *)
      fail "Unknown tool: $tool"
      echo "Available: opencode, cursor, claude, aider"
      exit 1
      ;;
  esac
}

# ── Version ─────────────────────────────────────────────

cmd_version() {
  echo "ctx v$VERSION"
}

# ── Help ────────────────────────────────────────────────

cmd_help() {
  cat << 'HELP'
ctx — project chronicles for humans and AI

Track WHY code exists, not just WHAT it does. Designed for AI-assisted
development — the AI reads chronicles before editing, writes chronicles
after fixing something painful.

USAGE:
  ctx init              Create .ctx/ with LAYOUT.md + CHRONICLES.md
  ctx check <file>      Show chronicles for a specific file
  ctx add <file> <msg>  Append a chronicle entry
  ctx add <file>        (stdin) Read entry from stdin
  ctx setup <tool>      Integrate with AI tool (opencode|cursor|claude|aider)
  ctx tree              Show project tree (excludes .ctx/)
  ctx layout            Show architecture overview
  ctx version           Show version
  ctx help              This message

SETUP:
  After running `ctx init`, tell your AI assistant about chronicles:
    ctx setup opencode      # Adds rules to AGENTS.md
    ctx setup cursor        # Creates .cursor/rules/ctx.mdc
    ctx setup claude        # Adds rules to CLAUDE.md
    ctx setup aider         # Adds rules to .aider.custom-rules.md

  The AI will then automatically call `ctx check` before editing files.

EXAMPLES:
  ctx init
  ctx setup opencode
  ctx check src/lib/upload.ts
  ctx add src/lib/upload.ts "Cloudflare Workers 10MB limit forced chunked upload"
  ctx add src/lib/upload.ts "With constraint about nginx error masking" <<'EOF'
  Workers payload limit is 10MB. Nginx returns 413 before Worker logs fire,
  masking the real error. ChunkedUploadService handles this transparently.
  EOF

DESIGN:
  • Silent success = no entry. Only scars get recorded.
  • Entries are tagged with Files: paths for fast lookup.
  • AI reads .ctx/LAYOUT.md once per session for architecture.
  • AI calls `ctx check <file>` before editing to find constraints.
  • AI calls `ctx add <file> <reason>` after resolving a >1-attempt bug.

MORE:
  https://github.com/pantorn/ctx
HELP
}

# ── Main ────────────────────────────────────────────────

main() {
  local cmd="${1:-help}"; shift 2>/dev/null || true

  case "$cmd" in
    init)    cmd_init "$@" ;;
    check)   cmd_check "$@" ;;
    add)     cmd_add "$@" ;;
    setup)   cmd_setup "$@" ;;
    tree)    cmd_tree "$@" ;;
    layout)  cmd_layout "$@" ;;
    version|--version|-v) cmd_version ;;
    help|--help|-h|"") cmd_help ;;
    *)       fail "Unknown command: $cmd. Try 'ctx help'." ;;
  esac
}

main "$@"
