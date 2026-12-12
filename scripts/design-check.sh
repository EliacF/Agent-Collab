#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"

FILE=".agent-collab/DESIGN.md"
MODE="STANDARD"
usage() {
  cat <<'USAGE'
Agent-Collab design gate

Usage:
  bash scripts/design-check.sh [--file FILE] [--mode STANDARD|HIGH-RISK]

Checks that a design brief contains problem, evidence, flows, acceptance,
architecture, backend, API, UI rationale, tests, risks, phases and READY status.
USAGE
}
fail() { printf '[design-check] FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf '[design-check] OK: %s\n' "$*"; }

while (($#)); do
  case "$1" in
    --file) (($# >= 2)) || fail '--file requires a path'; FILE="$2"; shift 2 ;;
    --mode) (($# >= 2)) || fail '--mode requires a value'; MODE="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "unknown argument: $1" ;;
  esac
done
FILE="$(agent_collab_normalize_path "$FILE")"
case "$MODE" in STANDARD|HIGH-RISK) ;; *) fail "mode must be STANDARD or HIGH-RISK" ;; esac
[[ -f "$FILE" && ! -L "$FILE" ]] || fail "design file missing, not regular, or symlink: $FILE"

required=(
  '## Problema y resultado'
  '## Evidencia del estado actual'
  '## Usuarios y flujos'
  '## Criterios de aceptación'
  '## Arquitectura y límites'
  '## Backend'
  '## API y contratos'
  '## Frontend e interfaz'
  '## Plan Test-First'
  '## Riesgos y supuestos'
  '## Fases de implementación'
  '## Decisión y estado'
)

extract_section() {
  local heading="$1"
  awk -v heading="$heading" '
    $0 == heading { found=1; next }
    /^## / && found { exit }
    found { print }
  ' "$FILE"
}

for heading in "${required[@]}"; do
  grep -Fqx "$heading" "$FILE" || fail "missing section: $heading"
  body="$(extract_section "$heading" | sed '/^[[:space:]]*$/d')"
  [[ ${#body} -ge 18 ]] || fail "section is empty or too short: $heading"
  if printf '%s\n' "$body" | grep -Eiq '\[(completar|por definir|pendiente|rellenar)[^]]*\]|PENDIENTE DE COMPLETAR'; then
    fail "unresolved placeholder in section: $heading"
  fi
  # Keep English TODO/TBD checks case-sensitive: Spanish prose often says "todo".
  if printf '%s\n' "$body" | grep -Eq '\b(TODO|TBD)\b'; then
    fail "unresolved placeholder in section: $heading"
  fi
  pass "section completed: ${heading#\#\# }"
done

decision_body="$(extract_section '## Decisión y estado')"
printf '%s\n' "$decision_body" | grep -Eiq 'Estado:\*{0,2}[[:space:]]*READY\b' || fail 'design status must be Estado: READY in the decision section before test/implementation dispatch'
pass 'design status is READY'

if [[ "$MODE" == "HIGH-RISK" ]]; then
  printf '%s\n' "$decision_body" | grep -Eiq 'Revisi[oó]n independiente:[[:space:]]*[^,]+,[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2},[[:space:]]*READY\b' \
    || fail 'HIGH-RISK design requires an independent READY review record: Revisión independiente: agente, YYYY-MM-DD, READY'
  pass 'HIGH-RISK independent READY review recorded'
fi

# A missing UI/API is allowed only when the design documents why it is not applicable.
ui_body="$(extract_section '## Frontend e interfaz')"
if printf '%s' "$ui_body" | grep -Eiq 'No aplica|No se requiere UI|sin interfaz'; then
  printf '%s' "$ui_body" | grep -Eiq 'porque|motivo|raz[oó]n|debido a|servicio API|proceso en segundo plano|integraci[oó]n' || fail 'UI marked not applicable without a reason'
fi
api_body="$(extract_section '## API y contratos')"
if printf '%s' "$api_body" | grep -Eiq 'No aplica|sin API|no expone API'; then
  printf '%s' "$api_body" | grep -Eiq 'porque|motivo|raz[oó]n|debido a|interno|sin comunicaci[oó]n entre m[oó]dulos' || fail 'API marked not applicable without a reason'
fi
pass 'frontend/API applicability is explicit'
printf '[design-check] DESIGN READY — %s\n' "$FILE"
