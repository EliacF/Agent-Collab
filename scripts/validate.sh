#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"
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
TARGET="$(agent_collab_normalize_path "$TARGET")"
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
  grep -Fq '## 8. Coordinación Codex ↔ Claude' "$claude_skill" && grep -Fq 'consulta cruzada antes de la primera respuesta sustantiva' "$claude_skill" && grep -Fq 'máximo una consulta previa' "$claude_skill" && ok 'bounded pre-response cross-agent workflow' || fail 'cross-agent coordination policy missing consultation or turn limit'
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
  grep -qx 'CLAUDE_MODEL=haiku' "$token_conf" && ok 'Claude defaults to Haiku' || fail 'Claude model must default to Haiku'
  grep -qx 'CLAUDE_EFFORT=low' "$token_conf" && ok 'Claude effort defaults to low' || fail 'Claude effort must default to low'
else
  warn 'token-saver.conf not found; installed projects may not include package templates'
fi

bridge="$TARGET/scripts/bridge.sh"
if [[ -f "$bridge" ]]; then
  grep -Fq '[[ "$CLAUDE_MODEL" == "haiku" || "$CLAUDE_MODEL" == "sonnet" ]]' "$bridge" && ok 'Claude bridge model allowlist' || fail 'Claude bridge must allowlist Haiku/Sonnet'
  grep -Fq 'research|writing) CLAUDE_MODEL="haiku"' "$bridge" && grep -Fq 'code) CLAUDE_MODEL="sonnet"' "$bridge" && ok 'Claude model is enforced by work kind' || fail 'Claude work-kind model routing is missing'
  if grep -Fq 'claude_model_args+=(--fallback-model' "$bridge"; then fail 'Claude bridge must not pass an identical primary/fallback model'; else ok 'Claude dispatch has no invalid duplicate fallback'; fi
  grep -Fq '[[ "$CLAUDE_EFFORT" == "low" || "$CLAUDE_EFFORT" == "medium" ]]' "$bridge" && ok 'Claude bridge effort limit' || fail 'Claude bridge must limit effort to low/medium'
  grep -Fq '[[ -t 0 ]]' "$bridge" && ok 'Premium Claude requires an interactive terminal' || fail 'Premium Claude must require interactive consent'
else
  warn 'scripts/bridge.sh not found; Claude model enforcement cannot be checked'
fi

scripts=(install.sh sync-skills.sh validate.sh bridge.sh preflight.sh design-check.sh project-map.sh configure-project.sh path-utils.sh ask-claude.sh ac.sh generate-skill-guide.sh)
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
  for test_file in "$TARGET/tests/test_installer.sh" "$TARGET/tests/test_bridge.sh" "$TARGET/tests/test_design.sh" "$TARGET/tests/test_map.sh" "$TARGET/tests/test_configure.sh" "$TARGET/tests/test_skill_guide.sh" "$TARGET/tests/test_coordination.sh" "$TARGET/tests/test_commands.sh"; do
    if [[ -f "$test_file" ]]; then
      bash "$test_file" && ok "regression tests: ${test_file##*/}" || fail "regression tests: ${test_file##*/}"
    else
      warn "test not found: ${test_file#"$TARGET"/}; skipped"
    fi
  done
fi

printf '\nSummary: %s error(s), %s warning(s).\n' "$ERRORS" "$WARNINGS"
(( ERRORS == 0 ))
