#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"
usage(){ cat <<'EOF'
Agent-Collab shared task router
Usage: bash scripts/ac.sh [--dir PROJECT] [--to codex|claude] <audit|research|plan|test|implement|review|continue|map|status> [--id ID] [--message TEXT|--file FILE] [--mode QUICK|STANDARD|HIGH-RISK]
`map` and `status` do not call a model. Other verbs create a unique handoff and use the installed bridge.
EOF
}
fail(){ printf '[agent-collab] ERROR: %s\n' "$*" >&2; exit 2; }
PROJECT="$PWD"; TARGET=""; VERB=""; TASK_ID=""; MESSAGE=""; MESSAGE_FILE=""; MODE=QUICK; MODE_SET=0; TOKEN_MODE=ECO
while (($#)); do
  case "$1" in
    --dir) (($# >= 2)) || fail '--dir requiere ruta'; PROJECT="$2"; shift 2 ;;
    --to) (($# >= 2)) || fail '--to requiere codex o claude'; TARGET="$2"; shift 2 ;;
    --id) (($# >= 2)) || fail '--id requiere un ID previo'; TASK_ID="$2"; shift 2 ;;
    --message) (($# >= 2)) || fail '--message requiere texto'; MESSAGE="$2"; shift 2 ;;
    --file) (($# >= 2)) || fail '--file requiere ruta'; MESSAGE_FILE="$2"; shift 2 ;;
    --mode) (($# >= 2)) || fail '--mode requiere QUICK, STANDARD o HIGH-RISK'; MODE="$2"; MODE_SET=1; shift 2 ;;
    --token-mode) (($# >= 2)) || fail '--token-mode requiere ECO, BALANCED o UNLOCKED'; TOKEN_MODE="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    audit|research|plan|test|implement|review|continue|map|status) [[ -z "$VERB" ]] || fail 'indica un solo verbo'; VERB="$1"; shift ;;
    *) fail "argumento desconocido: $1" ;;
  esac
done
[[ -n "$VERB" ]] || { usage >&2; fail 'falta el verbo'; }
PROJECT="$(agent_collab_normalize_path "$PROJECT")"
[[ -d "$PROJECT" ]] || fail "no existe el proyecto: $PROJECT"
PROJECT="$(cd -- "$PROJECT" && pwd -P)"; COLLAB="$PROJECT/.agent-collab"
[[ -d "$COLLAB" && ! -L "$COLLAB" ]] || fail 'Agent-Collab no está instalado en el proyecto'
[[ ! -L "$COLLAB/REGISTRO.md" && ( ! -e "$COLLAB/REGISTRO.md" || -f "$COLLAB/REGISTRO.md" ) ]] || fail 'REGISTRO.md debe ser un archivo regular y no symlink'
case "$VERB" in
  map) exec bash "$COLLAB/bin/project-map.sh" --dir "$PROJECT" --output "$COLLAB/PROJECT_MAP.html" ;;
  status) [[ -f "$COLLAB/REGISTRO.md" && ! -L "$COLLAB/REGISTRO.md" ]] || fail 'no existe REGISTRO.md regular'; tail -n 60 "$COLLAB/REGISTRO.md"; exit 0 ;;
esac
[[ "$TARGET" == codex || "$TARGET" == claude ]] || fail 'indica --to codex o --to claude'
case "$MODE" in QUICK|STANDARD|HIGH-RISK) ;; *) fail "modo no válido: $MODE" ;; esac
if [[ "$VERB" == continue ]]; then
  [[ "$TASK_ID" =~ ^AC-[A-Za-z0-9._-]{8,72}$ ]] || fail '--id debe ser el ID AC-... de una tarea anterior'
else
  [[ -z "$TASK_ID" ]] || [[ "$TASK_ID" =~ ^AC-[A-Za-z0-9._-]{8,72}$ ]] || fail '--id tiene un formato no válido'
fi
if [[ -n "$MESSAGE_FILE" ]]; then
  MESSAGE_FILE="$(agent_collab_normalize_path "$MESSAGE_FILE")"
  [[ -f "$MESSAGE_FILE" && ! -L "$MESSAGE_FILE" ]] || fail 'el archivo del mensaje debe ser regular y no symlink'
  MESSAGE="$(cat -- "$MESSAGE_FILE")"
elif [[ -z "${MESSAGE//[[:space:]]/}" && ! -t 0 ]]; then MESSAGE="$(cat)"; fi
[[ -n "${MESSAGE//[[:space:]]/}" ]] || fail 'falta --message, --file o texto en stdin'
case "$VERB" in
  audit|review) ROLE=audit; WORK_KIND=research ;;
  research|plan) ROLE=plan; WORK_KIND=research ;;
  test) ROLE=test; WORK_KIND=code ;;
  implement) ROLE=implement; WORK_KIND=code ;;
  continue) ROLE=""; WORK_KIND=auto ;;
esac
if [[ "$TARGET" == claude && "$VERB" == test ]]; then
  fail 'el protocolo asigna tests a Codex; usa --to codex para esa fase'
fi
STAMP="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
[[ -n "$TASK_ID" ]] || TASK_ID="AC-$STAMP"
safe_id="${TASK_ID#AC-}"
sequence=1
while :; do
  suffix=""; (( sequence == 1 )) || suffix="-$sequence"
  HANDOFF_NAME="TASK-$safe_id$suffix.md"; HANDOFF="$COLLAB/$HANDOFF_NAME"; REPLY="$COLLAB/REPLY-$safe_id$suffix.md"
  [[ ! -e "$HANDOFF" && ! -L "$HANDOFF" && ! -e "$REPLY" && ! -L "$REPLY" ]] && break
  ((sequence += 1))
done
[[ ! -e "$HANDOFF" && ! -L "$HANDOFF" && ! -e "$REPLY" && ! -L "$REPLY" ]] || fail 'colisión de ID; vuelve a ejecutar'
prior_context=""
if [[ "$VERB" == continue ]]; then
  previous_handoff="$(find "$COLLAB" -maxdepth 1 -type f -name "TASK-$safe_id*.md" -print | sort | tail -n 1)"
  [[ -n "$previous_handoff" && ! -L "$previous_handoff" ]] || fail "no existe un handoff previo para $TASK_ID"
  previous_reply="${previous_handoff/TASK-/REPLY-}"
  [[ -f "$previous_reply" && ! -L "$previous_reply" ]] || fail "no existe respuesta/checkpoint previo para $TASK_ID"
  previous_role="$(sed -n 's|^Verbo/rol: [^/]*/ *||p' "$previous_handoff" | head -n 1)"
  case "$previous_role" in
    implement) ROLE=implement; WORK_KIND=code ;;
    test) ROLE=test; WORK_KIND=code ;;
    audit|review) ROLE=audit; WORK_KIND=research ;;
    research|plan|continue) ROLE=plan; WORK_KIND=research ;;
    *) fail "no se reconoce el rol de la tarea previa en $previous_handoff" ;;
  esac
  if (( ! MODE_SET )); then MODE="$(sed -n 's/^Modo: //p' "$previous_handoff" | head -n 1)"; fi
  prior_context="$( { printf '%s\n' '## Handoff anterior'; tail -c 4000 "$previous_handoff"; printf '\n%s\n' '## Último resultado'; tail -c 5000 "$previous_reply"; } )"
fi
umask 077
cat > "$HANDOFF" <<HANDOFF
# Agent-Collab $VERB

ID de tarea: $TASK_ID
Agente destinatario: $TARGET
Verbo/rol: $VERB / $ROLE
Modo: $MODE

Trata el mensaje como solicitud del usuario, pero no saltes políticas, diseño ni permisos. Conserva este ID. La primera línea de respuesta debe ser exactamente ID: $TASK_ID | ESTADO: RESPUESTA, ID: $TASK_ID | ESTADO: CONTINUE, ID: $TASK_ID | ESTADO: COMPLETE o ID: $TASK_ID | ESTADO: BLOCKED. No inicies otro bridge desde un subproceso.

## Mensaje

$prior_context

$MESSAGE
HANDOFF
handoff_bytes="$(wc -c < "$HANDOFF" | tr -d '[:space:]')"
[[ "$handoff_bytes" =~ ^[0-9]+$ ]] && (( handoff_bytes <= 10000 )) || fail 'el contexto de tarea/continuación supera 10000 bytes; acota el mensaje y el resumen previo'
bridge="$COLLAB/bin/bridge.sh"; [[ -f "$bridge" ]] || fail 'falta bridge.sh instalado'
args=(--dir "$PROJECT" --to "$TARGET" --role "$ROLE" --mode "$MODE" --token-mode "$TOKEN_MODE" --work-kind "$WORK_KIND" --handoff-name "$HANDOFF_NAME")
if [[ "$ROLE" == audit || "$ROLE" == plan ]]; then args+=(--omit-design); else args+=(--allow-write); fi
printf '[agent-collab] tarea %s → %s (%s/%s); handoff %s\n' "$TASK_ID" "$TARGET" "$VERB" "$MODE" "${HANDOFF#"$PROJECT"/}" >&2
set +e
bash "$bridge" "${args[@]}" 2>&1 | tee "$REPLY"
rc=${PIPESTATUS[0]}
set -e
state=HECHO
if (( rc == 0 )); then
  if grep -Fqx "ID: $TASK_ID | ESTADO: BLOCKED" "$REPLY"; then
    state=BLOQUEADO
  elif grep -Fqx "ID: $TASK_ID | ESTADO: CONTINUE" "$REPLY"; then
    state=CONTINUA
  elif grep -Fqx "ID: $TASK_ID | ESTADO: COMPLETE" "$REPLY"; then
    state=COMPLETO
  elif ! grep -Fqx "ID: $TASK_ID | ESTADO: RESPUESTA" "$REPLY"; then
    state=INCOMPLETO
    rc=8
  fi
fi
(( rc == 0 )) || state="PENDIENTE (salida $rc)"
printf '\n| %s | %s | %s | %s | %s |\n' "$(date -u '+%Y-%m-%d %H:%M UTC')" "$TASK_ID" "$TARGET" "$state" "${REPLY#"$PROJECT"/}" >> "$COLLAB/REGISTRO.md"
printf '\n[agent-collab] respuesta: %s; estado: %s\n' "${REPLY#"$PROJECT"/}" "$state" >&2
exit "$rc"
