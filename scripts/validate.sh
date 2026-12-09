#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if [[ "$(basename -- "$SCRIPT_DIR")" == bin && "$(basename -- "$(dirname -- "$SCRIPT_DIR")")" == .agent-collab ]]; then
  DEFAULT_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd -P)"
else
  DEFAULT_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
fi
TARGET="$DEFAULT_ROOT"
RUN_TESTS=0

usage() {
  cat <<'USAGE'
Usage:
  bash scripts/validate.sh [--target PATH] [--tests]

Checks Skill synchronization, package metadata, token defaults and Bash syntax.
--tests runs the package regression suite when test files are present.
USAGE
}
fail() { printf '  [FAIL] %s\n' "$1"; ERRORS=$((ERRORS + 1)); }
ok() { printf '  [OK]   %s\n' "$1"; }
warn() { printf '  [WARN] %s\n' "$1"; WARNINGS=$((WARNINGS + 1)); }

while (($#)); do
  case "$1" in
    --target) (($# >= 2)) || { echo 'ERROR: --target requires PATH' >&2; exit 2; }; TARGET="$2"; shift 2 ;;
    --tests) RUN_TESTS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -d "$TARGET" ]] || { echo "ERROR: target directory not found: $TARGET" >&2; exit 2; }
TARGET="$(cd -- "$TARGET" && pwd -P)"
ERRORS=0
WARNINGS=0
printf 'Agent-Collab validation: %s\n' "$TARGET"

claude_skill="$TARGET/.claude/skills/agent-collab/SKILL.md"
codex_skill="$TARGET/.agents/skills/agent-collab/SKILL.md"
canonical="$TARGET/skills/agent-collab/SKILL.md"
for file in "$claude_skill" "$codex_skill" "$TARGET/CLAUDE.md" "$TARGET/AGENTS.md"; do
  [[ -f "$file" ]] && ok "${file#"$TARGET"/}" || fail "missing ${file#"$TARGET"/}"
done
if [[ -f "$claude_skill" ]]; then
  grep -q '^name: agent-collab$' "$claude_skill" && ok 'Skill metadata' || fail 'invalid/missing Skill metadata'
  grep -Fq '## 1. Anticomplacencia' "$claude_skill" && ok 'anti-sycophancy policy' || fail 'anti-sycophancy section missing'
  grep -Fq '## 4. Design-First' "$claude_skill" && ok 'design-first gate' || fail 'design-first section missing'
  grep -Fq '## 8. Automatización Claude Code' "$claude_skill" && ok 'cross-agent automation policy' || fail 'cross-agent automation section missing'
  grep -Fq '## 8.2 Configuración y mapa interactivo' "$claude_skill" && ok 'evidence-based project map workflow' || fail 'project map workflow missing'
fi
if [[ -f "$claude_skill" && -f "$codex_skill" ]]; then
  cmp -s "$claude_skill" "$codex_skill" && ok 'Claude/Codex Skills synchronized' || fail 'Claude/Codex Skills differ'
fi
if [[ -f "$canonical" ]]; then
  cmp -s "$canonical" "$claude_skill" && ok 'canonical/Claude Skill synchronized' || fail 'canonical and Claude Skill differ'
  cmp -s "$canonical" "$codex_skill" && ok 'canonical/Codex Skill synchronized' || fail 'canonical and Codex Skill differ'
fi

token_conf=""
for candidate in "$TARGET/templates/token-saver.conf" "$TARGET/.agent-collab/token-saver.conf"; do
  if [[ -f "$candidate" ]]; then token_conf="$candidate"; break; fi
done
if [[ -n "$token_conf" ]]; then
  grep -qx 'TOKEN_MODE=ECO' "$token_conf" && ok 'ECO token saver default' || fail 'token saver is not ECO by default'
  grep -qx 'CODEX_MODEL=gpt-6-luna' "$token_conf" && ok 'Codex ECO model configured' || fail 'Codex ECO model mismatch'
else
  warn 'token-saver.conf not found; installed projects may not include package templates'
fi

scripts=(install.sh sync-skills.sh validate.sh bridge.sh preflight.sh design-check.sh project-map.sh configure-project.sh)
for name in "${scripts[@]}"; do
  file="$TARGET/scripts/$name"
  if [[ -f "$file" ]]; then
    bash -n "$file" && ok "Bash syntax: scripts/$name" || fail "Bash syntax: scripts/$name"
  elif [[ -f "$TARGET/.agent-collab/bin/$name" ]]; then
    bash -n "$TARGET/.agent-collab/bin/$name" && ok "Bash syntax: .agent-collab/bin/$name" || fail "Bash syntax: .agent-collab/bin/$name"
  elif [[ "$name" != sync-skills.sh && "$name" != install.sh ]]; then
    warn "helper missing: $name"
  fi
done

if [[ -f "$canonical" ]]; then
  bash "$TARGET/scripts/sync-skills.sh" --check >/dev/null 2>&1 && ok 'sync-skills check' || fail 'sync-skills check failed'
fi
if [[ -d "$TARGET/.git" ]] && command -v git >/dev/null 2>&1; then
  if [[ -n "$(git -C "$TARGET" status --short 2>/dev/null)" ]]; then warn 'working tree contains changes; inspect before commit'; else ok 'working tree clean'; fi
else
  warn 'Git metadata unavailable; Git checks skipped'
fi

if (( RUN_TESTS )); then
  for test_file in "$TARGET/tests/test_installer.sh" "$TARGET/tests/test_bridge.sh" "$TARGET/tests/test_design.sh" "$TARGET/tests/test_map.sh" "$TARGET/tests/test_configure.sh"; do
    if [[ -f "$test_file" ]]; then
      bash "$test_file" && ok "regression tests: ${test_file##*/}" || fail "regression tests: ${test_file##*/}"
    else
      warn "test not found: ${test_file#"$TARGET"/}; skipped"
    fi
  done
fi

printf '\nSummary: %s error(s), %s warning(s).\n' "$ERRORS" "$WARNINGS"
(( ERRORS == 0 ))
