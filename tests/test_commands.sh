#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"; trap 'rm -rf -- "$TMP"' EXIT
PROJECT="$TMP/project"; BIN="$TMP/bin"; mkdir -p "$PROJECT" "$BIN"
pass(){ printf '[PASS] %s\n' "$1"; }
fail(){ printf '[FAIL] %s\n' "$1" >&2; exit 1; }
bash "$ROOT/scripts/install.sh" --target "$PROJECT" >/dev/null
for name in audit ask-codex continue implement test; do
  [[ -s "$PROJECT/.claude/commands/agent-collab/$name.md" ]] || fail "Claude slash command missing: $name"
done
for name in audit research implement test continue map status; do
  [[ -s "$PROJECT/.agents/skills/agent-collab-$name/SKILL.md" ]] || fail "Codex workflow skill missing: $name"
done
[[ -x "$PROJECT/.agent-collab/bin/ac.sh" ]] || fail 'shared router missing or not executable'
pass 'fresh install exposes Claude slash commands and Codex task skills'

cat > "$BIN/claude" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == auth && "${2:-}" == status ]]; then printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'; exit 0; fi
printf '%s\n' "$*" >> "$MOCK_ARGS"
cat > "$MOCK_PROMPT"
task_id="$(sed -n 's/^ID de tarea: //p' "$MOCK_PROMPT" | head -n 1)"
reply_status="${MOCK_STATUS:-RESPUESTA}"
printf 'ID: %s | ESTADO: %s\nAuditoría simulada.\n' "$task_id" "$reply_status"
MOCK
chmod +x "$BIN/claude"
export MOCK_ARGS="$TMP/args" MOCK_PROMPT="$TMP/prompt"
: > "$MOCK_ARGS"
printf 'registro previo\n' >> "$PROJECT/.agent-collab/REGISTRO.md"
before="$(wc -c < "$MOCK_ARGS" 2>/dev/null || printf 0)"
status="$(bash "$PROJECT/.agent-collab/bin/ac.sh" --dir "$PROJECT" status)"
[[ "$status" == *'registro previo'* ]] || fail 'status did not read the register'
after="$(wc -c < "$MOCK_ARGS" 2>/dev/null || printf 0)"
[[ "$before" == "$after" ]] || fail 'status invoked a model'

PATH="$BIN:$PATH" bash "$PROJECT/.agent-collab/bin/ac.sh" --dir "$PROJECT" --to claude audit --message 'Revisa el contrato de prueba.' > "$TMP/reply.md"
grep -Fq 'Revisa el contrato de prueba.' "$MOCK_PROMPT" || fail 'router omitted the task message'
grep -Eq '^ID de tarea: AC-[0-9]{8}T[0-9]{6}Z-[0-9]+$' "$MOCK_PROMPT" || fail 'router omitted the stable task ID'
grep -Fq 'Auditoría simulada.' "$TMP/reply.md" || fail 'router did not return the model response'
grep -Fq '| HECHO |' "$PROJECT/.agent-collab/REGISTRO.md" || fail 'router did not append the completion event'
task_path="$(printf '%s\n' "$PROJECT/.agent-collab"/TASK-*.md | head -n 1)"
[[ -s "$task_path" ]] || fail 'unique handoff was not retained'
pass 'shared router creates correlated handoff, returns result and appends status'

task_id="$(sed -n 's/^ID de tarea: //p' "$PROJECT/.agent-collab"/TASK-*.md | head -n 1)"
: > "$MOCK_PROMPT"
PATH="$BIN:$PATH" bash "$PROJECT/.agent-collab/bin/ac.sh" --dir "$PROJECT" --to claude continue --id "$task_id" --message 'Continúa desde la revisión anterior y responde la duda abierta.' > "$TMP/continue.md"
grep -Fq "ID de tarea: $task_id" "$MOCK_PROMPT" || fail 'continuation changed the task ID'
grep -Fq 'Auditoría simulada.' "$MOCK_PROMPT" || fail 'continuation omitted the previous reply checkpoint'
grep -Fq 'Continúa desde la revisión anterior' "$MOCK_PROMPT" || fail 'continuation omitted the new user instruction'
[[ -s "$PROJECT/.agent-collab/TASK-${task_id#AC-}.md" ]] || fail 'continuation overwrote the original handoff'
[[ -s "$PROJECT/.agent-collab/REPLY-${task_id#AC-}-2.md" ]] || fail 'continuation did not preserve its new response separately'
pass 'checkpoint continuation reuses the task ID and never overwrites prior turns'

MOCK_STATUS=BLOCKED PATH="$BIN:$PATH" bash "$PROJECT/.agent-collab/bin/ac.sh" --dir "$PROJECT" --to claude audit --message 'Indica el bloqueo con evidencia.' > "$TMP/blocked.md"
grep -Fq '| BLOQUEADO |' "$PROJECT/.agent-collab/REGISTRO.md" || fail 'blocked agent response was recorded as completed'
pass 'blocked responses stay blocked in the shared register'

bash "$PROJECT/.agent-collab/bin/ac.sh" --dir "$PROJECT" map >/dev/null
[[ -s "$PROJECT/.agent-collab/PROJECT_MAP.html" ]] || fail 'local map command did not generate HTML'
pass 'map command is local and model-free'

if bash "$ROOT/scripts/sync-skills.sh" --check >/dev/null 2>&1; then :; else fail 'repository workflow aliases are out of sync'; fi
echo '[PASS] native command adapters and shared router are synchronized'
