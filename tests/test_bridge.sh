#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PROJECT="$TMP/project with spaces"
MOCK_BIN="$TMP/mock-bin"
mkdir -p "$PROJECT/.agent-collab" "$MOCK_BIN"
pass() { printf '[PASS] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; exit 1; }
expect_code() {
  local expected="$1"; shift
  local actual=0
  local output
  output="$("$@" 2>&1)" || actual=$?
  [[ "$actual" -eq "$expected" ]] || fail "expected exit $expected, got $actual: $*; output: $output"
}

printf '# Handoff\nRole: independent reviewer\n' > "$PROJECT/.agent-collab/HANDOFF.md"

# Write roles in STANDARD/HIGH-RISK must be blocked until a complete READY design exists.

export MOCK_COUNTER="$TMP/counter"
export MOCK_ARGS="$TMP/args"
export MOCK_PROMPT="$TMP/prompt"
export MOCK_CHILD_MARKER="$TMP/child-marker"
: > "$MOCK_COUNTER"

cat > "$MOCK_BIN/codex" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == "login" && "${2:-}" == "status" ]]; then
  if [[ "${MOCK_AUTH_FAIL:-0}" == "1" ]]; then exit 1; fi
  printf 'Logged in using ChatGPT\n'
  exit 0
fi
printf '%s\n' "$*" >> "$MOCK_ARGS"
printf '%s|%s|%s\n' "${AGENT_COLLAB_BRIDGE_CHILD:-missing}" "${OPENAI_API_KEY:-unset}" "${CODEX_API_KEY:-unset}" > "$MOCK_CHILD_MARKER"
cat > "$MOCK_PROMPT"
printf 'mock Codex review completed\n'
MOCK

cat > "$MOCK_BIN/claude" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == "auth" && "${2:-}" == "status" ]]; then
  if [[ "${MOCK_AUTH_FAIL:-0}" == "1" ]]; then exit 1; fi
  printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'
  exit 0
fi
printf '%s\n' "$*" >> "$MOCK_ARGS"
printf '%s|%s|%s\n' "${AGENT_COLLAB_BRIDGE_CHILD:-missing}" "${ANTHROPIC_API_KEY:-unset}" "${ANTHROPIC_AUTH_TOKEN:-unset}" > "$MOCK_CHILD_MARKER"
cat > "$MOCK_PROMPT"
printf 'mock Claude review completed\n'
MOCK
chmod +x "$MOCK_BIN/codex" "$MOCK_BIN/claude"

# Install the bridge into the fixture project and verify installed-path auto-detection.
bash "$ROOT/scripts/install.sh" --target "$PROJECT" >/dev/null
expect_code 7 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement --allow-write --mode STANDARD
pass 'standard implementation blocked without design READY'
cat > "$PROJECT/.agent-collab/DESIGN.md" <<'DESIGN'
# Test design
- Estado: READY

## Problema y resultado
A known preference handler returns an empty value instead of a default.

## Evidencia del estado actual
A focused regression test demonstrates the current behavior.

## Usuarios y flujos
A user submits preferences and sees a saved result or a validation error.

## Criterios de aceptación
Empty values use the documented default and valid values are preserved.

## Arquitectura y límites
Only the existing preferences service and its UI integration are in scope.

## Backend
The service normalizes values before persistence while preserving domain rules.

## API y contratos
The response schema remains unchanged and returns the normalized preference.

## Frontend e interfaz
The preferences screen shows the normalized result and clear validation feedback.

## Plan Test-First
Add regression tests for empty and valid values before changing implementation.

## Riesgos y supuestos
No data migration is expected; compatibility is checked by existing tests.

## Fases de implementación
Write tests, normalize the service, integrate the screen and run focused verification.

## Decisión y estado
Use the existing service rather than introducing a new abstraction. Estado: READY.
DESIGN
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$PROJECT/.agent-collab/bin/bridge.sh" --to codex --role audit >/dev/null
grep -q -- '--sandbox read-only' "$MOCK_ARGS" || { echo '[FAIL] installed bridge did not discover project root' >&2; exit 1; }
grep -q 'Role: independent reviewer' "$MOCK_PROMPT" || { echo '[FAIL] installed bridge did not find project HANDOFF.md' >&2; exit 1; }
printf '# Separate map review\nReview only this generated graph.\n' > "$PROJECT/.agent-collab/MAP_REVIEW.md"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role plan --handoff-name MAP_REVIEW.md --omit-design >/dev/null
grep -q 'Separate map review' "$MOCK_PROMPT" || fail 'bridge ignored the named handoff'
if grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT"; then fail 'bridge attached design after --omit-design'; fi
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --handoff-name ../outside.md
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement --omit-design --allow-write
pass 'named handoffs stay inside .agent-collab and preserve the default handoff'

# Codex audit uses read-only sandbox and only receives the compact handoff/metadata.
: > "$MOCK_ARGS"
OPENAI_API_KEY='do-not-forward' CODEX_API_KEY='do-not-forward' PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role audit >/dev/null
 grep -q -- '--sandbox read-only' "$MOCK_ARGS" || fail 'Codex audit is not read-only'
grep -q -- '--ask-for-approval never' "$MOCK_ARGS" || fail 'Codex audit approval mode is not safe'
grep -q 'independent reviewer' "$MOCK_PROMPT" || fail 'handoff content was not piped to Codex'
grep -q 'No programes a ciegas' "$MOCK_PROMPT" || fail 'anti-blind-coding rule missing from bridge prompt'
grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT" || fail 'design was not piped to counterpart'
grep -q 'AGENT_COLLAB_BRIDGE_CHILD' "$ROOT/scripts/bridge.sh" || fail 'recursive-dispatch guard missing'
[[ "$(cat "$MOCK_CHILD_MARKER")" == '1|unset|unset' ]] || fail 'Codex recursion/API-key environment guard failed'
pass 'Codex read-only dispatch, handoff piping and recursion guard'

# Write roles cannot be requested without explicit opt-in; read-only roles cannot elevate.
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role audit --allow-write
pass 'role permissions are enforced before dispatch'

# Write access is opt-in, design-gated and limited to workspace-write + on-request approvals.
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement --allow-write >/dev/null
grep -q -- '--sandbox workspace-write' "$MOCK_ARGS" || fail 'Codex write sandbox missing'
grep -q -- '--ask-for-approval on-request' "$MOCK_ARGS" || fail 'Codex on-request approval missing'
pass 'Codex writes require explicit opt-in and approval'

# Claude audit is print-mode, plan-only and restricted to read/review tools.
: > "$MOCK_ARGS"
ANTHROPIC_API_KEY='do-not-forward' ANTHROPIC_AUTH_TOKEN='do-not-forward' PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role audit >/dev/null
grep -q -- '-p' "$MOCK_ARGS" || fail 'Claude print mode missing'
grep -q -- '--permission-mode plan' "$MOCK_ARGS" || fail 'Claude audit is not in plan mode'
grep -q -- '--permission-prompts none' "$MOCK_ARGS" || fail 'Claude audit prompts are not disabled'
grep -q -- 'Bash,Read,Grep,Glob' "$MOCK_ARGS" || fail 'Claude audit tools are not restricted'
grep -q -- '--setting-sources user' "$MOCK_ARGS" || fail 'Claude project settings are not isolated'
grep -q -- '--strict-mcp-config' "$MOCK_ARGS" || fail 'Claude project MCP config is not disabled'
[[ "$(cat "$MOCK_CHILD_MARKER")" == '1|unset|unset' ]] || fail 'Claude API-key environment variables were forwarded'
pass 'Claude read-only dispatch'

# Claude write mode must also be explicitly requested and cannot bypass permission prompts.
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role test --allow-write >/dev/null
grep -q -- '--permission-mode acceptEdits' "$MOCK_ARGS" || fail 'Claude edit permission mode missing'
grep -q -- '--permission-prompts none' "$MOCK_ARGS" || fail 'Claude prompt-denial policy missing'
grep -q -- '--strict-mcp-config' "$MOCK_ARGS" || fail 'Claude MCP config isolation missing'
pass 'Claude write mode requires opt-in and denies unapproved prompts'

# Auth failure is reported separately from a missing CLI.
expect_code 4 env MOCK_AUTH_FAIL=1 PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
expect_code 4 env MOCK_AUTH_FAIL=1 PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude
pass 'missing authentication is detected without using API-key environment variables'

# A missing counterpart CLI leaves HANDOFF intact and returns the documented fallback code.
NO_CLI_BIN="$TMP/no-cli-bin"
mkdir -p "$NO_CLI_BIN"
for utility in basename dirname wc tr grep sed cut; do
  ln -s "$(command -v "$utility")" "$NO_CLI_BIN/$utility"
done
expect_code 3 env PATH="$NO_CLI_BIN" /bin/bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
[[ -f "$PROJECT/.agent-collab/HANDOFF.md" ]] || fail 'missing CLI fallback deleted HANDOFF.md'
pass 'missing CLI returns manual-handoff code and preserves state'

# Validate bounded rounds and recursive invocation.
expect_code 2 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --round 2 --max-rounds 1
expect_code 5 env AGENT_COLLAB_BRIDGE_CHILD=1 PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
pass 'round cap and nested-call protection'

# Existing lock prevents a second dispatcher.
mkdir "$PROJECT/.agent-collab/.bridge.lock"
printf '%s\n' "$$" > "$PROJECT/.agent-collab/.bridge.lock/pid"
expect_code 5 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
rm -f "$PROJECT/.agent-collab/.bridge.lock/pid"
rmdir "$PROJECT/.agent-collab/.bridge.lock"
pass 'concurrent dispatch is blocked'

# Watch mode dispatches at most the configured two rounds after a handoff change.
: > "$MOCK_COUNTER"
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --watch --watch-interval 1 --watch-timeout 5 --max-rounds 2 --token-mode BALANCED > "$TMP/watch-output" 2>&1 &
WATCH_PID=$!
sleep 1
printf '\nUpdated handoff for round two\n' >> "$PROJECT/.agent-collab/HANDOFF.md"
wait "$WATCH_PID" || { cat "$TMP/watch-output" >&2; fail 'watch command failed'; }
[[ "$(wc -l < "$MOCK_ARGS" | tr -d '[:space:]')" -eq 2 ]] || fail 'watch mode did not dispatch exactly two bounded rounds'
pass 'watch mode detects handoff changes and respects max rounds'

# Missing or oversized handoffs are rejected without deleting the user's file.
rm "$PROJECT/.agent-collab/HANDOFF.md"
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
printf '%040000d' 0 > "$PROJECT/.agent-collab/HANDOFF.md"
expect_code 6 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
[[ -f "$PROJECT/.agent-collab/HANDOFF.md" ]] || fail 'bridge deleted user handoff'
pass 'missing/oversized handoffs fail safely and are preserved'

printf '\nAll Agent-Collab bridge tests passed.\n'
