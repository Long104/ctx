#!/usr/bin/env bash
# Test suite for ctx.sh
# Usage: bash test-ctx.sh  (run from any temp dir)
set -euo pipefail

PASS=0
FAIL=0
CTX="$(cd "$(dirname "$0")" && pwd)/ctx.sh"

header() { echo -e "\n━━━ $1 ━━━"; }
pass()   { PASS=$((PASS+1)); echo "  ✓ $1"; }
fail()   { FAIL=$((FAIL+1)); echo "  ✗ $1"; }

cleanup() {
  [[ -n "${TEST_DIR:-}" ]] && rm -rf "$TEST_DIR"
}
trap cleanup EXIT

# Each test runs in its own temp dir
run_test() {
  local name="$1"
  shift
  TEST_DIR="$(mktemp -d /tmp/ctx-test-XXXXXX)"
  cd "$TEST_DIR"
  if "$@" 2>/dev/null; then
    pass "$name"
  else
    fail "$name (in $TEST_DIR)"
  fi
  cd /
  rm -rf "$TEST_DIR"
  TEST_DIR=""
}

# ── Test: init creates expected structure ───────────────────

header "ctx init"
run_test "init creates .ctx/" bash -c "
  $CTX init >/dev/null
  [ -d .ctx ]
"
run_test "init creates WHY.md" bash -c "
  $CTX init >/dev/null
  [ -f .ctx/WHY.md ]
"
run_test "init creates mistakes/" bash -c "
  $CTX init >/dev/null
  [ -d .ctx/mistakes ]
"
run_test "init creates rules/" bash -c "
  $CTX init >/dev/null
  [ -d .ctx/rules ]
"
run_test "init creates docs/adr/" bash -c "
  $CTX init >/dev/null
  [ -d docs/adr ]
"
run_test "init creates AGENTS.md" bash -c "
  $CTX init >/dev/null
  [ -f AGENTS.md ]
"
run_test "init creates ctx.config.json" bash -c "
  $CTX init >/dev/null
  [ -f ctx.config.json ]
"
run_test "init recompile on rerun" bash -c "
  $CTX init >/dev/null
  touch .ctx/rules/tdd.md
  $CTX init >/dev/null 2>&1
  grep -q 'Test-Driven' AGENTS.md
"
run_test "init creates tech-stack.md" bash -c "
  $CTX init >/dev/null
  [ -f .ctx/tech-stack.md ]
"

# ── Test: check command (critical — C1 fix) ────────────────

header "ctx check"
run_test "check returns no match for unknown file" bash -c "
  $CTX init >/dev/null
  result=\$($CTX check nonexistent.ts)
  echo \"\$result\" | grep -q 'No past mistakes'
"
run_test "check finds exact match (C1: no false positive)" bash -c "
  $CTX init >/dev/null
  echo >> .ctx/WHY.md
  echo '## 2026-01-01: upload bug' >> .ctx/WHY.md
  echo 'Files: src/lib/upload.ts' >> .ctx/WHY.md
  echo '' >> .ctx/WHY.md
  result=\$($CTX check src/lib/upload.ts 2>/dev/null)
  echo \"\$result\" | grep -q 'upload bug'
"
run_test "check does NOT match substring 'load' (C1 fix)" bash -c "
  $CTX init >/dev/null
  echo >> .ctx/WHY.md
  echo '## 2026-01-01: upload bug' >> .ctx/WHY.md
  echo 'Files: src/lib/upload.ts' >> .ctx/WHY.md
  echo '' >> .ctx/WHY.md
  result=\$($CTX check load 2>/dev/null)
  echo \"\$result\" | grep -q 'No past mistakes'
"
run_test "check does NOT match substring 'user' in 'users' (C1 fix)" bash -c "
  $CTX init >/dev/null
  echo >> .ctx/WHY.md
  echo '## 2026-01-01: users route' >> .ctx/WHY.md
  echo 'Files: src/users.ts' >> .ctx/WHY.md
  echo '' >> .ctx/WHY.md
  result=\$($CTX check src/user.ts 2>/dev/null)
  echo \"\$result\" | grep -q 'No past mistakes'
"

# ── Test: add command ───────────────────────────────────────

header "ctx add"
run_test "add creates entry in WHY.md" bash -c "
  $CTX init >/dev/null
  $CTX add src/test.ts 'test reason' >/dev/null
  grep -q 'test reason' .ctx/WHY.md
"
run_test "add without args reads stdin (no crash)" bash -c "
  $CTX init >/dev/null
  echo 'stdin note' | $CTX add test.ts >/dev/null 2>&1
  grep -q 'stdin note' .ctx/WHY.md
"

# ── Test: compile command ──────────────────────────────────

header "ctx compile"
run_test "compile generates AGENTS.md" bash -c "
  $CTX init >/dev/null
  rm -f AGENTS.md
  $CTX compile >/dev/null
  [ -f AGENTS.md ]
"
run_test "compile includes rules from config" bash -c "
  $CTX init >/dev/null
  grep -q 'TypeScript Guidelines' AGENTS.md
"
run_test "compile includes project_type from config" bash -c "
  $CTX init >/dev/null
  grep -q 'project_type: web' AGENTS.md
  grep -Fq 'This is a **web** project' AGENTS.md
"
run_test "compile project_type updates on config change" bash -c "
  $CTX init >/dev/null
  sed -i '' 's/web/cli/' ctx.config.json 2>/dev/null || sed -i 's/web/cli/' ctx.config.json
  $CTX compile >/dev/null
  grep -q 'project_type: cli' AGENTS.md
"

# ── Test: setup command ────────────────────────────────────

header "ctx setup"
run_test "setup opencode adds to AGENTS.md" bash -c "
  $CTX init >/dev/null
  $CTX setup opencode >/dev/null 2>&1
  grep -q 'ctx check' AGENTS.md
"
run_test "setup cursor creates rule file" bash -c "
  $CTX init >/dev/null
  $CTX setup cursor >/dev/null 2>&1
  [ -f .cursor/rules/ctx.mdc ]
"

# ── Test: tree command ─────────────────────────────────────

header "ctx tree"
run_test "tree runs without error" bash -c "
  $CTX init >/dev/null
  $CTX tree >/dev/null 2>&1
"

# ── Test: help command ─────────────────────────────────────

header "ctx help"
run_test "help shows usage" bash -c "
  $CTX help | grep -q 'USAGE'
"
run_test "version shows number" bash -c "
  $CTX version | grep -q 'ctx v'
"

# ── Results ────────────────────────────────────────────────

echo ""
echo "━━━ Results ━━━"
echo "  PASS: $PASS"
echo "  FAIL: $FAIL"
[[ "$FAIL" -eq 0 ]] && echo "  Status: ALL PASSED" || echo "  Status: $FAIL TEST(S) FAILED"
exit $FAIL
