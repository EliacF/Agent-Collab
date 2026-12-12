#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Configure an Agent-Collab project and create a jointly reviewed local map.

Usage:
  bash scripts/configure-project.sh --target PROJECT

Installs missing Agent-Collab files, generates an offline project map, then
asks Claude Code for one Haiku/low, BALANCED, read-only review (one round).
If Claude is unavailable, the map remains available and review stays pending.
Exit 8 means the CLI exited successfully but did not return a complete review marker and file citation.
USAGE
}
fail() { printf '[configure-project] ERROR: %s\n' "$*" >&2; exit 2; }

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"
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
TARGET="$(agent_collab_normalize_path "$TARGET")"
[[ -d "$TARGET" || -n "$PACKAGE_ROOT" ]] || fail "project directory not found: $TARGET"

if [[ -n "$PACKAGE_ROOT" ]]; then
  bash "$PACKAGE_ROOT/scripts/install.sh" --target "$TARGET" --skip-project-map
fi
TARGET="$(cd -- "$TARGET" && pwd -P)"
COLLAB="$TARGET/.agent-collab"
MAP="$COLLAB/PROJECT_MAP.html"
if [[ -n "$PACKAGE_ROOT" ]]; then
  # When launched from the package, use its current helpers for this run.
  # install.sh intentionally preserves older project-owned copies by default.
  BRIDGE="$PACKAGE_ROOT/scripts/bridge.sh"
  GENERATOR="$PACKAGE_ROOT/scripts/project-map.sh"
else
  BRIDGE="$COLLAB/bin/bridge.sh"
  GENERATOR="$COLLAB/bin/project-map.sh"
fi
[[ -d "$COLLAB" && ! -L "$COLLAB" ]] || fail 'Agent-Collab is not installed safely in the target'
[[ -f "$BRIDGE" && -f "$GENERATOR" ]] || fail 'bridge or project-map helper is missing'

STAMP="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
HANDOFF_NAME="MAP_REVIEW_HANDOFF-$STAMP.md"
REPORT="$COLLAB/MAP_REVIEW_RESULT-$STAMP.md"
HANDOFF="$COLLAB/$HANDOFF_NAME"
[[ ! -e "$HANDOFF" && ! -L "$HANDOFF" && ! -e "$REPORT" && ! -L "$REPORT" ]] || fail 'generated review path already exists'
cat > "$HANDOFF" <<'HANDOFF'
# Revisión conjunta de la generación interactiva del mapa

## Rol: revisión independiente de arquitectura (solo lectura)

Codex generó `.agent-collab/PROJECT_MAP.html` desde las rutas existentes. Revisa solo la generación y revisión colaborativa del HTML; no audites todos los módulos ni las 100 relaciones. Comprueba con evidencia que al ejecutar desde el paquete se usan sus helpers actuales aunque el proyecto conserve un bridge antiguo, que el HTML se crea antes de llamar a Claude, que es offline e interactivo (filtro/selección), y que una revisión incompleta no se adjunta como aprobada. Lee solo las partes pertinentes de `scripts/configure-project.sh` y `scripts/project-map.sh`. No edites nada. Responde en español, máximo 100 palabras y cita ruta/línea.

Formato obligatorio de respuesta: incluye la línea exacta `AC-MAP-REVIEW: COMPLETO` solo al terminar la revisión. Incluye también una línea `Evidencia: ruta/al/archivo:línea — motivo`. Si no puedes revisar el mapa o citar evidencia, responde `AC-MAP-REVIEW: INCOMPLETO` y explica el bloqueo. No intentes cerrar un modo de planificación ni llames herramientas de finalización.
HANDOFF
[[ -s "$HANDOFF" ]] || fail "generated review handoff is empty: $HANDOFF"

bash "$GENERATOR" --dir "$TARGET" --output "$MAP"

review_status=0
bash "$BRIDGE" --dir "$TARGET" --to claude --role plan --mode QUICK --token-mode BALANCED --max-rounds 1 --work-kind research --round 1 --handoff-name "$HANDOFF_NAME" --omit-design > "$REPORT" 2>&1 || review_status=$?
if (( review_status == 0 )) && grep -Fqx 'AC-MAP-REVIEW: COMPLETO' "$REPORT" && grep -Eq '^Evidencia: .+:[0-9]+' "$REPORT"; then
  printf '[configure-project] Claude review completed: %s\n' "${REPORT#"$TARGET"/}"
else
  if (( review_status == 0 )); then
    review_status=8
    printf '[configure-project] Claude CLI exited successfully but no incluyó el marcador de revisión y una cita de archivo/línea; revisión INCOMPLETA.\n' >&2
  fi
  printf '[configure-project] local map is ready; Claude review pending (bridge exit %s). Details: %s\n' "$review_status" "${REPORT#"$TARGET"/}" >&2
  if (( review_status == 1 || review_status == 2 || review_status == 5 || review_status == 6 || review_status == 8 )); then
    cat "$REPORT" >&2
  fi
  if (( review_status == 1 || review_status == 2 || review_status == 5 || review_status == 6 || review_status == 8 )); then
    # A local setup error is distinct from an unavailable CLI or session; the base map generated above remains.
    exit "$review_status"
  fi
fi

report_bytes="$(wc -c < "$REPORT" | tr -d '[:space:]')"
if (( review_status == 0 )) && [[ -f "$REPORT" && ! -L "$REPORT" && "$report_bytes" =~ ^[0-9]+$ ]] && (( report_bytes <= 12000 )); then
  bash "$GENERATOR" --dir "$TARGET" --output "$MAP" --review-report "$REPORT"
fi
printf '[configure-project] interactive diagram: %s\n' "$MAP"
if (( review_status != 0 )); then
  exit "$review_status"
fi
