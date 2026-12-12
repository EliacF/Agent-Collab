#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

CLAUDE="$TMP/claude-report.md"
CODEX="$TMP/codex-report.md"
OUTPUT="$TMP/guide.html"
cat > "$CLAUDE" <<'REPORT'
Claude: <script>alert("x") & 'quoted'</script>\path
segunda línea
REPORT
cat > "$CODEX" <<'REPORT'
Codex verificó la evidencia: https://example.invalid/?a=1&b=2
REPORT

bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$CLAUDE" --codex-report "$CODEX" --output "$OUTPUT"
[[ -s "$OUTPUT" ]] || { echo '[FAIL] interactive skill guide was not generated' >&2; exit 1; }
grep -Fq '&lt;script&gt;alert(&quot;x&quot;) &amp; &#39;quoted&#39;&lt;/script&gt;\path' "$OUTPUT" || { echo '[FAIL] Claude report was not escaped/preserved as text' >&2; exit 1; }
grep -Fq 'Codex verificó la evidencia: https://example.invalid/?a=1&amp;b=2' "$OUTPUT" || { echo '[FAIL] Codex report was not escaped/preserved as text' >&2; exit 1; }
if grep -Fq '<script>alert("x")' "$OUTPUT"; then echo '[FAIL] untrusted report markup was injected' >&2; exit 1; fi
grep -Fq 'role="tablist"' "$OUTPUT" || { echo '[FAIL] interactive model tabs are missing' >&2; exit 1; }
grep -Fq 'aria-controls="research-panel"' "$OUTPUT" || { echo '[FAIL] accessible tab controls are missing' >&2; exit 1; }
if grep -Fq '__CLAUDE_REPORT__' "$OUTPUT" || grep -Fq '__CODEX_REPORT__' "$OUTPUT"; then echo '[FAIL] template markers leaked into generated HTML' >&2; exit 1; fi

if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$CLAUDE" --codex-report "$CODEX" --output "$CLAUDE" >/dev/null 2>&1; then
  echo '[FAIL] report was allowed to overwrite itself' >&2
  exit 1
fi
if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$CLAUDE" --codex-report "$CLAUDE" --output "$TMP/duplicate-input.html" >/dev/null 2>&1; then
  echo '[FAIL] the same report was accepted for both agents' >&2
  exit 1
fi
EMPTY="$TMP/empty.md"
: > "$EMPTY"
if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$EMPTY" --codex-report "$CODEX" --output "$TMP/empty-output.html" >/dev/null 2>&1; then
  echo '[FAIL] empty Claude report was accepted' >&2
  exit 1
fi
if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$CLAUDE" --codex-report "$CODEX" --output "$ROOT/templates/agent-collab-skill.template.html" >/dev/null 2>&1; then
  echo '[FAIL] template was allowed as output' >&2
  exit 1
fi
head -c 12289 /dev/zero | tr '\000' x > "$TMP/large.md"
if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$TMP/large.md" --codex-report "$CODEX" --output "$TMP/large-output.html" >/dev/null 2>&1; then
  echo '[FAIL] oversized Claude report was accepted' >&2
  exit 1
fi
mkdir "$TMP/real-output"
if ln -s "$TMP/real-output" "$TMP/output-link" 2>/dev/null; then
  if bash "$ROOT/scripts/generate-skill-guide.sh" --claude-report "$CLAUDE" --codex-report "$CODEX" --output "$TMP/output-link/blocked.html" >/dev/null 2>&1; then
    echo '[FAIL] output through a symlink parent was accepted' >&2
    exit 1
  fi
fi

echo '[PASS] skill guide generation requires both reports, escapes content and preserves the interactive UI'
