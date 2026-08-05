#!/usr/bin/env bash
set -euo pipefail

VERSION="0.6.0"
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
    warn ".ctx/ already exists. Recompiling AGENTS.md..."
    cmd_compile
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

  # Create default tech-stack.md (blank template)
  cat > "$CTX_DIR/tech-stack.md" << 'STACK_EOF'
# Tech Stack

> Set `project_type` in `ctx.config.json` first. Then fill relevant sections.
> Delete sections that don't apply. This captures CONVENTIONS, not installed packages.
> Deviations require an ADR in docs/adr/.

## Project Type
<!-- Set in ctx.config.json: web | desktop | mobile | cli | library | ai-ml | art | game | embedded | other -->

## Language & Runtime
<!-- TypeScript/Node? Python? Rust? Go? Swift? -->

## Framework
<!-- Web: Next.js/Hono/Astro | Desktop: Tauri/Electron | Mobile: Expo/Flutter | CLI: Cobra/Clap | AI: PyTorch/HF -->

## Styling (if applicable)
<!-- Web: Tailwind v4 | Desktop: native toolkit | N/A for non-visual -->

## Components (if applicable)
<!-- shadcn/ui? 21st.dev? Native widgets? N/A? -->

## State & Data
<!-- Zustand? TanStack Query? SQLite? PostgreSQL? Pandas? N/A? -->

## Database (if applicable)
<!-- Postgres+Drizzle? SQLite? DuckDB? None? -->

## Auth (if applicable)
<!-- Better Auth? Clerk? OS keychain? None? -->

## Testing
<!-- Vitest? Playwright? pytest? cargo test? Check what exists -->

## Deployment
<!-- Vercel? Docker? App Store? PyPI? crates.io? Binary release? -->
STACK_EOF

  # Create .gitkeep for adr directory
  touch "docs/adr/.gitkeep"

  # Create default ctx.config.json
  # Convention: key = filename in rules/, value = boolean
  # true  → include rules/{key}.md if it exists
  # false → skip
  # Special: "project_type" is a string, not a rule toggle.
  #          It controls which tech-stack sections are relevant.
  cat > "ctx.config.json" << 'CONFIG_EOF'
{
  "project_type": "web",
  "legacy-false": true,
  "database-greenfield": true,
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
  warn "ctx section added to AGENTS.md between sentinel markers."
  warn "Re-running 'ctx init' or 'ctx compile' will update only the ctx-managed section."
  warn "Your custom AGENTS.md content outside the markers is always preserved."

# ── Compile ─────────────────────────────────────────────

cmd_compile() {
  local config_file="ctx.config.json"
  if [ ! -f "$config_file" ]; then
    fail "No $config_file found. Run 'ctx init' first."
  fi

  local agents_file="AGENTS.md"
  local start_marker="<!-- ctx-managed:start -->"
  local end_marker="<!-- ctx-managed:end -->"

  # Extract project_type (string value, not a boolean rule toggle)
  local project_type
  project_type=$(grep -oE '"project_type"[[:space:]]*:[[:space:]]*"[^"]*"' "$config_file" \
    | grep -oE '"[^"]*"$' \
    | tr -d '"' \
    | head -1)
  project_type="${project_type:-unspecified}"

  # Build ctx-managed section into temp file
  local tmp_file
  tmp_file=$(mktemp)

  {
    echo "$start_marker"
    echo ""
    echo "## Project Type: ${project_type}"
    echo ""
    echo "> This is a **${project_type}** project. Tailor all suggestions, patterns, and tooling to this domain."
    echo ""
    echo "## ctx — Project Mistakes"
    echo ""
    echo "- Before editing a file, run \`ctx check <filepath>\` for past mistakes."
    echo "- After fixing something painful, run \`ctx add <filepath> <reason>\`."
    echo "- For full post-mortems, run \`ctx story <filepath> \"Title\"\`."
    echo ""
    echo "> Install: \`npm install -g ctx-sh\`. Files: \`.ctx/WHY.md\`, \`.ctx/mistakes/\`"
  } > "$tmp_file"

  # Dynamic rule loading:
  # Convention: if key value is true → include rules/{key}.md
  local active_rules
  active_rules=$(grep -oE '"[^"]+"[[:space:]]*:[[:space:]]*true' "$config_file" \
    | grep -oE '"[^"]+"' \
    | tr -d '"' \
    | tr '\n' ' ')

  for key in $active_rules; do
    local rule_file="$CTX_DIR/rules/${key}.md"
    if [ -f "$rule_file" ]; then
      echo "" >> "$tmp_file"
      cat "$rule_file" >> "$tmp_file"
    else
      warn "rules/${key}.md not found, skipping"
    fi
  done

  # Inline tech-stack
  if [ -f "$CTX_DIR/tech-stack.md" ]; then
    echo "" >> "$tmp_file"
    echo "## Tech Stack" >> "$tmp_file"
    echo "" >> "$tmp_file"
    # Strip the H1 header (first line) to avoid double title
    tail -n +2 "$CTX_DIR/tech-stack.md" >> "$tmp_file"
  fi

  # Document convention pointer
  echo "" >> "$tmp_file"
  cat >> "$tmp_file" << 'CONV_EOF'
## Document Convention

- **README.md** — What is this app? (human-maintained)
- **CONTEXT.md** — Domain glossary. PM creates via grill-with-docs.
- **docs/adr/** — Architecture Decision Records. Append-only, per significant decision.
- **.ctx/tech-stack.md** — Stack conventions. Edit per project.
- **.ctx/WHY.md** — Past mistakes. `ctx check <filepath>` before editing.
CONV_EOF

  echo "" >> "$tmp_file"
  echo "$end_marker" >> "$tmp_file"

  # ── Merge into AGENTS.md ──────────────────────────────
  # Three cases:
  # 1. AGENTS.md has markers → replace only the ctx-managed section
  # 2. AGENTS.md exists but no markers → append ctx section
  # 3. No AGENTS.md → create fresh
  if [ -f "$agents_file" ] && grep -qF "$start_marker" "$agents_file" 2>/dev/null; then
    # Case 1: Replace only the ctx-managed section, preserve everything else
    local start_line end_line
    start_line=$(grep -nF "$start_marker" "$agents_file" | head -1 | cut -d: -f1)
    end_line=$(grep -nF "$end_marker" "$agents_file" | head -1 | cut -d: -f1)

    {
      head -n $((start_line - 1)) "$agents_file"
      cat "$tmp_file"
      tail -n +$((end_line + 1)) "$agents_file"
    } > "${agents_file}.tmp"
    mv "${agents_file}.tmp" "$agents_file"

    ok "AGENTS.md recompiled (ctx section updated, custom content preserved)"
  elif [ -f "$agents_file" ]; then
    # Case 2: AGENTS.md exists but no markers — append ctx section
    {
      echo ""
      cat "$tmp_file"
    } >> "$agents_file"
    ok "AGENTS.md updated (ctx section appended, existing content preserved)"
  else
    # Case 3: No AGENTS.md — create fresh with frontmatter + ctx section
    cat > "$agents_file" << FRONT_EOF
---
description: AI integration rules for this project
project_type: ${project_type}
---

FRONT_EOF
    cat "$tmp_file" >> "$agents_file"
    ok "AGENTS.md created (fresh with ctx section)"
  fi

  rm -f "$tmp_file"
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
      # Only match Files: line — exact whitespace-delimited tokens, no substring
      if [[ "$line" =~ ^Files:[[:space:]] ]]; then
        local rest="${line#Files:}"
        # shellcheck disable=SC2206
        local tokens=($rest)
        local tok
        for tok in "${tokens[@]}"; do
          if [[ "$tok" == "$file" ]]; then
            match=1
            break
          fi
        done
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
  local file="CONVENTIONS.md"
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
    echo "  aider       Add rules to CONVENTIONS.md"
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
  ctx compile           Recompile ctx section in AGENTS.md (preserves custom content)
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
    tech-stack.md    ← blank template, fill per project
    mistakes/        ← full post-mortems, one per scar
    rules/           ← rule files (filename = config key)
  docs/
    adr/             ← architecture decision records (append-only)
  ctx.config.json    ← rule flags: key=true → include rules/{key}.md
  AGENTS.md          ← compiled: mistakes + rules + stack

CUSTOM RULES:
  1. Add to ctx.config.json:  "rust": true
  2. Create file:             .ctx/rules/rust.md
  3. Run:                     ctx compile
  Disable: change true → false in config, recompile.

MORE:
  https://github.com/Long104/ctx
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
