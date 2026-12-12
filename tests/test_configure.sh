#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
cleanup() { if [[ "${KEEP_TEST_ARTIFACTS:-0}" == 1 ]]; then printf '[DEBUG] fixture retained at %s\n' "$TMP" >&2; else rm -rf "$TMP"; fi; }
trap cleanup EXIT
PROJECT="$TMP/project with spaces"
MOCK_BIN="$TMP/bin"
mkdir -p "$PROJECT" "$MOCK_BIN"
printf '# Fixture\nRun `scripts/run.sh`.\n' > "$PROJECT/README.md"
mkdir -p "$PROJECT/scripts"
printf '#!/usr/bin/env bash\necho ok\n' > "$PROJECT/scripts/run.sh"
mkdir -p "$PROJECT/.agent-collab/bin"
export MOCK_STALE_BRIDGE="$TMP/stale-bridge-invoked"
cat > "$PROJECT/.agent-collab/bin/bridge.sh" <<'STALE'
#!/usr/bin/env bash
printf 'stale installed bridge was used\n' > "$MOCK_STALE_BRIDGE"
exit 2
STALE
chmod +x "$PROJECT/.agent-collab/bin/bridge.sh"
export MOCK_ARGS="$TMP/args" MOCK_PROMPT="$TMP/prompt"
cat > "$MOCK_BIN/claude" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == auth && "${2:-}" == status ]]; then
  if [[ "${MOCK_AUTH_FAIL:-0}" == 1 ]]; then exit 1; fi
  printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'
  exit 0
fi
printf '%s\n' "$*" > "$MOCK_ARGS"
cat > "$MOCK_PROMPT"
if [[ -n "${MOCK_MAP_PRESENT_FILE:-}" ]]; then
  if [[ -s "${MOCK_MAP_PATH:?}" ]]; then printf 'yes\n' > "$MOCK_MAP_PRESENT_FILE"; else printf 'no\n' > "$MOCK_MAP_PRESENT_FILE"; fi
fi
if [[ "${MOCK_CLAUDE_NO_REVIEW:-0}" == 1 ]]; then
  printf 'ExitPlanMode is not available; no review content returned.\n'
  exit "${MOCK_CLAUDE_EXIT:-0}"
fi
printf 'AC-MAP-REVIEW: COMPLETO\n'
printf 'Evidencia: scripts/project-map.sh:42 — grafo local estático.\n'
printf 'REVIEW: Map checked against the named project files.\n'
exit "${MOCK_CLAUDE_EXIT:-0}"
MOCK
chmod +x "$MOCK_BIN/claude"
cat > "$MOCK_BIN/cygpath" <<'MOCK'
#!/usr/bin/env bash
[[ "${1:-}" == "-u" && $# == 2 ]] || exit 2
printf '%s\n' "$AGENT_COLLAB_TEST_CYG_TARGET"
MOCK
chmod +x "$MOCK_BIN/cygpath"

PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME= WSL_INTEROP= AGENT_COLLAB_TEST_CYG_TARGET="$PROJECT" \
  bash "$ROOT/scripts/configure-project.sh" --target 'C:\Users\Example User\Nexus' >/dev/null
MAP="$PROJECT/.agent-collab/PROJECT_MAP.html"
[[ -s "$MAP" ]] || { echo '[FAIL] configure did not create the diagram' >&2; exit 1; }
[[ ! -e "$MOCK_STALE_BRIDGE" ]] || { echo '[FAIL] package configure used a stale installed bridge instead of its current helper' >&2; exit 1; }
grep -q 'REVIEW: Map checked' "$MAP" || { echo '[FAIL] Claude review was not attached to the diagram' >&2; exit 1; }
grep -q '^AC-MAP-REVIEW: COMPLETO$' "$MAP" || { echo '[FAIL] completed Claude review marker was not attached to the diagram' >&2; exit 1; }
grep -Eq '^Evidencia: .+:[0-9]+' "$MAP" || { echo '[FAIL] Claude review citation was not attached to the diagram' >&2; exit 1; }
grep -q -- '--permission-mode plan' "$MOCK_ARGS" || { echo '[FAIL] Claude review did not use read-only mode' >&2; exit 1; }
if grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT"; then echo '[FAIL] setup sent irrelevant design context' >&2; exit 1; fi
grep -q 'MAP_REVIEW_HANDOFF-' "$MOCK_PROMPT" || { echo '[FAIL] generated review handoff was not sent' >&2; exit 1; }
REVIEW_REPORT="$(find "$PROJECT/.agent-collab" -maxdepth 1 -type f -name 'MAP_REVIEW_RESULT-*.md' -print -quit)"
[[ -n "$REVIEW_REPORT" ]] || { echo '[FAIL] bridge result report was not retained' >&2; exit 1; }
grep -Eq 'token_mode=BALANCED .*modelo=haiku/low' "$REVIEW_REPORT" || { echo '[FAIL] map review must retain Haiku/low with enough bounded read turns' >&2; exit 1; }
grep -q 'ronda=1/1' "$REVIEW_REPORT" || { echo '[FAIL] map review must remain limited to one bridge round' >&2; exit 1; }
echo '[PASS] configure installs the skill, builds a local map, and attaches one bounded Claude review'

FAILED_PROJECT="$TMP/project-with-failed-review"
mkdir -p "$FAILED_PROJECT"
configure_status=0
PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME= WSL_INTEROP= AGENT_COLLAB_TEST_CYG_TARGET="$FAILED_PROJECT" MOCK_CLAUDE_EXIT=1 \
  MOCK_MAP_PATH="$FAILED_PROJECT/.agent-collab/PROJECT_MAP.html" MOCK_MAP_PRESENT_FILE="$TMP/map-present-before-claude" \
  bash "$ROOT/scripts/configure-project.sh" --target 'C:\Users\Example User\Failed' >"$TMP/configure-failure.log" 2>&1 || configure_status=$?
[[ "$configure_status" == 1 ]] || { cat "$TMP/configure-failure.log" >&2; echo "[FAIL] configure did not preserve Claude's exit code (got $configure_status)" >&2; exit 1; }
[[ "$(cat "$TMP/map-present-before-claude")" == yes ]] || { echo '[FAIL] configure dispatched Claude before generating the HTML' >&2; exit 1; }
[[ -s "$FAILED_PROJECT/.agent-collab/PROJECT_MAP.html" ]] || { echo '[FAIL] failed Claude review prevented local HTML generation' >&2; exit 1; }
grep -q '<svg id="graph"' "$FAILED_PROJECT/.agent-collab/PROJECT_MAP.html" || { echo '[FAIL] map was generated without its interactive graph' >&2; exit 1; }
if grep -q 'REVIEW: Map checked' "$FAILED_PROJECT/.agent-collab/PROJECT_MAP.html"; then echo '[FAIL] failed Claude execution was presented as a completed review' >&2; exit 1; fi
grep -q '.agent-collab/PROJECT_MAP.html' "$TMP/configure-failure.log" || { echo '[FAIL] failure output did not identify the preserved map path' >&2; exit 1; }
echo '[PASS] configure preserves and identifies the interactive map without faking a Claude review'

AUTH_PROJECT="$TMP/project-without-claude-auth"
mkdir -p "$AUTH_PROJECT"
configure_status=0
PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME= WSL_INTEROP= AGENT_COLLAB_TEST_CYG_TARGET="$AUTH_PROJECT" MOCK_AUTH_FAIL=1 \
  bash "$ROOT/scripts/configure-project.sh" --target 'C:\Users\Example User\Unauthenticated' >"$TMP/configure-auth-failure.log" 2>&1 || configure_status=$?
[[ "$configure_status" == 4 ]] || { cat "$TMP/configure-auth-failure.log" >&2; echo "[FAIL] configure did not preserve the authentication error code (got $configure_status)" >&2; exit 1; }
[[ -s "$AUTH_PROJECT/.agent-collab/PROJECT_MAP.html" ]] || { echo '[FAIL] missing Claude authentication prevented local HTML generation' >&2; exit 1; }
grep -q '<svg id="graph"' "$AUTH_PROJECT/.agent-collab/PROJECT_MAP.html" || { echo '[FAIL] unauthenticated project map is not interactive' >&2; exit 1; }
if grep -q 'no tiene una sesión local válida' "$AUTH_PROJECT/.agent-collab/PROJECT_MAP.html"; then echo '[FAIL] authentication error was embedded as an independent review' >&2; exit 1; fi
echo '[PASS] authentication failure keeps the map and status separate from independent review'

EMPTY_REVIEW_PROJECT="$TMP/project-with-empty-successful-review"
mkdir -p "$EMPTY_REVIEW_PROJECT"
configure_status=0
PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME= WSL_INTEROP= AGENT_COLLAB_TEST_CYG_TARGET="$EMPTY_REVIEW_PROJECT" MOCK_CLAUDE_NO_REVIEW=1 \
  bash "$ROOT/scripts/configure-project.sh" --target 'C:\Users\Example User\Empty Review' >"$TMP/configure-empty-review.log" 2>&1 || configure_status=$?
[[ "$configure_status" == 8 ]] || { cat "$TMP/configure-empty-review.log" >&2; echo "[FAIL] configure accepted a zero-exit Claude response without a review marker (got $configure_status)" >&2; exit 1; }
[[ -s "$EMPTY_REVIEW_PROJECT/.agent-collab/PROJECT_MAP.html" ]] || { echo '[FAIL] empty Claude review prevented local map generation' >&2; exit 1; }
if grep -q 'ExitPlanMode is not available' "$EMPTY_REVIEW_PROJECT/.agent-collab/PROJECT_MAP.html"; then echo '[FAIL] process/tool error was embedded as a completed review' >&2; exit 1; fi
if grep -q '^AC-MAP-REVIEW: COMPLETO$' "$EMPTY_REVIEW_PROJECT/.agent-collab/PROJECT_MAP.html"; then echo '[FAIL] empty Claude response was labeled as a completed review' >&2; exit 1; fi
grep -q 'no incluyó el marcador de revisión' "$TMP/configure-empty-review.log" || { echo '[FAIL] missing review marker was not explained' >&2; exit 1; }
echo '[PASS] zero-exit Claude responses without a substantive review marker remain pending'
