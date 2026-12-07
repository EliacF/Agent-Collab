#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TARGET="$TMP/project with spaces"
DRY="$TMP/dry-run-target"

pass() { printf '[PASS] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; exit 1; }
has() { [[ -e "$1" ]] || fail "expected file: $1"; }

# Dry-run must not create the destination.
bash "$ROOT/scripts/install.sh" --target "$DRY" --dry-run >/dev/null
[[ ! -e "$DRY" ]] || fail "dry-run created target directory"
pass "dry-run is non-mutating"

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
pass "fresh installation"

# User-owned files and operational state must be preserved.
printf '%s\n' '# User CLAUDE rules' > "$TARGET/CLAUDE.md"
printf '%s\n' '# User AGENTS rules' > "$TARGET/AGENTS.md"
printf '%s\n' 'USER-LEDGER-KEEP' > "$TARGET/.agent-collab/LEDGER.md"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'User CLAUDE rules' "$TARGET/CLAUDE.md" || fail "CLAUDE.md overwritten"
grep -q 'User AGENTS rules' "$TARGET/AGENTS.md" || fail "AGENTS.md overwritten"
grep -q 'USER-LEDGER-KEEP' "$TARGET/.agent-collab/LEDGER.md" || fail "LEDGER overwritten"
pass "existing instructions and state preserved"

# Changed Skill is staged by default, not overwritten.
printf '%s\n' '# CUSTOM SKILL' > "$TARGET/.claude/skills/agent-collab/SKILL.md"
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
grep -q 'CUSTOM SKILL' "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "existing Skill overwritten without opt-in"
has "$TARGET/.agent-collab/incoming/SKILL-v4-claude.md"
pass "conflicting Skill staged safely"

# Explicit update creates a backup and installs canonical copies.
bash "$ROOT/scripts/install.sh" --target "$TARGET" --update-skills >/dev/null
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "Claude Skill not updated"
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.agents/skills/agent-collab/SKILL.md" || fail "Codex Skill not updated"
compgen -G "$TARGET/.agent-collab/backups/SKILL-claude-*.md" >/dev/null || fail "Skill backup missing"
pass "explicit Skill update and backup"

# Installer is idempotent on a fully synchronized Skill install.
bash "$ROOT/scripts/install.sh" --target "$TARGET" >/dev/null
cmp -s "$ROOT/skills/agent-collab/SKILL.md" "$TARGET/.claude/skills/agent-collab/SKILL.md" || fail "idempotent install changed Skill"
pass "idempotent reinstall"

printf '\nAll Agent-Collab installer tests passed.\n'
