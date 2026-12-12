#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PROJECT="$TMP/project"
mkdir -p "$PROJECT/.agent-collab"

cat > "$PROJECT/.agent-collab/DESIGN.md" <<'DESIGN'
# Design fixture

- **Estado:** READY

## Problema y resultado
La operación de preferencias pierde el valor por defecto ante una entrada vacía.

## Evidencia del estado actual
El test de preferencias reproduce el fallo y el handler actual no aplica normalización.

## Usuarios y flujos
Una persona actualiza sus preferencias y recibe confirmación o un error validado.

## Criterios de aceptación
La entrada vacía usa el valor por defecto y una entrada válida se conserva sin regresión.

## Arquitectura y límites
El cambio queda en el módulo de preferencias y no afecta a autenticación ni persistencia compartida.

## Backend
El servicio normaliza los datos antes de guardar y mantiene las reglas de dominio actuales.

## API y contratos
La respuesta conserva el esquema existente y documenta el campo normalizado; no cambia el contrato público.

## Frontend e interfaz
La pantalla de preferencias muestra el valor final y comunica errores de validación sin perder lo escrito.

## Plan Test-First
Primero se añade un test de regresión para vacío y otro para valor válido; después se ejecuta la suite focalizada.

## Riesgos y supuestos
El cambio no modifica datos históricos; se verifica con la prueba de compatibilidad existente.

## Fases de implementación
Primero tests, después normalización del servicio y finalmente integración de pantalla y verificación.

## Decisión y estado
Se elige una normalización dentro del servicio existente para evitar una nueva capa innecesaria.
- **Revisión independiente:** Claude, 2026-12-09, READY.
- **Estado:** READY
DESIGN

pass() { printf '[PASS] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; exit 1; }

bash "$ROOT/scripts/design-check.sh" --file "$PROJECT/.agent-collab/DESIGN.md" --mode STANDARD >/dev/null || fail 'valid design did not pass'
pass 'complete READY design accepted'
sed 's/Se elige una normalización/Se cubre todo el recorrido con una normalización/' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/spanish-todo.md"
bash "$ROOT/scripts/design-check.sh" --file "$TMP/spanish-todo.md" --mode STANDARD >/dev/null || fail 'Spanish prose containing "todo" was misread as a placeholder'
pass 'Spanish word todo is not treated as an unresolved TODO placeholder'

bash "$ROOT/scripts/design-check.sh" --file "$PROJECT/.agent-collab/DESIGN.md" --mode HIGH-RISK >/dev/null || fail 'HIGH-RISK design with independent READY review was rejected'
pass 'HIGH-RISK design requires and accepts a dated independent READY review'

sed 's/READY/DRAFT/g' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/draft.md"
if bash "$ROOT/scripts/design-check.sh" --file "$TMP/draft.md" >/dev/null 2>&1; then fail 'DRAFT design passed'; fi
pass 'DRAFT design blocked'

sed '/Revisión independiente:/d' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/high-risk-no-review.md"
if bash "$ROOT/scripts/design-check.sh" --file "$TMP/high-risk-no-review.md" --mode HIGH-RISK >/dev/null 2>&1; then fail 'HIGH-RISK design without independent review passed'; fi
pass 'HIGH-RISK design without independent review blocked'

sed '/## API y contratos/,$d' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/missing-section.md"
if bash "$ROOT/scripts/design-check.sh" --file "$TMP/missing-section.md" >/dev/null 2>&1; then fail 'design with missing sections passed'; fi
pass 'incomplete design blocked'

sed 's/La pantalla de preferencias muestra el valor final y comunica errores de validación sin perder lo escrito./No aplica./' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/no-ui-no-reason.md"
if bash "$ROOT/scripts/design-check.sh" --file "$TMP/no-ui-no-reason.md" >/dev/null 2>&1; then fail 'UI omitted without reason passed'; fi
pass 'frontend omission without rationale blocked'

sed 's/The preferences screen shows the normalized result and clear validation feedback./No aplica porque este es un servicio API-only sin usuario humano ni interfaz visual; lo consumen sistemas externos./' "$PROJECT/.agent-collab/DESIGN.md" > "$TMP/api-only.md"
bash "$ROOT/scripts/design-check.sh" --file "$TMP/api-only.md" >/dev/null || fail 'API-only design with explicit rationale was rejected'
pass 'frontend may be omitted with a documented API-only rationale'

mkdir -p "$PROJECT/src/frontend" "$PROJECT/src/backend" "$PROJECT/tests"
printf '%s\n' '{"dependencies":{"react":"18"}}' > "$PROJECT/package.json"
printf '%s\n' 'TOP_SECRET_DO_NOT_PRINT' > "$PROJECT/.env"
bash "$ROOT/scripts/preflight.sh" --dir "$PROJECT" --output "$TMP/preflight.md" >/dev/null 2>&1 || fail 'preflight failed'
grep -q 'Frontend signals' "$TMP/preflight.md" || fail 'preflight omitted frontend section'
grep -q 'Backend and API signals' "$TMP/preflight.md" || fail 'preflight omitted backend section'
grep -q 'package.json' "$TMP/preflight.md" || fail 'preflight omitted manifest'
if grep -q 'TOP_SECRET_DO_NOT_PRINT' "$TMP/preflight.md"; then fail 'preflight leaked .env content'; fi
pass 'read-only preflight detects stack markers without reading secrets'
ln -s "$PROJECT/.env" "$TMP/preflight-output-link"
if bash "$ROOT/scripts/preflight.sh" --dir "$PROJECT" --output "$TMP/preflight-output-link" >/dev/null 2>&1; then fail 'preflight accepted a symlink output path'; fi
grep -q 'TOP_SECRET_DO_NOT_PRINT' "$PROJECT/.env" || fail 'preflight symlink check modified target'
pass 'preflight refuses symlink output paths'

printf '\nAll Agent-Collab design/preflight tests passed.\n'
