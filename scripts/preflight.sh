#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"

ROOT="$PWD"
OUTPUT=""
usage() {
  cat <<'USAGE'
Agent-Collab preflight — read-only project discovery

Usage:
  bash scripts/preflight.sh [--dir PATH] [--output FILE]

Scans project structure and manifest names without executing project code,
reading secret files, installing packages, or changing files (unless --output
is explicitly supplied).
USAGE
}
fail() { printf '[preflight] ERROR: %s\n' "$*" >&2; exit 1; }

while (($#)); do
  case "$1" in
    --dir) (($# >= 2)) || fail '--dir requires a path'; ROOT="$2"; shift 2 ;;
    --output) (($# >= 2)) || fail '--output requires a path'; OUTPUT="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "unknown argument: $1" ;;
  esac
done
ROOT="$(agent_collab_normalize_path "$ROOT")"
if [[ -n "$OUTPUT" ]]; then OUTPUT="$(agent_collab_normalize_path "$OUTPUT")"; fi
[[ -d "$ROOT" ]] || fail "project directory not found: $ROOT"
ROOT="$(cd -- "$ROOT" && pwd -P)"

has_file() { [[ -f "$ROOT/$1" ]]; }
has_dir() { [[ -d "$ROOT/$1" ]]; }
if [[ -n "$OUTPUT" && -L "$OUTPUT" ]]; then fail 'refusing to write through a symlink output path'; fi
if [[ -n "$OUTPUT" ]]; then mkdir -p "$(dirname -- "$OUTPUT")"; fi

{
  printf '# Agent-Collab Preflight\n\n'
  printf -- '- Generated: `%s`\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  printf -- '- Project root: `%s`\n' "$ROOT"
  printf -- '- Scan type: read-only metadata discovery; no project code executed\n\n'

  printf '## Repository state\n\n'
  if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf -- '- Git: available\n'
    printf -- '- Branch: `%s`\n' "$(git -C "$ROOT" branch --show-current 2>/dev/null || printf 'unknown')"
    printf -- '- Working tree changes: `%s`\n' "$(git -C "$ROOT" status --short 2>/dev/null | wc -l | tr -d '[:space:]')"
    printf -- '- Diff summary: `%s`\n' "$(git -C "$ROOT" diff --stat 2>/dev/null | tail -n 1 | sed 's/`/\`/g')"
  else
    printf -- '- Git: not detected\n'
  fi
  printf '\n'

  printf '## Detected manifests and stacks\n\n'
  detected=0
  for f in package.json pnpm-workspace.yaml yarn.lock package-lock.json pyproject.toml requirements.txt Pipfile Cargo.toml go.mod composer.json pom.xml build.gradle build.gradle.kts Gemfile mix.exs; do
    if has_file "$f"; then printf -- '- `%s`\n' "$f"; detected=1; fi
  done
  (( detected )) || printf -- '- No common package manifest detected at project root\n'

  printf '\n## Frontend signals\n\n'
  found=0
  for d in frontend client web ui apps/web src/app src/pages; do
    if has_dir "$d"; then printf -- '- Directory: `%s/`\n' "$d"; found=1; fi
  done
  if has_file package.json; then
    if grep -Eiq '"(react|next|vue|svelte|@angular/core|vite|nuxt)"[[:space:]]*:' "$ROOT/package.json"; then
      printf -- '- UI framework dependency detected in `package.json` (names only; manifest contents omitted)\n'; found=1
    fi
  fi
  (( found )) || printf -- '- No obvious frontend detected; inspect whether a human-facing interface is actually required\n'

  printf '\n## Backend and API signals\n\n'
  found=0
  for d in backend server api services apps/api src/server; do
    if has_dir "$d"; then printf -- '- Directory: `%s/`\n' "$d"; found=1; fi
  done
  for f in openapi.yaml openapi.yml openapi.json schema.graphql schema.gql; do
    if has_file "$f"; then printf -- '- Contract/schema: `%s`\n' "$f"; found=1; fi
  done
  if has_file go.mod || has_file pyproject.toml || has_file Cargo.toml || has_file pom.xml || has_file composer.json; then found=1; fi
  (( found )) || printf -- '- No obvious backend/API marker detected at the scanned root\n'

  printf '\n## Test and automation signals\n\n'
  found=0
  for d in tests test __tests__ e2e; do
    if has_dir "$d"; then printf -- '- Test directory: `%s/`\n' "$d"; found=1; fi
  done
  for f in Makefile justfile tox.ini pytest.ini jest.config.js vitest.config.ts playwright.config.ts cypress.config.ts .github/workflows; do
    if [[ -e "$ROOT/$f" ]]; then printf -- '- Test/build automation: `%s`\n' "$f"; found=1; fi
  done
  (( found )) || printf -- '- No common test directory/config detected\n'

  printf '\n## Existing architecture documents\n\n'
  found=0
  for f in ARCHITECTURE.md DESIGN.md docs/architecture.md docs/adr .agent-collab/DESIGN.md .agent-collab/PREFLIGHT.md; do
    if [[ -e "$ROOT/$f" ]]; then printf -- '- `%s`\n' "$f"; found=1; fi
  done
  (( found )) || printf -- '- No common architecture/design document detected\n'

  printf '\n## Boundaries for the next step\n\n'
  printf -- '- Inspect source files and existing conventions before implementation.\n'
  printf -- '- Do not infer that every backend service needs a frontend. Map each human-facing capability to a UI flow; document why a UI is not applicable for API-only/background services.\n'
  printf -- '- Define API/data contracts before parallel backend/frontend implementation.\n'
  printf -- '- This report does not prove that the application builds, tests pass, or a framework is configured correctly.\n'
} > "${OUTPUT:-/dev/stdout}"

if [[ -n "$OUTPUT" ]]; then
  printf '[preflight] report written to %s\n' "$OUTPUT" >&2
fi
