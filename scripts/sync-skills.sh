#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="$ROOT/skills/agent-collab/SKILL.md"
TARGETS=(
  "$ROOT/.claude/skills/agent-collab/SKILL.md"
  "$ROOT/.agents/skills/agent-collab/SKILL.md"
)

MODE="${1:-}"
if [[ "$MODE" != "" && "$MODE" != "--check" ]]; then
  echo "Usage: bash scripts/sync-skills.sh [--check]" >&2
  exit 2
fi
[[ -f "$SOURCE" ]] || { echo "Missing canonical Skill: $SOURCE" >&2; exit 1; }

if [[ "$MODE" == "--check" ]]; then
  failed=0
  for target in "${TARGETS[@]}"; do
    if [[ -f "$target" ]] && cmp -s "$SOURCE" "$target"; then
      echo "[OK] ${target#"$ROOT"/}"
    else
      echo "[OUT OF SYNC] ${target#"$ROOT"/}"
      failed=1
    fi
  done
  exit "$failed"
fi

for target in "${TARGETS[@]}"; do
  mkdir -p "$(dirname -- "$target")"
  cp "$SOURCE" "$target"
  echo "[SYNCED] ${target#"$ROOT"/}"
done
