#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
declare -a PAIRS=()
PAIRS+=("$ROOT/skills/agent-collab/SKILL.md|$ROOT/.claude/skills/agent-collab/SKILL.md")
PAIRS+=("$ROOT/skills/agent-collab/SKILL.md|$ROOT/.agents/skills/agent-collab/SKILL.md")
for source in "$ROOT"/skills/agent-collab-*/SKILL.md; do
  name="$(basename -- "$(dirname -- "$source")")"
  PAIRS+=("$source|$ROOT/.agents/skills/$name/SKILL.md")
done
for source in "$ROOT"/commands/claude/agent-collab/*.md; do
  name="${source##*/}"
  PAIRS+=("$source|$ROOT/.claude/commands/agent-collab/$name")
done

MODE="${1:-}"
if [[ "$MODE" != "" && "$MODE" != "--check" ]]; then
  echo "Usage: bash scripts/sync-skills.sh [--check]" >&2
  exit 2
fi
[[ -f "$ROOT/skills/agent-collab/SKILL.md" ]] || { echo "Missing canonical Skill" >&2; exit 1; }

if [[ "$MODE" == "--check" ]]; then
  failed=0
  for pair in "${PAIRS[@]}"; do
    source="${pair%%|*}"; target="${pair#*|}"
    if [[ -f "$target" ]] && cmp -s "$source" "$target"; then
      echo "[OK] ${target#"$ROOT"/}"
    else
      echo "[OUT OF SYNC] ${target#"$ROOT"/}"
      failed=1
    fi
  done
  exit "$failed"
fi

for pair in "${PAIRS[@]}"; do
  source="${pair%%|*}"; target="${pair#*|}"
  mkdir -p "$(dirname -- "$target")"
  cp "$source" "$target"
  echo "[SYNCED] ${target#"$ROOT"/}"
done
