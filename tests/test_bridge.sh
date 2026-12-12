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
export MOCK_CWD="$TMP/claude-cwd"
: > "$MOCK_COUNTER"

cat > "$MOCK_BIN/codex" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == "--version" ]]; then
  printf 'codex-cli 0.174.0\n'
  exit 0
fi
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
printf '%s\n' "$PWD" > "$MOCK_CWD"
printf '%s|%s|%s\n' "${AGENT_COLLAB_BRIDGE_CHILD:-missing}" "${ANTHROPIC_API_KEY:-unset}" "${ANTHROPIC_AUTH_TOKEN:-unset}" > "$MOCK_CHILD_MARKER"
cat > "$MOCK_PROMPT"
printf 'mock Claude review completed\n'
MOCK
chmod +x "$MOCK_BIN/codex" "$MOCK_BIN/claude"

# Install the bridge into the fixture project and verify installed-path auto-detection.
bash "$ROOT/scripts/install.sh" --target "$PROJECT" >/dev/null
# PowerShell's common UTF-8/CRLF rewrite must remain readable by the Bash bridge.
awk '{ printf "%s\r\n", $0 }' "$PROJECT/.agent-collab/token-saver.conf" > "$TMP/token-saver-crlf.conf"
mv "$TMP/token-saver-crlf.conf" "$PROJECT/.agent-collab/token-saver.conf"
PATH="$MOCK_BIN:$PATH" bash "$PROJECT/.agent-collab/bin/bridge.sh" --to codex --role audit >/dev/null
grep -q -- '--model gpt-6-luna' "$MOCK_ARGS" || fail 'ECO did not dispatch the configured low-cost Codex Luna model'
pass 'CRLF token policy and ECO Luna dispatch'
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
grep -q -- 'approval_policy="never"' "$MOCK_ARGS" || fail 'Codex audit approval policy is not pinned to never'
if grep -q -- '--ask-for-approval' "$MOCK_ARGS"; then fail 'Codex exec received the unsupported --ask-for-approval option'; fi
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
grep -q -- '--skip-git-repo-check' "$MOCK_ARGS" || fail 'Codex dispatch is not enabled for non-Git project roots'
grep -q -- 'approval_policy="never"' "$MOCK_ARGS" || fail 'Codex audit approval policy is not safe'
grep -q -- '--ignore-user-config' "$MOCK_ARGS" || fail 'Codex user config is not isolated for the bridge'
grep -q 'independent reviewer' "$MOCK_PROMPT" || fail 'handoff content was not piped to Codex'
grep -q 'No programes a ciegas' "$MOCK_PROMPT" || fail 'anti-blind-coding rule missing from bridge prompt'
grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT" || fail 'design was not piped to counterpart'
grep -q 'AGENT_COLLAB_BRIDGE_CHILD' "$ROOT/scripts/bridge.sh" || fail 'recursive-dispatch guard missing'
[[ "$(cat "$MOCK_CHILD_MARKER")" == '1|unset|unset' ]] || fail 'Codex recursion/API-key environment guard failed'
pass 'Codex read-only dispatch, handoff piping and recursion guard'

# A broken Windows npm shim in WSL falls back to the available native Windows Codex CLI.
FALLBACK_BIN="$TMP/codex-fallback-bin"
mkdir -p "$FALLBACK_BIN"
cat > "$FALLBACK_BIN/codex" <<'MOCK'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then printf 'codex-cli 0.142.4\n'; exit 0; fi
exit 1
MOCK
cat > "$FALLBACK_BIN/codex.exe" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == "--version" ]]; then
  printf 'codex-cli 0.174.0-alpha.17\n'
  exit 0
fi
if [[ "${1:-}" == "login" && "${2:-}" == "status" ]]; then
  printf 'Logged in using ChatGPT\n'
  exit 0
fi
printf '%s\n' "$*" >> "$MOCK_ARGS"
cat > "$MOCK_PROMPT"
printf 'mock native Codex review completed\n'
MOCK
chmod +x "$FALLBACK_BIN/codex" "$FALLBACK_BIN/codex.exe"
: > "$MOCK_ARGS"
PATH="$FALLBACK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role plan --handoff-name MAP_REVIEW.md --omit-design >/dev/null
grep -q -- '--disable multi_agent' "$MOCK_ARGS" || fail 'native Codex fallback did not disable secondary agents in ECO mode'
grep -q -- '--ignore-user-config' "$MOCK_ARGS" || fail 'native Codex fallback did not isolate user configuration'
pass 'broken WSL Codex shim falls back to native codex.exe'

# Write roles cannot be requested without explicit opt-in; read-only roles cannot elevate.
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role audit --allow-write
pass 'role permissions are enforced before dispatch'

# Write access is opt-in, design-gated and limited to workspace-write + on-request approvals.
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex --role implement --allow-write >/dev/null
grep -q -- '--sandbox workspace-write' "$MOCK_ARGS" || fail 'Codex write sandbox missing'
grep -q -- 'approval_policy="on-request"' "$MOCK_ARGS" || fail 'Codex on-request approval policy missing'
if grep -q -- '--ask-for-approval' "$MOCK_ARGS"; then fail 'Codex exec received the unsupported --ask-for-approval option'; fi
pass 'Codex writes require explicit opt-in and approval'

# Claude audit is print-mode, plan-only and restricted to read/review tools.
PREMIUM_PROJECT="$TMP/premium-model-project"
mkdir -p "$PREMIUM_PROJECT/.agent-collab"
cp "$ROOT/templates/token-saver.conf" "$PREMIUM_PROJECT/.agent-collab/token-saver.conf"
sed -i 's/^TOKEN_MODE=ECO$/TOKEN_MODE=UNLOCKED/; s/^CLAUDE_MODEL=haiku$/CLAUDE_MODEL=opus/' "$PREMIUM_PROJECT/.agent-collab/token-saver.conf"
printf '# Premium model guard\n' > "$PREMIUM_PROJECT/.agent-collab/HANDOFF.md"
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PREMIUM_PROJECT" --to claude --role audit --token-mode UNLOCKED >/dev/null
grep -q -- '--model haiku --effort low' "$MOCK_ARGS" || fail 'unconsented premium preference was not replaced by task-required Haiku'
pass 'UNLOCKED cannot select a premium Claude model without consent and task routing overrides it safely'

sed -i 's/^CLAUDE_MODEL=opus$/CLAUDE_MODEL=fable/' "$PREMIUM_PROJECT/.agent-collab/token-saver.conf"
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PREMIUM_PROJECT" --to claude --role audit --token-mode UNLOCKED >/dev/null
grep -q -- '--model haiku --effort low' "$MOCK_ARGS" || fail 'unconsented Fable selection was not replaced by task-required Haiku'
if grep -q -- '--model fable' "$MOCK_ARGS"; then fail 'Claude Fable was dispatched without the explicit premium consent flow'; fi
pass 'Fable remains blocked without per-dispatch consent'

CODEX_POLICY_PROJECT="$TMP/codex-model-policy-project"
mkdir -p "$CODEX_POLICY_PROJECT/.agent-collab"
cp "$ROOT/templates/token-saver.conf" "$CODEX_POLICY_PROJECT/.agent-collab/token-saver.conf"
printf '# Codex model policy\n' > "$CODEX_POLICY_PROJECT/.agent-collab/HANDOFF.md"
sed -i 's/^TOKEN_MODE=ECO$/TOKEN_MODE=UNLOCKED/; s/^CODEX_EFFORT=low$/CODEX_EFFORT=medium/; s/^CODEX_MODEL=gpt-6-luna$/CODEX_MODEL=gpt-6.2-astra/' "$CODEX_POLICY_PROJECT/.agent-collab/token-saver.conf"
: > "$MOCK_ARGS"
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$CODEX_POLICY_PROJECT" --to codex --token-mode UNLOCKED
if [[ -s "$MOCK_ARGS" ]]; then fail 'premium Codex model was dispatched without per-dispatch consent'; fi
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$CODEX_POLICY_PROJECT" --to codex --token-mode UNLOCKED --allow-premium-codex
if [[ -s "$MOCK_ARGS" ]]; then fail 'non-interactive call authorized a premium Codex model'; fi
sed -i 's/^CODEX_MODEL=gpt-6.2-astra$/CODEX_MODEL=gpt-6-luna/; s/^CODEX_EFFORT=medium$/CODEX_EFFORT=xhigh/' "$CODEX_POLICY_PROJECT/.agent-collab/token-saver.conf"
expect_code 1 env PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$CODEX_POLICY_PROJECT" --to codex --token-mode UNLOCKED
if [[ -s "$MOCK_ARGS" ]]; then fail 'maximum Codex effort was dispatched'; fi
pass 'premium Codex models require per-dispatch terminal consent and effort never exceeds medium'

: > "$MOCK_ARGS"
ANTHROPIC_API_KEY='do-not-forward' ANTHROPIC_AUTH_TOKEN='do-not-forward' PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role audit >/dev/null
grep -q -- '-p' "$MOCK_ARGS" || fail 'Claude print mode missing'
grep -q -- '--permission-mode plan' "$MOCK_ARGS" || fail 'Claude audit is not in plan mode'
if grep -q -- '--permission-prompts' "$MOCK_ARGS"; then fail 'Claude received an unsupported permission-prompts option'; fi
grep -q -- '--model haiku --effort low' "$MOCK_ARGS" || fail 'Claude research must use Haiku/low'
if grep -q -- '--fallback-model' "$MOCK_ARGS"; then fail 'Claude dispatch must not pass a duplicate fallback model'; fi
grep -q -- 'Read,Grep,Glob' "$MOCK_ARGS" || fail 'Claude audit tools are not restricted'
grep -q -- '--setting-sources user' "$MOCK_ARGS" || fail 'Claude project settings are not isolated'
grep -q -- '--strict-mcp-config' "$MOCK_ARGS" || fail 'Claude project MCP config is not disabled'
[[ "$(cat "$MOCK_CHILD_MARKER")" == '1|unset|unset' ]] || fail 'Claude API-key environment variables were forwarded'
[[ "$(cat "$MOCK_CWD")" == "$PROJECT" ]] || fail 'Claude was not started from the --dir project root'
pass 'Claude read-only dispatch'

# A caller must not fail the counterpart's model policy: the shared config can
# be configured for a current Codex model that differs from the bridge default.
CROSS_DIRECTION_PROJECT="$TMP/cross-direction-project"
mkdir -p "$CROSS_DIRECTION_PROJECT/.agent-collab"
cp "$ROOT/templates/token-saver.conf" "$CROSS_DIRECTION_PROJECT/.agent-collab/token-saver.conf"
sed -i 's/^CODEX_MODEL=gpt-6-luna$/CODEX_MODEL=gpt-6.2-sol/' "$CROSS_DIRECTION_PROJECT/.agent-collab/token-saver.conf"
printf '# Cross-direction handoff\n' > "$CROSS_DIRECTION_PROJECT/.agent-collab/HANDOFF.md"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$CROSS_DIRECTION_PROJECT" --to claude --role audit >/dev/null
grep -q -- '--model haiku --effort low' "$MOCK_ARGS" || fail 'Claude dispatch was rejected by an unrelated Codex model preference'
pass 'cross-direction dispatch validates only the selected agent model'
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$CROSS_DIRECTION_PROJECT" --to codex --role audit >/dev/null
grep -q -- '--model gpt-6-luna' "$MOCK_ARGS" || fail 'ECO did not route Codex to its low-cost model when config selected another allowed family'
grep -q -- 'model_reasoning_effort=low' "$MOCK_ARGS" || fail 'ECO did not force low reasoning for the selected Codex agent'
pass 'ECO dispatch routes the selected agent to its low-cost model regardless of stored counterpart preference'

PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role plan --mode QUICK --token-mode ECO --handoff-name MAP_REVIEW.md --omit-design >/dev/null
grep -q 'modo solo lectura para una revisión focalizada' "$MOCK_PROMPT" || fail 'QUICK plan role kept the broad architecture prompt'
grep -q 'no propongas alternativas salvo que haya una decisión real' "$MOCK_PROMPT" || fail 'QUICK plan role does not suppress irrelevant planning'
pass 'QUICK plan prompts keep Haiku reviews focused on the handoff'

# Claude write mode must also be explicitly requested and cannot bypass permission prompts.
: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role test --allow-write >/dev/null
grep -q -- '--permission-mode acceptEdits' "$MOCK_ARGS" || fail 'Claude edit permission mode missing'
grep -q -- '--max-turns 8' "$MOCK_ARGS" || fail 'Claude code dispatch turn budget is too small for a bounded implementation'
grep -q -- '--model sonnet --effort low' "$MOCK_ARGS" || fail 'Claude code must use Sonnet/low'
if grep -q -- '--fallback-model' "$MOCK_ARGS"; then fail 'Claude code dispatch must not pass a duplicate fallback model'; fi
if grep -q -- '--permission-prompts' "$MOCK_ARGS"; then fail 'Claude received an unsupported permission-prompts option'; fi
grep -q -- '--strict-mcp-config' "$MOCK_ARGS" || fail 'Claude MCP config isolation missing'
pass 'Claude write mode requires opt-in and denies unapproved prompts'

: > "$MOCK_ARGS"
PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role implement --work-kind writing --allow-write >/dev/null
grep -q -- '--model haiku --effort low' "$MOCK_ARGS" || fail 'Claude documentation/writing must use Haiku/low'
if grep -q -- '--fallback-model' "$MOCK_ARGS"; then fail 'Claude writing dispatch must not pass a duplicate fallback model'; fi
pass 'Claude model is enforced by work kind, including explicit writing overrides'

PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude --role implement --mode QUICK --token-mode ECO --work-kind code --allow-write --handoff-name MAP_REVIEW.md --omit-design >/dev/null
grep -q -- '--model sonnet --effort low' "$MOCK_ARGS" || fail 'QUICK code implementation must still use Sonnet/low'
if grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT"; then fail 'QUICK write with --omit-design still received DESIGN.md'; fi
pass 'QUICK writes can omit irrelevant DESIGN context without changing Sonnet routing'

# Auth failure is reported separately from a missing CLI.
expect_code 4 env MOCK_AUTH_FAIL=1 PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
expect_code 4 env MOCK_AUTH_FAIL=1 PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to claude
pass 'missing authentication is detected without using API-key environment variables'

# A missing counterpart CLI leaves HANDOFF intact and returns the documented fallback code.
COREUTILS_PATH="$(command -v wc)"
COREUTILS_DIR="${COREUTILS_PATH%/*}"
expect_code 3 env PATH="$COREUTILS_DIR" /bin/bash "$ROOT/scripts/bridge.sh" --dir "$PROJECT" --to codex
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
for _ in {1..100}; do
  [[ -s "$MOCK_ARGS" ]] && break
  sleep 0.1
done
[[ -s "$MOCK_ARGS" ]] || { cat "$TMP/watch-output" >&2; fail 'watch command did not start its first dispatch'; }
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
