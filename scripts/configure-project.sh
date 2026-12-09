#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Configure an Agent-Collab project and create a jointly reviewed local map.

Usage:
  bash scripts/configure-project.sh --target PROJECT

Installs missing Agent-Collab files, generates an offline project map, then
asks Claude Code for one ECO, read-only review. If Claude is unavailable, the
map remains available and the review status is recorded as pending.
USAGE
}
fail() { printf '[configure-project] ERROR: %s\n' "$*" >&2; exit 2; }

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if [[ "$(basename -- "$SCRIPT_DIR")" == bin && "$(basename -- "$(dirname -- "$SCRIPT_DIR")")" == .agent-collab ]]; then
  TARGET="$(cd -- "$SCRIPT_DIR/../.." && pwd -P)"
  PACKAGE_ROOT=""
else
  PACKAGE_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
  TARGET="$PWD"
fi
while (($#)); do
  case "$1" in
    --target) (($# >= 2)) || fail '--target requires a path'; TARGET="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "unknown argument: $1" ;;
  esac
done
[[ -d "$TARGET" || -n "$PACKAGE_ROOT" ]] || fail "project directory not found: $TARGET"

if [[ -n "$PACKAGE_ROOT" ]]; then
  bash "$PACKAGE_ROOT/scripts/install.sh" --target "$TARGET" --skip-project-map
fi
TARGET="$(cd -- "$TARGET" && pwd -P)"
COLLAB="$TARGET/.agent-collab"
MAP="$COLLAB/PROJECT_MAP.html"
BRIDGE="$COLLAB/bin/bridge.sh"
GENERATOR="$COLLAB/bin/project-map.sh"
[[ -d "$COLLAB" && ! -L "$COLLAB" ]] || fail 'Agent-Collab is not installed safely in the target'
[[ -x "$BRIDGE" && -f "$GENERATOR" ]] || fail 'bridge or project-map helper is missing'

STAMP="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
HANDOFF_NAME="MAP_REVIEW_HANDOFF-$STAMP.md"
REPORT="$COLLAB/MAP_REVIEW_RESULT-$STAMP.md"
HANDOFF="$COLLAB/$HANDOFF_NAME"
[[ ! -e "$HANDOFF" && ! -L "$HANDOFF" && ! -e "$REPORT" && ! -L "$REPORT" ]] || fail 'generated review path already exists'
cat > "$HANDOFF" <<'HANDOFF'
# Revisión conjunta del mapa del proyecto

## Rol: revisión independiente de arquitectura (solo lectura)

Codex generó `.agent-collab/PROJECT_MAP.html` desde las rutas existentes y referencias literales encontradas. Revisa si el mapa representa fielmente el repositorio y señala conexiones omitidas o rutas dudosas solo con evidencia. No inventes relaciones ni llames defectuoso a un módulo por carecer de referencias literales. Distingue defectos demostrados, limitaciones del análisis estático e hipótesis; no abras secretos ni hagas cambios. Mantén la respuesta concisa (máximo 200 palabras) y cita rutas/líneas concretas.
HANDOFF
[[ -s "$HANDOFF" ]] || fail "generated review handoff is empty: $HANDOFF"

review_status=0
bash "$BRIDGE" --dir "$TARGET" --to claude --role plan --mode QUICK --token-mode ECO --round 1 --handoff-name "$HANDOFF_NAME" --omit-design > "$REPORT" 2>&1 || review_status=$?
if (( review_status == 0 )); then
  printf '[configure-project] Claude review completed: %s\n' "${REPORT#"$TARGET"/}"
else
  printf '[configure-project] local map is ready; Claude review pending (bridge exit %s). Details: %s\n' "$review_status" "${REPORT#"$TARGET"/}" >&2
  if (( review_status == 1 || review_status == 2 || review_status == 5 || review_status == 6 )); then
    cat "$REPORT" >&2
  fi
  if (( review_status == 1 || review_status == 2 || review_status == 5 || review_status == 6 )); then
    # A local setup error is distinct from an unavailable CLI or session.
    exit "$review_status"
  fi
fi

bash "$GENERATOR" --dir "$TARGET" --output "$MAP" --review-report "$REPORT"
printf '[configure-project] interactive diagram: %s\n' "$MAP"
if (( review_status != 0 )); then
  exit "$review_status"
fi
