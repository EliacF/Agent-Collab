#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'EOF'
Agent-Collab v4.4 installer

Usage:
  bash scripts/install.sh [--target PATH] [--update-skills] [--update-bridge] [--update-tools] [--dry-run]

Options:
  --target PATH     Project root (default: current directory).
  --update-skills   Replace both installed Skill copies after timestamped backups.
  --update-bridge   Replace the installed bridge after a timestamped backup.
  --update-tools    Replace installed helpers after timestamped backups.
  --dry-run         Show intended changes without writing files.
  -h, --help        Show this help.

Existing CLAUDE.md, AGENTS.md and state files are never overwritten.
Existing Skills are staged for review unless --update-skills is explicit.
EOF
}

TARGET="$PWD"
UPDATE_SKILLS=0
UPDATE_BRIDGE=0
UPDATE_TOOLS=0
DRY_RUN=0
SKIP_PROJECT_MAP=0

while (($#)); do
  case "$1" in
    --target)
      [[ $# -ge 2 ]] || { echo "ERROR: --target requires a path" >&2; exit 2; }
      TARGET="$2"; shift 2 ;;
    --update-skills)
      UPDATE_SKILLS=1; shift ;;
    --update-bridge)
      UPDATE_BRIDGE=1; shift ;;
    --update-tools)
      UPDATE_TOOLS=1; shift ;;
    --dry-run)
      DRY_RUN=1; shift ;;
    --skip-project-map)
      SKIP_PROJECT_MAP=1; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
source "$SCRIPT_DIR/path-utils.sh"
CANONICAL="$PACKAGE_ROOT/skills/agent-collab/SKILL.md"

for source in "$CANONICAL" "$PACKAGE_ROOT/templates/token-saver.conf" "$PACKAGE_ROOT/CLAUDE.md" "$PACKAGE_ROOT/AGENTS.md" "$PACKAGE_ROOT/scripts/path-utils.sh" "$PACKAGE_ROOT/scripts/validate.sh" "$PACKAGE_ROOT/scripts/bridge.sh" "$PACKAGE_ROOT/scripts/preflight.sh" "$PACKAGE_ROOT/scripts/design-check.sh" "$PACKAGE_ROOT/scripts/project-map.sh" "$PACKAGE_ROOT/scripts/configure-project.sh" "$PACKAGE_ROOT/scripts/ask-claude.sh" "$PACKAGE_ROOT/scripts/ac.sh"; do
  [[ -f "$source" ]] || { echo "ERROR: package file missing: $source" >&2; exit 1; }
done
for source in "$PACKAGE_ROOT"/commands/claude/agent-collab/*.md "$PACKAGE_ROOT"/skills/agent-collab-*/SKILL.md; do
  [[ -f "$source" ]] || { echo "ERROR: package command/skill missing: $source" >&2; exit 1; }
done

TARGET="$(agent_collab_normalize_path "$TARGET")"

if (( DRY_RUN )); then
  printf 'DRY RUN — destino: %s\n' "$TARGET"
  printf 'Se crearán los archivos de Skill que falten en .claude/skills/ y .agents/skills/.\n'
  printf 'Se crearán instrucciones, plantillas y configuración TOKEN SAVER ECO solo cuando no existan.\n'
  if (( SKIP_PROJECT_MAP )); then printf 'Se omitirá la generación local del mapa (uso interno del configurador conjunto).\n'; else printf 'Se generará o actualizará el mapa HTML local desde las rutas del proyecto, sin llamadas a modelos.\n'; fi
  if (( UPDATE_SKILLS )); then
    printf 'Las Skills existentes distintas se actualizarían con backup previo.\n'
  else
    printf 'Las Skills existentes distintas se conservarán y la versión entrante se dejará en .agent-collab/incoming/.\n'
  fi
  if (( UPDATE_BRIDGE )); then
    printf 'El bridge instalado se actualizaría con backup previo.\n'
  else
    printf 'Un bridge existente distinto se conservará y la versión entrante se dejará en .agent-collab/incoming/.\n'
  fi
  if (( UPDATE_TOOLS )); then
    printf 'Los helpers preflight/design-check se actualizarían con backup previo.\n'
  else
    printf 'Los helpers existentes se conservarán salvo que falten.\n'
  fi
  exit 0
fi

mkdir -p "$TARGET"
TARGET="$(cd -- "$TARGET" && pwd)"

assert_no_symlink_parents() {
  local dst="$1" parent
  parent="$(dirname -- "$dst")"
  while [[ "$parent" != "$TARGET" && "$parent" == "$TARGET"/* ]]; do
    [[ ! -L "$parent" ]] || { echo "ERROR: refusing symlink parent: $parent" >&2; exit 1; }
    parent="$(dirname -- "$parent")"
  done
}

copy_if_missing() {
  local src="$1" dst="$2" rel
  rel="${dst#"$TARGET"/}"
  assert_no_symlink_parents "$dst"
  mkdir -p "$(dirname -- "$dst")"
  if [[ -L "$dst" ]]; then
    printf '[PRESERVED] %s (symlink; refusing to follow it)\n' "$rel"
  elif [[ ! -e "$dst" ]]; then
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
    candidate="${base%.*}-$n.${base##*.}"
    ((n += 1))
  done
  printf '%s' "$candidate"
}

install_skill() {
  local relative destination backup incoming agent
  relative="$1"
  destination="$TARGET/$relative"
  assert_no_symlink_parents "$destination"
  case "$relative" in
    .claude/*) agent="claude" ;;
    .agents/*) agent="codex" ;;
    *) agent="agent" ;;
  esac
  mkdir -p "$(dirname -- "$destination")"

  if [[ ! -e "$destination" && ! -L "$destination" ]]; then
    cp "$CANONICAL" "$destination"
    printf '[INSTALLED] %s\n' "$relative"
    return
  fi

  if [[ ! -L "$destination" ]] && cmp -s "$CANONICAL" "$destination"; then
    printf '[UNCHANGED] %s\n' "$relative"
    return
  fi

  if (( UPDATE_SKILLS )); then
    mkdir -p "$TARGET/.agent-collab/backups"
    backup="$(unique_path "$TARGET/.agent-collab/backups/SKILL-$agent-$(date '+%Y%m%d-%H%M%S').md")"
    cp "$destination" "$backup"
    cp "$CANONICAL" "$destination"
    printf '[UPDATED] %s (backup: %s)\n' "$relative" "${backup#"$TARGET"/}"
  else
    mkdir -p "$TARGET/.agent-collab/incoming"
    incoming="$(unique_path "$TARGET/.agent-collab/incoming/SKILL-v4.4-$agent.md")"
    cp "$CANONICAL" "$incoming"
    printf '[STAGED] %s differs; existing copy preserved; incoming: %s\n' \
      "$relative" "${incoming#"$TARGET"/}"
  fi
}

install_managed_text() {
  local source="$1" relative="$2" group="$3" destination backup incoming base ext
  destination="$TARGET/$relative"
  assert_no_symlink_parents "$destination"
  mkdir -p "$(dirname -- "$destination")"
  if [[ ! -e "$destination" && ! -L "$destination" ]]; then
    cp "$source" "$destination"
    printf '[INSTALLED] %s\n' "$relative"
  elif [[ ! -L "$destination" ]] && cmp -s "$source" "$destination"; then
    printf '[UNCHANGED] %s\n' "$relative"
  elif (( UPDATE_SKILLS )) && [[ ! -L "$destination" ]]; then
    mkdir -p "$TARGET/.agent-collab/backups"
    base="${relative##*/}"; ext="${base##*.}"
    backup="$(unique_path "$TARGET/.agent-collab/backups/$group-${base%.*}-$(date '+%Y%m%d-%H%M%S').$ext")"
    cp "$destination" "$backup"
    cp "$source" "$destination"
    printf '[UPDATED] %s (backup: %s)\n' "$relative" "${backup#"$TARGET"/}"
  else
    mkdir -p "$TARGET/.agent-collab/incoming"
    incoming="$(unique_path "$TARGET/.agent-collab/incoming/$group-${relative//\//-}")"
    cp "$source" "$incoming"
    printf '[STAGED] %s differs; existing copy preserved; incoming: %s\n' "$relative" "${incoming#"$TARGET"/}"
  fi
}

install_skill ".claude/skills/agent-collab/SKILL.md"
install_skill ".agents/skills/agent-collab/SKILL.md"
for source in "$PACKAGE_ROOT"/skills/agent-collab-*/SKILL.md; do
  skill_name="$(basename -- "$(dirname -- "$source")")"
  install_managed_text "$source" ".agents/skills/$skill_name/SKILL.md" "SKILL-$skill_name"
done
for source in "$PACKAGE_ROOT"/commands/claude/agent-collab/*.md; do
  command_name="${source##*/}"; command_name="${command_name%.md}"
  install_managed_text "$source" ".claude/commands/agent-collab/$command_name.md" "COMMAND-$command_name"
done

copy_if_missing "$PACKAGE_ROOT/CLAUDE.md" "$TARGET/CLAUDE.md"
copy_if_missing "$PACKAGE_ROOT/AGENTS.md" "$TARGET/AGENTS.md"

# Provide optional integration snippets without editing user-owned instruction files.
if [[ -e "$TARGET/CLAUDE.md" ]]; then
  copy_if_missing "$PACKAGE_ROOT/integrations/CLAUDE.md" "$TARGET/.agent-collab/integrations/CLAUDE.md"
fi
if [[ -e "$TARGET/AGENTS.md" ]]; then
  copy_if_missing "$PACKAGE_ROOT/integrations/AGENTS.md" "$TARGET/.agent-collab/integrations/AGENTS.md"
fi

for name in CHECKPOINT.md HANDOFF.md MAPA_CODIGO.md LEDGER.md README.md DESIGN.md CANAL.md REGISTRO.md; do
  copy_if_missing "$PACKAGE_ROOT/templates/state/$name" "$TARGET/.agent-collab/$name"
done

# Token policy is installed only when missing; a user's existing policy is never overwritten.
copy_if_missing "$PACKAGE_ROOT/templates/token-saver.conf" "$TARGET/.agent-collab/token-saver.conf"

# Install or stage the bridge separately; never overwrite a user-owned bridge by default.
BRIDGE_SOURCE="$PACKAGE_ROOT/scripts/bridge.sh"
BRIDGE_DEST="$TARGET/.agent-collab/bin/bridge.sh"
assert_no_symlink_parents "$BRIDGE_DEST"
mkdir -p "$(dirname -- "$BRIDGE_DEST")"
if [[ ! -e "$BRIDGE_DEST" && ! -L "$BRIDGE_DEST" ]]; then
  cp "$BRIDGE_SOURCE" "$BRIDGE_DEST"
  chmod +x "$BRIDGE_DEST"
  printf '[INSTALLED] .agent-collab/bin/bridge.sh\n'
elif [[ ! -L "$BRIDGE_DEST" ]] && cmp -s "$BRIDGE_SOURCE" "$BRIDGE_DEST"; then
  chmod +x "$BRIDGE_DEST"
  printf '[UNCHANGED] .agent-collab/bin/bridge.sh\n'
elif (( UPDATE_BRIDGE )) && [[ ! -L "$BRIDGE_DEST" ]]; then
  mkdir -p "$TARGET/.agent-collab/backups"
  BRIDGE_BACKUP="$(unique_path "$TARGET/.agent-collab/backups/bridge-$(date '+%Y%m%d-%H%M%S').sh")"
  cp "$BRIDGE_DEST" "$BRIDGE_BACKUP"
  cp "$BRIDGE_SOURCE" "$BRIDGE_DEST"
  chmod +x "$BRIDGE_DEST"
  printf '[UPDATED] .agent-collab/bin/bridge.sh (backup: %s)\n' "${BRIDGE_BACKUP#"$TARGET"/}"
else
  mkdir -p "$TARGET/.agent-collab/incoming"
  BRIDGE_INCOMING="$(unique_path "$TARGET/.agent-collab/incoming/bridge-v4.4.sh")"
  cp "$BRIDGE_SOURCE" "$BRIDGE_INCOMING"
  chmod +x "$BRIDGE_INCOMING"
  printf '[STAGED] existing bridge preserved; incoming: %s\n' "${BRIDGE_INCOMING#"$TARGET"/}"
fi

# Install/update discovery and design gate helpers. Existing copies need explicit --update-tools.
for TOOL in validate.sh preflight.sh design-check.sh project-map.sh configure-project.sh path-utils.sh ask-claude.sh ac.sh; do
  TOOL_SOURCE="$PACKAGE_ROOT/scripts/$TOOL"
  TOOL_DEST="$TARGET/.agent-collab/bin/$TOOL"
  assert_no_symlink_parents "$TOOL_DEST"
  if [[ ! -e "$TOOL_DEST" && ! -L "$TOOL_DEST" ]]; then
    cp "$TOOL_SOURCE" "$TOOL_DEST"
    chmod +x "$TOOL_DEST"
    printf '[INSTALLED] .agent-collab/bin/%s\n' "$TOOL"
  elif [[ ! -L "$TOOL_DEST" ]] && cmp -s "$TOOL_SOURCE" "$TOOL_DEST"; then
    chmod +x "$TOOL_DEST"
    printf '[UNCHANGED] .agent-collab/bin/%s\n' "$TOOL"
  elif (( UPDATE_TOOLS )) && [[ ! -L "$TOOL_DEST" ]]; then
    mkdir -p "$TARGET/.agent-collab/backups"
    TOOL_BACKUP="$(unique_path "$TARGET/.agent-collab/backups/$TOOL-$(date '+%Y%m%d-%H%M%S').bak")"
    cp "$TOOL_DEST" "$TOOL_BACKUP"
    cp "$TOOL_SOURCE" "$TOOL_DEST"
    chmod +x "$TOOL_DEST"
    printf '[UPDATED] .agent-collab/bin/%s (backup: %s)\n' "$TOOL" "${TOOL_BACKUP#"$TARGET"/}"
  else
    printf '[PRESERVED] .agent-collab/bin/%s (use --update-tools to replace)\n' "$TOOL"
  fi
done

if (( ! SKIP_PROJECT_MAP )); then
  MAP_OUTPUT="$TARGET/.agent-collab/PROJECT_MAP.html"
  if [[ -L "$MAP_OUTPUT" ]]; then
    printf '[PRESERVED] .agent-collab/PROJECT_MAP.html (symlink; refusing to follow it)\n'
  elif bash "$PACKAGE_ROOT/scripts/project-map.sh" --dir "$TARGET" --output "$MAP_OUTPUT"; then
    printf '[REFRESHED] .agent-collab/PROJECT_MAP.html\n'
  else
    echo 'ERROR: local project map generation failed; installation files were retained' >&2
    exit 1
  fi
fi

printf '\nAgent-Collab v4.4 instalado/preparado en: %s\n' "$TARGET"
printf 'Preflight: bash .agent-collab/bin/preflight.sh --dir "%s"\n' "$TARGET"
printf 'Mapa interactivo: .agent-collab/PROJECT_MAP.html (regenera con .agent-collab/bin/project-map.sh)\n'
printf 'Configuración + revisión Claude: bash scripts/configure-project.sh --target "%s"\n' "$TARGET"
printf 'Design gate: bash .agent-collab/bin/design-check.sh --file .agent-collab/DESIGN.md\n'
printf 'Bridge: bash .agent-collab/bin/bridge.sh --to codex|claude --role audit\n'
printf 'Router: bash .agent-collab/bin/ac.sh --to codex|claude audit|research|plan|test|implement|review|continue|map|status\n'
printf 'Nota: revisa e integra los fragmentos de .agent-collab/integrations/ si ya tenías instrucciones propias.\n'
