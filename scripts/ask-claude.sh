#!/usr/bin/env bash
# Codex -> Claude: envia un mensaje a Claude Code y guarda su respuesta.
# Es una capa fina sobre bridge.sh (que ya aplica ECO, solo lectura y limites).
set -Eeuo pipefail

usage() {
  cat <<'EOF'
Uso: bash ask-claude.sh [--role plan|audit] [--token-mode ECO|BALANCED|UNLOCKED]
                        [--dir PROYECTO] (--message TEXTO | --file ARCHIVO | < stdin)

Escribe .agent-collab/FROM_CODEX-<sello>.md, despacha a Claude en solo lectura
y deja la respuesta en .agent-collab/CLAUDE_REPLY-<sello>.md (tambien en stdout).
Codigos de salida: los de bridge.sh (3 = claude no instalado, 4 = sin sesion).
EOF
}
fail() { printf '[ask-claude] ERROR: %s\n' "$*" >&2; exit 1; }

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"
BRIDGE="$SCRIPT_DIR/bridge.sh"
if [[ "$(basename "$SCRIPT_DIR")" == bin && "$(basename "$(dirname "$SCRIPT_DIR")")" == .agent-collab ]]; then
  PROJECT="$(cd -- "$SCRIPT_DIR/../.." && pwd -P)"
else
  PROJECT="$PWD"
fi
ROLE=plan; TOKEN_MODE=""; MESSAGE=""; FILE=""
while (($#)); do
  case "$1" in
    --role) ROLE="${2:-}"; shift 2 ;;
    --token-mode) TOKEN_MODE="${2:-}"; shift 2 ;;
    --dir) PROJECT="${2:-}"; shift 2 ;;
    --message) MESSAGE="${2:-}"; shift 2 ;;
    --file) FILE="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; fail "argumento desconocido: $1" ;;
  esac
done
PROJECT="$(agent_collab_normalize_path "$PROJECT")"
PROJECT="$(cd -- "$PROJECT" && pwd -P)"
if [[ -n "$FILE" ]]; then FILE="$(agent_collab_normalize_path "$FILE")"; fi
[[ "$ROLE" == plan || "$ROLE" == audit ]] || fail "--role solo admite plan o audit (Claude responde en solo lectura)"
[[ -f "$BRIDGE" ]] || fail "no encuentro bridge.sh junto a este script"
COLLAB="$PROJECT/.agent-collab"
[[ -d "$COLLAB" && ! -L "$COLLAB" ]] || fail "falta $COLLAB (instala Agent-Collab en el proyecto)"

if [[ -n "$FILE" ]]; then
  [[ -f "$FILE" ]] || fail "no existe --file: $FILE"
  MESSAGE="$(cat -- "$FILE")"
elif [[ -z "$MESSAGE" && ! -t 0 ]]; then
  MESSAGE="$(cat)"
fi
[[ -n "${MESSAGE//[[:space:]]/}" ]] || fail "mensaje vacio"

STAMP="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
TASK_ID="AC-CONSULTA-$STAMP"
HANDOFF_NAME="FROM_CODEX-$STAMP.md"
REPLY="$COLLAB/CLAUDE_REPLY-$STAMP.md"
cat > "$COLLAB/$HANDOFF_NAME" <<EOF
# Mensaje de Codex para Claude

ID de consulta: $TASK_ID
Este ID identifica la tarea completa; Codex lo reutilizará en la orden y el cierre.
Devuelve ese mismo ID en la primera línea con este formato exacto:
ID: $TASK_ID | ESTADO: RESPUESTA
Si no puedes responder, usa: ID: $TASK_ID | ESTADO: BLOQUEADO

Eres Claude Code. Quien te escribe es Codex, la otra IA del proyecto. Respondele a el
directamente, de forma concreta y en maximo 200 palabras. Trabajas en solo lectura:
no edites archivos ni ejecutes cambios. Separa hechos, inferencias y supuestos, y no
des la razon por defecto. Si necesitas algo mas de Codex, pidelo como pregunta puntual.

## Mensaje de Codex

$MESSAGE
EOF

args=(--to claude --dir "$PROJECT" --role "$ROLE" --mode QUICK --omit-design --handoff-name "$HANDOFF_NAME")
[[ -z "$TOKEN_MODE" ]] || args+=(--token-mode "$TOKEN_MODE")
set +e
bash "$BRIDGE" "${args[@]}" 2>&1 | tee "$REPLY"
rc=${PIPESTATUS[0]}
set -e
printf '\n[ask-claude] respuesta guardada en %s (salida %s)\n' "$REPLY" "$rc" >&2
exit "$rc"
