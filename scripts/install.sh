#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'EOF'
Agent-Collab v4 installer

Usage:
  bash scripts/install.sh [--target PATH] [--update-skills] [--dry-run]

Options:
  --target PATH     Project root (default: current directory).
  --update-skills   Replace both installed Skill copies after timestamped backups.
  --dry-run         Show intended changes without writing files.
  -h, --help        Show this help.

Existing CLAUDE.md, AGENTS.md and state files are never overwritten.
Existing Skills are staged for review unless --update-skills is explicit.
EOF
}

TARGET="$PWD"
UPDATE_SKILLS=0
DRY_RUN=0

while (($#)); do
  case "$1" in
    --target)
      [[ $# -ge 2 ]] || { echo "ERROR: --target requires a path" >&2; exit 2; }
      TARGET="$2"; shift 2 ;;
    --update-skills)
      UPDATE_SKILLS=1; shift ;;
    --dry-run)
      DRY_RUN=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd -- "$(dirname -- "\${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
CANONICAL="$PACKAGE_ROOT/skills/agent-collab/SKILL.md"

for source in "$CANONICAL" "$PACKAGE_ROOT/CLAUDE.md" "$PACKAGE_ROOT/AGENTS.md"; do
  [[ -f "$source" ]] || { echo "ERROR: package file missing: $source" >&2; exit 1; }
done

if (( DRY_RUN )); then
  printf 'DRY RUN — destino: %s\n' "$TARGET"
  printf 'Se crearán los archivos de Skill que falten en .claude/skills/ y .agents/skills/.\n'
  printf 'Se crearán instrucciones y plantillas solo cuando no existan.\n'
  if (( UPDATE_SKILLS )); then
    printf 'Las Skills existentes distintas se actualizarían con backup previo.\n'
  else
    printf 'Las Skills existentes distintas se conservarán y la versión entrante se dejará en .agent-collab/incoming/.\n'
  fi
  exit 0
fi

mkdir -p "$TARGET"
TARGET="$(cd -- "$TARGET" && pwd)"

copy_if_missing() {
  local src="$1" dst="$2" rel
  rel="\${dst#"$TARGET"/}"
  mkdir -p "$(dirname -- "$dst")"
  if [[ ! -e "$dst" ]]; then
    cp "$src" "$dst"
    printf '[INSTALLED] %s\n' "$rel"
  elif cmp -s "$src" "$dst"; then
    printf '[UNCHANGED] %s\n' "$rel"
  else
    printf '[PRESERVED] %s (already exists)\n' "$rel"
  fi
}

unique_path() {
  local base="$1" candidate="$1" n=1
  while [[ -e "$candidate" ]]; do
    candidate="\${base%.*}-$n.\${base##*.}"
    ((n += 1))
  done
  printf '%s' "$candidate"
}

install_skill() {
  local relative destination backup incoming agent
  relative="$1"
  destination="$TARGET/$relative"
  case "$relative" in
    .claude/*) agent="claude" ;;
    .agents/*) agent="codex" ;;
    *) agent="agent" ;;
  esac
  mkdir -p "$(dirname -- "$destination")"

  if [[ ! -e "$destination" ]]; then
    cp "$CANONICAL" "$destination"
    printf '[INSTALLED] %s\n' "$relative"
    return
  fi

  if cmp -s "$CANONICAL" "$destination"; then
    printf '[UNCHANGED] %s\n' "$relative"
    return
  fi

  if (( UPDATE_SKILLS )); then
    mkdir -p "$TARGET/.agent-collab/backups"
    backup="$(unique_path "$TARGET/.agent-collab/backups/SKILL-$agent-$(date '+%Y%m%d-%H%M%S').md")"
    cp "$destination" "$backup"
    cp "$CANONICAL" "$destination"
    printf '[UPDATED] %s (backup: %s)\n' "$relative" "\${backup#"$TARGET"/}"
  else
    mkdir -p "$TARGET/.agent-collab/incoming"
    incoming="$(unique_path "$TARGET/.agent-collab/incoming/SKILL-v4-$agent.md")"
    cp "$CANONICAL" "$incoming"
    printf '[STAGED] %s differs; existing copy preserved; incoming: %s\n' \
      "$relative" "\${incoming#"$TARGET"/}"
  fi
}

install_skill ".claude/skills/agent-collab/SKILL.md"
install_skill ".agents/skills/agent-collab/SKILL.md"

copy_if_missing "$PACKAGE_ROOT/CLAUDE.md" "$TARGET/CLAUDE.md"
copy_if_missing "$PACKAGE_ROOT/AGENTS.md" "$TARGET/AGENTS.md"

# Provide optional integration snippets without editing user-owned instruction files.
if [[ -e "$TARGET/CLAUDE.md" ]]; then
  copy_if_missing "$PACKAGE_ROOT/integrations/CLAUDE.md" "$TARGET/.agent-collab/integrations/CLAUDE.md"
fi
if [[ -e "$TARGET/AGENTS.md" ]]; then
  copy_if_missing "$PACKAGE_ROOT/integrations/AGENTS.md" "$TARGET/.agent-collab/integrations/AGENTS.md"
fi

for name in CHECKPOINT.md HANDOFF.md MAPA_CODIGO.md LEDGER.md README.md; do
  copy_if_missing "$PACKAGE_ROOT/templates/state/$name" "$TARGET/.agent-collab/$name"
done

copy_if_missing "$PACKAGE_ROOT/scripts/validate.sh" "$TARGET/.agent-collab/bin/validate.sh"
chmod +x "$TARGET/.agent-collab/bin/validate.sh" 2>/dev/null || true

printf '\nAgent-Collab v4 instalado/preparado en: %s\n' "$TARGET"
printf 'Validación: bash .agent-collab/bin/validate.sh "%s"\n' "$TARGET"
printf 'Nota: revisa e integra los fragmentos de .agent-collab/integrations/ si ya tenías instrucciones propias.\n'