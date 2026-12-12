#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PROJECT="$TMP/project"
MOCK_BIN="$TMP/bin"
mkdir -p "$PROJECT/.agent-collab" "$MOCK_BIN"
printf '# Temporary design\n' > "$PROJECT/.agent-collab/DESIGN.md"
printf '# Handoff\n' > "$PROJECT/.agent-collab/HANDOFF.md"

pass() { printf '[PASS] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; exit 1; }

for file in "$ROOT/skills/agent-collab/SKILL.md" "$ROOT/.claude/skills/agent-collab/SKILL.md" "$ROOT/.agents/skills/agent-collab/SKILL.md"; do
  grep -Fq 'consulta cruzada antes de la primera respuesta sustantiva' "$file" || fail "pre-response peer consultation missing: $file"
  grep -Fq 'máximo una consulta previa' "$file" || fail "single consultation bound missing: $file"
  grep -Fq 'Claude implementa' "$file" || fail "implementation role missing: $file"
  grep -Fq 'Codex investiga y diseña' "$file" && grep -Fq 'las ejecuta' "$file" || fail "research/test owner missing: $file"
  grep -Fq 'Evaluación de ambos' "$file" && grep -Fq 'autoevaluación breve' "$file" || fail "both-agent evaluation requirement missing: $file"
done
pass 'canonical and installed Skills define the same bounded cross-agent workflow'

grep -Fq 'consulta cruzada' "$ROOT/templates/state/CANAL.md" || fail 'fresh-install channel template lacks the cross-agent protocol'
grep -Fq 'no envía notificaciones' "$ROOT/templates/state/CANAL.md" || fail 'channel template must disclose that it does not wake sessions'
pass 'channel template distinguishes messaging from passive logging'

cat > "$MOCK_BIN/claude" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == auth && "${2:-}" == status ]]; then
  printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'
  exit 0
fi
cat > "$MOCK_HANDOFF_PROMPT"
task_id="$(sed -n 's/^ID de consulta: //p' "$MOCK_HANDOFF_PROMPT")"
printf 'ID: %s | ESTADO: RESPUESTA\nClaude mock response\n' "$task_id"
MOCK
chmod +x "$MOCK_BIN/claude"

MOCK_HANDOFF_PROMPT="$TMP/prompt.md" PATH="$MOCK_BIN:$PATH" \
  bash "$ROOT/scripts/ask-claude.sh" --dir "$PROJECT" --message 'Revisa el diseño y señala el riesgo mayor.' > "$TMP/reply.md"
grep -Eq '^ID de consulta: AC-CONSULTA-[0-9]{8}T[0-9]{6}Z-[0-9]+$' "$TMP/prompt.md" || fail 'Codex→Claude handoff has no stable correlation ID'
grep -Fq 'Codex lo reutilizará en la orden y el cierre' "$TMP/prompt.md" || fail 'correlation ID is not defined as the task ID for follow-up phases'
grep -Fq 'Devuelve ese mismo ID en la primera línea' "$TMP/prompt.md" || fail 'Claude is not instructed to acknowledge the correlation ID'
grep -Eq '^ID: AC-CONSULTA-[0-9]{8}T[0-9]{6}Z-[0-9]+ \| ESTADO: RESPUESTA|BLOQUEADO$' "$TMP/prompt.md" || fail 'handoff acknowledgement format is missing'
task_id="$(sed -n 's/^ID de consulta: //p' "$TMP/prompt.md")"
grep -Fq "ID: $task_id | ESTADO: RESPUESTA" "$TMP/reply.md" || fail 'reply did not echo the correlation ID'
grep -Fq 'Claude mock response' "$TMP/reply.md" || fail 'reply was not returned to the caller'
pass 'Codex→Claude request and reply carry a bounded correlation contract'

cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$ROOT/.claude/skills/agent-collab/SKILL.md" || fail 'Claude Skill is out of sync'
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$ROOT/.agents/skills/agent-collab/SKILL.md" || fail 'Codex Skill is out of sync'
pass 'canonical and installed Skill copies are byte-identical'

printf '\nAgent-Collab coordination tests passed.\n'
