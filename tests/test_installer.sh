#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TARGET="$TMP/project with spaces"
DRY="$TMP/dry-run-target"
MOCK_BIN="$TMP/mock-bin"
WINDOWS_TARGET="$TMP/windows path target"
mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/cygpath" <<'MOCK'
#!/usr/bin/env bash
[[ "${1:-}" == "-u" && $# == 2 ]] || exit 2
printf '%s\n' "$AGENT_COLLAB_TEST_CYG_TARGET"
MOCK
chmod +x "$MOCK_BIN/cygpath"

pass() { printf '[PASS] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; exit 1; }
has() { [[ -e "$1" ]] || fail "expected file: $1"; }

# Dry-run must not create the destination.
bash "$ROOT/scripts/install.sh" --target "$DRY" --dry-run >/dev/null
[[ ! -e "$DRY" ]] || fail "dry-run created target directory"
pass "dry-run is non-mutating"

# Windows drive paths are normalized before any filesystem operation.
PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME= WSL_INTEROP= AGENT_COLLAB_TEST_CYG_TARGET="$WINDOWS_TARGET" \
  bash "$ROOT/scripts/install.sh" --target 'C:\Users\Example User\Target' --skip-project-map >/dev/null
has "$WINDOWS_TARGET/.agents/skills/agent-collab/SKILL.md"
pass "Windows drive path normalized by installer"

cat > "$MOCK_BIN/wslpath" <<'MOCK'
#!/usr/bin/env bash
[[ "${1:-}" == "-u" && $# == 2 ]] || exit 2
printf '%s\n' "$AGENT_COLLAB_TEST_WSL_TARGET"
MOCK
chmod +x "$MOCK_BIN/wslpath"
WSL_TARGET="$TMP/wsl path target"
PATH="$MOCK_BIN:$PATH" WSL_DISTRO_NAME=Ubuntu WSL_INTEROP=/tmp/wsl-interop \
  AGENT_COLLAB_TEST_WSL_TARGET="$WSL_TARGET" \
  bash "$ROOT/scripts/install.sh" --target 'D:/Users/Example User/Target' --skip-project-map >/dev/null
has "$WSL_TARGET/.agents/skills/agent-collab/SKILL.md"
pass "Windows drive path normalized by WSL"

if bash "$ROOT/scripts/install.sh" --target 'C:Users/Example User/Target' --dry-run >/dev/null 2>&1; then
  fail "drive path with a stripped separator was accepted as a relative path"
fi
pass "malformed drive path fails with an actionable error"

# Fresh install.
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
has "$TARGET/.claude/skills/agent-collab/SKILL.md"
has "$TARGET/.agents/skills/agent-collab/SKILL.md"
has "$TARGET/CLAUDE.md"
has "$TARGET/AGENTS.md"
has "$TARGET/.agent-collab/CHECKPOINT.md"
has "$TARGET/.agent-collab/HANDOFF.md"
has "$TARGET/.agent-collab/MAPA_CODIGO.md"
has "$TARGET/.agent-collab/LEDGER.md"
has "$TARGET/.agent-collab/bin/bridge.sh"
has "$TARGET/.agent-collab/bin/project-map.sh"
has "$TARGET/.agent-collab/bin/configure-project.sh"
has "$TARGET/.agent-collab/bin/ac.sh"
has "$TARGET/.agent-collab/bin/path-utils.sh"
has "$TARGET/.agent-collab/bin/validate.sh"
grep -Fq 'TASK_ID="AC-CONSULTA-$STAMP"' "$TARGET/.agent-collab/bin/ask-claude.sh" || fail "fresh install omitted the correlation-aware Claude helper"
grep -Fq 'consulta cruzada antes de la primera respuesta sustantiva' "$TARGET/.agents/skills/agent-collab/SKILL.md" || fail "fresh install omitted the bounded cross-agent workflow"
has "$TARGET/.agent-collab/PROJECT_MAP.html"
has "$TARGET/.claude/commands/agent-collab/audit.md"
has "$TARGET/.claude/commands/agent-collab/test.md"
has "$TARGET/.claude/commands/agent-collab/continue.md"
has "$TARGET/.agents/skills/agent-collab-audit/SKILL.md"
has "$TARGET/.agents/skills/agent-collab-implement/SKILL.md"
[[ -x "$TARGET/.agent-collab/bin/bridge.sh" ]] || fail "installed bridge is not executable"
pass "fresh installation"

# User-owned files and operational state must be preserved.
printf '%s\n' '# User CLAUDE rules' > "$TARGET/CLAUDE.md"
printf '%s\n' '# User AGENTS rules' > "$TARGET/AGENTS.md"
printf '%s\n' 'USER-LEDGER-KEEP' > "$TARGET/.agent-collab/LEDGER.md"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'User CLAUDE rules' "$TARGET/CLAUDE.md" || fail "CLAUDE.md overwritten"
grep -q 'User AGENTS rules' "$TARGET/AGENTS.md" || fail "AGENTS.md overwritten"
grep -q 'USER-LEDGER-KEEP' "$TARGET/.agent-collab/LEDGER.md" || fail "LEDGER overwritten"
printf '%s\n' '# USER DESIGN — KEEP' > "$TARGET/.agent-collab/DESIGN.md"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'USER DESIGN — KEEP' "$TARGET/.agent-collab/DESIGN.md" || fail "DESIGN.md overwritten"
pass "existing instructions and state preserved"

# Changed Skill is staged by default, not overwritten.
printf '%s\n' '# CUSTOM SKILL' > "$TARGET/.claude/skills/agent-collab/SKILL.md"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'CUSTOM SKILL' "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "existing Skill overwritten without opt-in"
has "$TARGET/.agent-collab/incoming/SKILL-v4.4-claude.md"
pass "conflicting Skill staged safely"

# Explicit update creates a backup and installs canonical copies.
bash "$ROOT/scripts/install.sh" --target "$TARGET" --update-skills >/dev/null
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "Claude Skill not updated"
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.agents/skills/agent-collab/SKILL.md" || fail "Codex Skill not updated"
compgen -G "$TARGET/.agent-collab/backups/SKILL-claude-*.md" >/dev/null || fail "Skill backup missing"
pass "explicit Skill update and backup"

# Existing bridge is preserved by default, staged, and updated only with opt-in backup.
printf '%s\n' '# CUSTOM BRIDGE' > "$TARGET/.agent-collab/bin/bridge.sh"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'CUSTOM BRIDGE' "$TARGET/.agent-collab/bin/bridge.sh" || fail "existing bridge overwritten without opt-in"
has "$TARGET/.agent-collab/incoming/bridge-v4.4.sh"
bash "$ROOT/scripts/install.sh" --target "$TARGET" --update-bridge >/dev/null
cmp -s "$ROOT/scripts/bridge.sh" "$TARGET/.agent-collab/bin/bridge.sh" || fail "bridge update did not install canonical script"
compgen -G "$TARGET/.agent-collab/backups/bridge-*.sh" >/dev/null || fail "bridge backup missing"
pass "bridge preserved, staged and updated with backup"

# Helper updates are opt-in and create backups.
printf '%s\n' '# CUSTOM PREFLIGHT' > "$TARGET/.agent-collab/bin/preflight.sh"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'CUSTOM PREFLIGHT' "$TARGET/.agent-collab/bin/preflight.sh" || fail "existing helper overwritten without opt-in"
bash "$ROOT/scripts/install.sh" --target "$TARGET" --update-tools >/dev/null
cmp -s "$ROOT/scripts/preflight.sh" "$TARGET/.agent-collab/bin/preflight.sh" || fail "preflight helper update failed"
cmp -s "$ROOT/scripts/ask-claude.sh" "$TARGET/.agent-collab/bin/ask-claude.sh" || fail "correlation-aware Claude helper not updated"
compgen -G "$TARGET/.agent-collab/backups/preflight.sh-*.bak" >/dev/null || fail "preflight helper backup missing"
pass "helper updates are explicit and backed up"


# Installer must not follow symlinks supplied by a project.
SYMLINK_PROJECT="$TMP/symlink-project"
OUTSIDE="$TMP/outside-file"
mkdir -p "$SYMLINK_PROJECT/.agent-collab" "$SYMLINK_PROJECT/.claude/skills/agent-collab" "$SYMLINK_PROJECT/.agent-collab/bin"
printf '%s\n' 'OUTSIDE-SENTINEL' > "$OUTSIDE"
ln -s "$OUTSIDE" "$SYMLINK_PROJECT/.agent-collab/DESIGN.md"
ln -s "$OUTSIDE" "$SYMLINK_PROJECT/.claude/skills/agent-collab/SKILL.md"
ln -s "$OUTSIDE" "$SYMLINK_PROJECT/.agent-collab/bin/preflight.sh"
if [[ -L "$SYMLINK_PROJECT/.agent-collab/DESIGN.md" && -L "$SYMLINK_PROJECT/.claude/skills/agent-collab/SKILL.md" && -L "$SYMLINK_PROJECT/.agent-collab/bin/preflight.sh" ]]; then
  bash "$ROOT/scripts/install.sh" --target "$SYMLINK_PROJECT" >/dev/null
  grep -q 'OUTSIDE-SENTINEL' "$OUTSIDE" || fail "installer changed a symlink target"
  [[ -L "$SYMLINK_PROJECT/.agent-collab/DESIGN.md" ]] || fail "installer replaced DESIGN.md symlink"
  [[ -L "$SYMLINK_PROJECT/.claude/skills/agent-collab/SKILL.md" ]] || fail "installer replaced Skill symlink"
  [[ -L "$SYMLINK_PROJECT/.agent-collab/bin/preflight.sh" ]] || fail "installer replaced tool symlink"
  pass "symlink destinations are preserved and not followed"
else
  printf '[SKIP] this Windows environment cannot create POSIX symlinks; installer symlink guards not exercised\n'
fi

PARENT_LINK_PROJECT="$TMP/parent-link-project"
PARENT_OUTSIDE="$TMP/parent-outside"
mkdir -p "$PARENT_LINK_PROJECT" "$PARENT_OUTSIDE"
printf '%s\n' 'PARENT-OUTSIDE-SENTINEL' > "$PARENT_OUTSIDE/keep.txt"
ln -s "$PARENT_OUTSIDE" "$PARENT_LINK_PROJECT/.claude"
if [[ -L "$PARENT_LINK_PROJECT/.claude" ]]; then
  if bash "$ROOT/scripts/install.sh" --target "$PARENT_LINK_PROJECT" >/dev/null 2>&1; then fail "installer followed a symlink parent directory"; fi
  grep -q 'PARENT-OUTSIDE-SENTINEL' "$PARENT_OUTSIDE/keep.txt" || fail "installer modified symlink-parent target"
  pass "symlink parent directories are rejected"
else
  printf '[SKIP] POSIX directory symlinks are unavailable; parent-link guard not exercised\n'
fi

# Installer is idempotent on a fully synchronized Skill install.
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "idempotent install changed Skill"
pass "idempotent reinstall"

printf '\nAll Agent-Collab installer tests passed.\n'
