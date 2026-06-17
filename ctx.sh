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
    # Start of a new entry
    if [[ "$line" =~ ^##\  ]]; then
      # Save previous entry if it matched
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
      # Check for file match in Files: line or anywhere
      if [[ "$line" =~ ^Files:.*$file ]] || [[ "$line" == *"$file"* ]]; then
        match=1
      fi
    fi
  done < "$CHRONICLES"

  # Last entry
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
    # Read from stdin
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
  ctx tree              Show project tree (excludes .ctx/)
  ctx layout            Show architecture overview
  ctx version           Show version
  ctx help              This message

EXAMPLES:
  ctx init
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
    tree)    cmd_tree "$@" ;;
    layout)  cmd_layout "$@" ;;
    version|--version|-v) cmd_version ;;
    help|--help|-h|"") cmd_help ;;
    *)       fail "Unknown command: $cmd. Try 'ctx help'." ;;
  esac
}

main "$@"
