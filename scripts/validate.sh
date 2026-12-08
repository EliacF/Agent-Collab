#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ "$(basename -- "$SCRIPT_DIR")" == "bin" && "$(basename -- "$(dirname -- "$SCRIPT_DIR")")" == ".agent-collab" ]]; then
  DEFAULT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
else
  DEFAULT_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
fi
TARGET="$DEFAULT_ROOT"
TARGET_SET=0
RUN_TESTS=0

usage() {
  cat <<'EOF'
Usage:
  bash scripts/validate.sh [--target PATH] [--tests]

Checks Agent-Collab files, Skill metadata/synchronization and Bash syntax.
--tests also runs the installer regression test (package repository only).
EOF
}

while (($#)); do
  case "$1" in
    --target)
      [[ $# -ge 2 ]] || { echo "ERROR: --target requires a path" >&2; exit 2; }
      TARGET="$2"; TARGET_SET=1; shift 2 ;;
    --tests)
      RUN_TESTS=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    -* )
      echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
    *)
      if (( TARGET_SET == 0 )); then
        TARGET="$1"
        TARGET_SET=1
        shift
      else
        echo "ERROR: unexpected argument: $1" >&2; usage >&2; exit 2
      fi ;;
  esac
done

[[ -d "$TARGET" ]] || { echo "ERROR: target directory not found: $TARGET" >&2; exit 2; }
TARGET="$(cd -- "$TARGET" && pwd)"
ERRORS=0
WARNINGS=0
ok()   { printf '  [OK]   %s\n' "$1"; }
warn() { printf '  [WARN] %s\n' "$1"; WARNINGS=$((WARNINGS + 1)); }
fail() { printf '  [FAIL] %s\n' "$1"; ERRORS=$((ERRORS + 1)); }

printf 'Agent-Collab v4.3 validation: %s\n' "$TARGET"

claude_skill="$TARGET/.claude/skills/agent-collab/SKILL.md"
codex_skill="$TARGET/.agents/skills/agent-collab/SKILL.md"
for file in "$claude_skill" "$codex_skill" "$TARGET/CLAUDE.md" "$TARGET/AGENTS.md"; do
  if [[ -f "$file" ]]; then ok "${file#"$TARGET"/}"; else fail "missing ${file#"$TARGET"/}"; fi
done

if [[ -f "$claude_skill" ]]; then
  grep -q '^name: agent-collab$' "$claude_skill" && ok 'Skill name metadata' || fail 'invalid/missing Skill name'
  grep -q '^description:' "$claude_skill" && ok 'Skill description metadata' || fail 'missing Skill description'
  grep -q '## 1. Anticomplacencia' "$claude_skill" && ok 'anti-sycophancy policy' || fail 'anti-sycophancy section missing'
  grep -q '## 4. Design-First' "$claude_skill" && ok 'design-first gate' || fail 'design-first section missing'
  grep -q '## 8. Automatización Claude Code' "$claude_skill" && ok 'cross-agent automation policy' || fail 'cross-agent automation section missing'
  grep -q 'No impongas un frontend a cada backend' "$claude_skill" && ok 'frontend/backend applicability policy' || fail 'frontend/backend applicability section missing'
fi

if [[ -f "$claude_skill" && -f "$codex_skill" ]]; then
  if cmp -s "$claude_skill" "$codex_skill"; then ok 'Claude/Codex Skills synchronized'; else fail 'Claude/Codex Skills differ'; fi
fi

canonical="$TARGET/skills/agent-collab/SKILL.md"
if [[ -f "$canonical" ]]; then
  cmp -s "$canonical" "$claude_skill" && ok 'canonical/Claude Skill synchronized' || fail 'canonical and Claude Skill differ'
  cmp -s "$canonical" "$codex_skill" && ok 'canonical/Codex Skill synchronized' || fail 'canonical and Codex Skill differ'
fi

if [[ -f "$TARGET/templates/token-saver.conf" ]]; then
  token_conf="$TARGET/templates/token-saver.conf"
elif [[ -f "$TARGET/.agent-collab/token-saver.conf" ]]; then
  token_conf="$TARGET/.agent-collab/token-saver.conf"
else
  token_conf=""
fi
if [[ -n "$token_conf" ]]; then
  grep -q '^TOKEN_MODE=ECO

for file in "$TARGET/scripts/install.sh" "$TARGET/scripts/sync-skills.sh" "$TARGET/scripts/validate.sh" "$TARGET/scripts/bridge.sh" "$TARGET/scripts/preflight.sh" "$TARGET/scripts/design-check.sh" "$TARGET/.agent-collab/bin/bridge.sh" "$TARGET/.agent-collab/bin/preflight.sh" "$TARGET/.agent-collab/bin/design-check.sh"; do
  if [[ -f "$file" ]]; then
    if bash -n "$file"; then ok "Bash syntax: ${file#"$TARGET"/}"; else fail "Bash syntax: ${file#"$TARGET"/}"; fi
  fi
done

if [[ -d "$TARGET/.git" ]] && command -v git >/dev/null 2>&1; then
  ok 'Git repository detected'
  if [[ -n "$(git -C "$TARGET" status --short 2>/dev/null)" ]]; then
    warn 'working tree contains changes; inspect before commit'
  else
    ok 'working tree clean'
  fi
else
  warn 'Git metadata unavailable; Git checks skipped'
fi

if (( RUN_TESTS )); then
  for test_file in "$TARGET/tests/test_installer.sh" "$TARGET/tests/test_bridge.sh" "$TARGET/tests/test_design.sh"; do
    if [[ -f "$test_file" ]]; then
      if bash "$test_file"; then ok "regression tests: ${test_file#"$TARGET"/}"; else fail "regression tests: ${test_file#"$TARGET"/}"; fi
    else
      warn "test not found: ${test_file#"$TARGET"/}; skipped"
    fi
  done
fi

printf '\nSummary: %s error(s), %s warning(s).\n' "$ERRORS" "$WARNINGS"
(( ERRORS == 0 ))
 "$token_conf" && ok 'ECO token saver default' || fail 'token saver is not ECO by default'
  grep -q '^CODEX_MODEL=gpt-6-luna

for file in "$TARGET/scripts/install.sh" "$TARGET/scripts/sync-skills.sh" "$TARGET/scripts/validate.sh" "$TARGET/scripts/bridge.sh" "$TARGET/scripts/preflight.sh" "$TARGET/scripts/design-check.sh" "$TARGET/.agent-collab/bin/bridge.sh" "$TARGET/.agent-collab/bin/preflight.sh" "$TARGET/.agent-collab/bin/design-check.sh"; do
  if [[ -f "$file" ]]; then
    if bash -n "$file"; then ok "Bash syntax: ${file#"$TARGET"/}"; else fail "Bash syntax: ${file#"$TARGET"/}"; fi
  fi
done

if [[ -d "$TARGET/.git" ]] && command -v git >/dev/null 2>&1; then
  ok 'Git repository detected'
  if [[ -n "$(git -C "$TARGET" status --short 2>/dev/null)" ]]; then
    warn 'working tree contains changes; inspect before commit'
  else
    ok 'working tree clean'
  fi
else
  warn 'Git metadata unavailable; Git checks skipped'
fi

if (( RUN_TESTS )); then
  for test_file in "$TARGET/tests/test_installer.sh" "$TARGET/tests/test_bridge.sh" "$TARGET/tests/test_design.sh"; do
    if [[ -f "$test_file" ]]; then
      if bash "$test_file"; then ok "regression tests: ${test_file#"$TARGET"/}"; else fail "regression tests: ${test_file#"$TARGET"/}"; fi
    else
      warn "test not found: ${test_file#"$TARGET"/}; skipped"
    fi
  done
fi

printf '\nSummary: %s error(s), %s warning(s).\n' "$ERRORS" "$WARNINGS"
(( ERRORS == 0 ))
 "$token_conf" && ok 'Codex low-cost model configured' || fail 'Codex ECO model mismatch'
fi

for file in "$TARGET/scripts/install.sh" "$TARGET/scripts/sync-skills.sh" "$TARGET/scripts/validate.sh" "$TARGET/scripts/bridge.sh" "$TARGET/scripts/preflight.sh" "$TARGET/scripts/design-check.sh" "$TARGET/.agent-collab/bin/bridge.sh" "$TARGET/.agent-collab/bin/preflight.sh" "$TARGET/.agent-collab/bin/design-check.sh"; do
  if [[ -f "$file" ]]; then
    if bash -n "$file"; then ok "Bash syntax: ${file#"$TARGET"/}"; else fail "Bash syntax: ${file#"$TARGET"/}"; fi
  fi
done

if [[ -d "$TARGET/.git" ]] && command -v git >/dev/null 2>&1; then
  ok 'Git repository detected'
  if [[ -n "$(git -C "$TARGET" status --short 2>/dev/null)" ]]; then
    warn 'working tree contains changes; inspect before commit'
  else
    ok 'working tree clean'
  fi
else
  warn 'Git metadata unavailable; Git checks skipped'
fi

if (( RUN_TESTS )); then
  for test_file in "$TARGET/tests/test_installer.sh" "$TARGET/tests/test_bridge.sh" "$TARGET/tests/test_design.sh"; do
    if [[ -f "$test_file" ]]; then
      if bash "$test_file"; then ok "regression tests: ${test_file#"$TARGET"/}"; else fail "regression tests: ${test_file#"$TARGET"/}"; fi
    else
      warn "test not found: ${test_file#"$TARGET"/}; skipped"
    fi
  done
fi

printf '\nSummary: %s error(s), %s warning(s).\n' "$ERRORS" "$WARNINGS"
(( ERRORS == 0 ))
