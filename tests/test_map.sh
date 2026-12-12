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
grep -q 'group-list' "$OUT" || { echo '[FAIL] grouped project navigation missing' >&2; exit 1; }
grep -q 'id="zoom-in"' "$OUT" || { echo '[FAIL] zoom controls missing from relationship diagram' >&2; exit 1; }
grep -q "svg.addEventListener('pointermove'" "$OUT" || { echo '[FAIL] diagram cannot be panned with pointer input' >&2; exit 1; }
if command -v node >/dev/null 2>&1; then
  sed -n '/^<script>$/,/^<\/script>/p' "$OUT" | sed '1d;$d' > "$TMP/map.js"
  node --check "$TMP/map.js" || { echo '[FAIL] generated diagram JavaScript is invalid' >&2; exit 1; }
fi
grep -q 'file-list' "$OUT" || { echo '[FAIL] searchable file catalog missing' >&2; exit 1; }
grep -q 'Abrir archivo local' "$OUT" || { echo '[FAIL] local file links missing' >&2; exit 1; }
grep -q 'Vínculos salientes' "$OUT" || { echo '[FAIL] relationship details missing' >&2; exit 1; }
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
grep -q 'No se encontraron referencias salientes' "$OUT" || { echo '[FAIL] map omits the empty relationship state' >&2; exit 1; }
grep -q 'Ruta sin resolver' "$OUT" || { echo '[FAIL] map omits unresolved reference status' >&2; exit 1; }
REPORT="$TMP/review.md"
printf 'Claude review: <script>alert(1)</script>\n' > "$REPORT"
bash "$ROOT/scripts/project-map.sh" --dir "$PROJECT" --output "$OUT" --review-report "$REPORT"
grep -q '&lt;script&gt;alert(1)&lt;/script&gt;' "$OUT" || { echo '[FAIL] review report was not safely embedded' >&2; exit 1; }
if grep -q '<script>alert(1)</script>' "$OUT"; then echo '[FAIL] review report injected markup' >&2; exit 1; fi
mkdir "$TMP/real-output"
if ln -s "$TMP/real-output" "$TMP/output-link" 2>/dev/null && [[ -L "$TMP/output-link" ]]; then
  if bash "$ROOT/scripts/project-map.sh" --dir "$PROJECT" --output "$TMP/output-link/blocked.html" >/dev/null 2>&1; then
    echo '[FAIL] map followed a symlink output parent' >&2
    exit 1
  fi
else
  echo '[SKIP] this Windows environment cannot create POSIX symlinks; symlink guard not exercised'
fi
echo '[PASS] local interactive map records evidence and unresolved references without reading excluded data'
