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
export MOCK_ARGS="$TMP/args" MOCK_PROMPT="$TMP/prompt"
cat > "$MOCK_BIN/claude" <<'MOCK'
#!/usr/bin/env bash
set -Eeuo pipefail
if [[ "${1:-}" == auth && "${2:-}" == status ]]; then
  printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'
  exit 0
fi
printf '%s\n' "$*" > "$MOCK_ARGS"
cat > "$MOCK_PROMPT"
printf 'REVIEW: Map checked against the named project files.\n'
MOCK
chmod +x "$MOCK_BIN/claude"

PATH="$MOCK_BIN:$PATH" bash "$ROOT/scripts/configure-project.sh" --target "$PROJECT" >/dev/null
MAP="$PROJECT/.agent-collab/PROJECT_MAP.html"
[[ -s "$MAP" ]] || { echo '[FAIL] configure did not create the diagram' >&2; exit 1; }
grep -q 'REVIEW: Map checked' "$MAP" || { echo '[FAIL] Claude review was not attached to the diagram' >&2; exit 1; }
grep -q -- '--permission-mode plan' "$MOCK_ARGS" || { echo '[FAIL] Claude review did not use read-only mode' >&2; exit 1; }
if grep -q 'INICIO DEL DISEÑO' "$MOCK_PROMPT"; then echo '[FAIL] setup sent irrelevant design context' >&2; exit 1; fi
grep -q 'MAP_REVIEW_HANDOFF-' "$MOCK_PROMPT" || { echo '[FAIL] generated review handoff was not sent' >&2; exit 1; }
echo '[PASS] configure installs the skill, builds a local map, and attaches one bounded Claude review'
