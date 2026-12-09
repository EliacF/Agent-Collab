#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PROJECT="$TMP/project"
mkdir -p "$PROJECT/scripts" "$PROJECT/docs" "$PROJECT/.git" "$PROJECT/node_modules/pkg"
cat > "$PROJECT/README.md" <<'DOC'
# Fixture
Run `bash scripts/run.sh` and see [guide](docs/guide.md) or `scripts/../docs/guide.md`.
Installed helper: `.agent-collab/bin/preflight.sh`.
The missing path is `docs/missing.md`.
DOC
printf '#!/usr/bin/env bash\n# See ../docs/guide.md\necho ok\n' > "$PROJECT/scripts/run.sh"
printf 'for TOOL in preflight.sh design-check.sh project-map.sh configure-project.sh; do\n' > "$PROJECT/scripts/install.sh"
printf '#!/usr/bin/env bash\n' > "$PROJECT/scripts/preflight.sh"
printf '# Guide\n' > "$PROJECT/docs/guide.md"
printf 'SECRET-SENTINEL\n' > "$PROJECT/.env"
printf 'ignored dependency\n' > "$PROJECT/node_modules/pkg/index.js"

OUT="$TMP/project-map.html"
bash "$ROOT/scripts/project-map.sh" --dir "$PROJECT" --output "$OUT"
[[ -s "$OUT" ]] || { echo '[FAIL] diagram was not generated' >&2; exit 1; }
grep -q 'Mapa interactivo del proyecto' "$OUT" || { echo '[FAIL] interactive map title missing' >&2; exit 1; }
grep -q 'scripts/run.sh' "$OUT" || { echo '[FAIL] source file missing from map' >&2; exit 1; }
grep -q 'docs/missing.md' "$OUT" || { echo '[FAIL] unresolved literal reference missing' >&2; exit 1; }
grep -q 'docs/guide.md' "$OUT" || { echo '[FAIL] resolved reference missing' >&2; exit 1; }
grep -q 'data-kind="expected" data-path=".agent-collab/bin/preflight.sh"' "$OUT" || { echo '[FAIL] installer output was misclassified as missing' >&2; exit 1; }
if grep -q 'SECRET-SENTINEL\|node_modules/pkg' "$OUT"; then
  echo '[FAIL] secret or dependency contents leaked into map' >&2
  exit 1
fi
grep -q 'Evidencia:' "$OUT" || { echo '[FAIL] evidence labels missing' >&2; exit 1; }
grep -q 'rutas sin resolver' "$OUT" || { echo '[FAIL] unresolved paths are not surfaced' >&2; exit 1; }
grep -q 'sin conexión textual observada · runtime sin verificar' "$OUT" || { echo '[FAIL] map omits explicit runtime health limitation' >&2; exit 1; }
grep -q 'menciona ruta sin resolver · revisar' "$OUT" || { echo '[FAIL] map omits source health review status' >&2; exit 1; }
REPORT="$TMP/review.md"
printf 'Claude review: <script>alert(1)</script>\n' > "$REPORT"
bash "$ROOT/scripts/project-map.sh" --dir "$PROJECT" --output "$OUT" --review-report "$REPORT"
grep -q '&lt;script&gt;alert(1)&lt;/script&gt;' "$OUT" || { echo '[FAIL] review report was not safely embedded' >&2; exit 1; }
if grep -q '<script>alert(1)</script>' "$OUT"; then echo '[FAIL] review report injected markup' >&2; exit 1; fi
mkdir "$TMP/real-output"
ln -s "$TMP/real-output" "$TMP/output-link"
if bash "$ROOT/scripts/project-map.sh" --dir "$PROJECT" --output "$TMP/output-link/blocked.html" >/dev/null 2>&1; then
  echo '[FAIL] map followed a symlink output parent' >&2
  exit 1
fi
echo '[PASS] local interactive map records evidence and unresolved references without reading excluded data'
