#!/usr/bin/env bash
set -Eeuo pipefail
# Bash 5.2+ may expand ampersands in parameter-replacement strings to the
# matched text. HTML entity replacements need literal ampersands instead.
shopt -u patsub_replacement 2>/dev/null || true
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/path-utils.sh"

usage() {
  cat <<'USAGE'
Agent-Collab local project map

Usage:
  bash scripts/project-map.sh --dir PROJECT --output FILE

Builds an offline HTML map from file paths and literal local path references.
It does not execute the project, read secret-like files, or call an AI model.
USAGE
}
fail() { printf '[project-map] ERROR: %s\n' "$*" >&2; exit 2; }

ROOT="$PWD"
OUTPUT=""
REVIEW_REPORT=""
while (($#)); do
  case "$1" in
    --dir) (($# >= 2)) || fail '--dir requires a path'; ROOT="$2"; shift 2 ;;
    --output) (($# >= 2)) || fail '--output requires a path'; OUTPUT="$2"; shift 2 ;;
    --review-report) (($# >= 2)) || fail '--review-report requires a path'; REVIEW_REPORT="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "unknown argument: $1" ;;
  esac
done
ROOT="$(agent_collab_normalize_path "$ROOT")"
OUTPUT="$(agent_collab_normalize_path "$OUTPUT")"
if [[ -n "$REVIEW_REPORT" ]]; then REVIEW_REPORT="$(agent_collab_normalize_path "$REVIEW_REPORT")"; fi
[[ -d "$ROOT" ]] || fail "project directory not found: $ROOT"
[[ -n "$OUTPUT" ]] || fail '--output is required'
ROOT="$(cd -- "$ROOT" && pwd -P)"
if [[ -n "$REVIEW_REPORT" ]]; then
  [[ -f "$REVIEW_REPORT" && ! -L "$REVIEW_REPORT" ]] || fail 'review report must be a regular, non-symlink file'
  report_bytes="$(wc -c < "$REVIEW_REPORT" | tr -d '[:space:]')"
  [[ "$report_bytes" =~ ^[0-9]+$ ]] && (( report_bytes <= 12000 )) || fail 'review report exceeds 12000 bytes'
fi
output_dir="$(dirname -- "$OUTPUT")"
while [[ "$output_dir" != . && "$output_dir" != / ]]; do
  [[ ! -L "$output_dir" ]] || fail "refusing symlink output parent: $output_dir"
  output_dir="$(dirname -- "$output_dir")"
done
mkdir -p "$(dirname -- "$OUTPUT")"
[[ ! -L "$OUTPUT" ]] || fail 'refusing to write through a symlink output path'

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
NODES="$TMP/nodes.tsv"
EDGES="$TMP/edges.tsv"
SOURCE_FILES="$TMP/source-files.list0"
DOC_FILES="$TMP/documentation-files.list0"
INSTALLER="$ROOT/scripts/install.sh"
: > "$NODES"
: > "$EDGES"
: > "$SOURCE_FILES"
: > "$DOC_FILES"
: > "$TMP/install-features"
if [[ -f "$INSTALLER" ]]; then
  grep -Fq 'install_skill ".claude/skills/agent-collab/SKILL.md"' "$INSTALLER" && echo 'skills' >> "$TMP/install-features" || true
  grep -Fq 'BRIDGE_SOURCE="$PACKAGE_ROOT/scripts/bridge.sh"' "$INSTALLER" && echo 'bridge' >> "$TMP/install-features" || true
  if grep -Fq 'for TOOL in validate.sh preflight.sh design-check.sh project-map.sh configure-project.sh path-utils.sh ask-claude.sh ac.sh' "$INSTALLER" || grep -Fq 'for TOOL in preflight.sh design-check.sh project-map.sh configure-project.sh' "$INSTALLER"; then echo 'tools' >> "$TMP/install-features"; fi
  grep -Fq 'for source in "$PACKAGE_ROOT"/skills/agent-collab-*/SKILL.md' "$INSTALLER" && echo 'task-skills' >> "$TMP/install-features" || true
  grep -Fq 'commands/claude/agent-collab/*.md' "$INSTALLER" && echo 'commands' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/scripts/validate.sh"' "$INSTALLER" && echo 'validate' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/templates/token-saver.conf"' "$INSTALLER" && echo 'token' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/templates/state/$name"' "$INSTALLER" && echo 'state' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/integrations/$name"' "$INSTALLER" && echo 'integrations' >> "$TMP/install-features" || true
  grep -Fq 'MAP_OUTPUT="$TARGET/.agent-collab/PROJECT_MAP.html"' "$INSTALLER" && echo 'map' >> "$TMP/install-features" || true
  grep -Fq -- '--output FILE' "$ROOT/scripts/preflight.sh" 2>/dev/null && echo 'preflight-output' >> "$TMP/install-features" || true
fi
add_node() {
  local kind="$1" path="$2"
  # Duplicates are removed in one sort pass after discovery. Grepping the
  # growing inventory here made large repositories quadratic to scan.
  printf '%s\t%s\n' "$kind" "$path" >&3
}
add_edge() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >&4; }
installed_source_for() {
  local destination="$1" name="${1##*/}"
  [[ -f "$INSTALLER" ]] || return 1
  case "$destination" in
    .claude/skills/agent-collab/SKILL.md|.agents/skills/agent-collab/SKILL.md)
      grep -Fq 'skills' "$TMP/install-features" && grep -Fq "install_skill \"$destination\"" "$INSTALLER" && [[ -f "$ROOT/skills/agent-collab/SKILL.md" ]] && printf 'skills/agent-collab/SKILL.md' ;;
    .agent-collab/bin/bridge.sh)
      grep -Fq 'bridge' "$TMP/install-features" && [[ -f "$ROOT/scripts/bridge.sh" ]] && printf 'scripts/bridge.sh' ;;
    .agent-collab/bin/ac.sh)
      grep -Fq 'tools' "$TMP/install-features" && [[ -f "$ROOT/scripts/ac.sh" ]] && printf 'scripts/ac.sh' ;;
    .agent-collab/bin/preflight.sh|.agent-collab/bin/design-check.sh|.agent-collab/bin/project-map.sh|.agent-collab/bin/configure-project.sh)
      grep -Fq 'tools' "$TMP/install-features" && [[ -f "$ROOT/scripts/$name" ]] && printf 'scripts/%s' "$name" ;;
    .agent-collab/bin/validate.sh)
      grep -Fq 'validate' "$TMP/install-features" && [[ -f "$ROOT/scripts/validate.sh" ]] && printf 'scripts/validate.sh' ;;
    .agent-collab/token-saver.conf)
      grep -Fq 'token' "$TMP/install-features" && [[ -f "$ROOT/templates/token-saver.conf" ]] && printf 'templates/token-saver.conf' ;;
    .agent-collab/integrations/*)
      [[ -f "$ROOT/integrations/$name" ]] && grep -Fq 'integrations' "$TMP/install-features" && printf 'integrations/%s' "$name" ;;
    .agent-collab/PROJECT_MAP.html)
      grep -Fq 'map' "$TMP/install-features" && [[ -f "$ROOT/scripts/project-map.sh" ]] && printf 'scripts/project-map.sh' ;;
    .agent-collab/PREFLIGHT.md)
      grep -Fq 'preflight-output' "$TMP/install-features" && [[ -f "$ROOT/scripts/preflight.sh" ]] && printf 'scripts/preflight.sh' ;;
    .agent-collab/*)
      if [[ -f "$ROOT/templates/state/$name" ]] && grep -Fq 'state' "$TMP/install-features" && grep -Fq " $name " "$INSTALLER"; then printf 'templates/state/%s' "$name"; fi ;;
    .agents/skills/agent-collab-*/SKILL.md)
      skill_name="${destination#'.agents/skills/'}"; skill_name="${skill_name%'/SKILL.md'}"
      grep -Fq 'task-skills' "$TMP/install-features" && [[ -f "$ROOT/skills/$skill_name/SKILL.md" ]] && printf 'skills/%s/SKILL.md' "$skill_name" ;;
    .claude/commands/agent-collab/*.md)
      command_name="${destination##*/}"
      grep -Fq 'commands' "$TMP/install-features" && [[ -f "$ROOT/commands/claude/agent-collab/$command_name" ]] && printf 'commands/claude/agent-collab/%s' "$command_name" ;;
  esac
}
resolve_relative() {
  local base="$1" reference="$2" part item result=""
  local -a stack=() parts=()
  [[ "$reference" != /* ]] || return 1
  IFS=/ read -r -a parts <<< "$base/$reference"
  for part in "${parts[@]}"; do
    case "$part" in
      ''|.) ;;
      ..) ((${#stack[@]} > 0)) || return 1; unset "stack[$((${#stack[@]} - 1))]" ;;
      *) stack+=("$part") ;;
    esac
  done
  for item in "${stack[@]}"; do
    [[ -n "$result" ]] && result+='/'
    result+="$item"
  done
  printf '%s' "$result"
}

# Include the complete file tree, but never follow symlinks or enter generated,
# dependency, VCS, or local Agent-Collab runtime directories.
find "$ROOT" \
  \( -type d \( -name .git -o -name .agent-collab -o -name .ssh -o -iname '*secret*' -o -iname '*credential*' -o -name node_modules -o -name vendor -o -name target -o -name dist -o -name build -o -name .venv -o -name venv -o -name __pycache__ -o -name .cache -o -name .pytest_cache -o -name .mypy_cache -o -name .ruff_cache -o -name .tox -o -name .next -o -name .turbo \) -prune \) -o \
  \( -type f ! -iname '.env*' ! -iname '*.pem' ! -iname '*.key' ! -iname 'id_rsa*' ! -iname '*secret*' ! -iname '*credential*' -print0 \) |
  while IFS= read -r -d '' absolute; do
    relative="${absolute#"$ROOT"/}"
    # TSV/HTML graph data cannot represent control characters safely.
    [[ "$relative" != *$'\t'* && "$relative" != *$'\n'* ]] || continue
    add_node file "$relative"
    case "$relative" in
      *.md|*.sh|*.bash|*.yml|*.yaml|*.json|*.toml|*.rs|*.py|*.js|*.jsx|*.ts|*.tsx|*.go|*.java|*.html|*.css|*.xml)
        printf '%s\0' "$relative" >&5 ;;
    esac
    case "$relative" in
      *.md|*.rst|*.txt|*.adoc)
        printf '%s\0' "$relative" >&6 ;;
    esac
    directory="${relative%/*}"
    [[ "$directory" != "$relative" ]] || directory=.
    while [[ "$directory" != . ]]; do
      add_node directory "$directory"
      parent_directory="${directory%/*}"
      [[ "$parent_directory" != "$directory" ]] || parent_directory=.
      directory="$parent_directory"
    done
  done 3>>"$NODES" 4>>"$EDGES" 5>>"$SOURCE_FILES" 6>>"$DOC_FILES"

# Extract explicit local path literals in one batched grep pass over text files.
# An unresolved literal is a review signal, not proof of a runtime defect.
path_regex='([[:alnum:]_.-]+/)+[[:alnum:]_.-]+\.(sh|bash|md|yml|yaml|json|toml|rs|py|js|jsx|ts|tsx|go|java|html|css|xml)'
source_list_bytes="$(wc -c < "$SOURCE_FILES" | tr -d '[:space:]')"
doc_list_bytes="$(wc -c < "$DOC_FILES" | tr -d '[:space:]')"
REFERENCE_ANALYSIS_SKIPPED=0
CODE_REFERENCE_ANALYSIS_SKIPPED=0
REFERENCE_FILES="$SOURCE_FILES"
reference_list_bytes="$source_list_bytes"
if [[ ! "$source_list_bytes" =~ ^[0-9]+$ ]] || (( source_list_bytes > 250000 )); then
  CODE_REFERENCE_ANALYSIS_SKIPPED=1
  # In very large codebases, sample a bounded set of documentation files and
  # references so path resolution stays responsive on Windows and Git Bash.
  head -z -n 300 "$DOC_FILES" > "$TMP/doc-reference-files.list0" || true
  REFERENCE_FILES="$TMP/doc-reference-files.list0"
  reference_list_bytes="$(wc -c < "$REFERENCE_FILES" | tr -d '[:space:]')"
fi
if [[ "$reference_list_bytes" =~ ^[0-9]+$ ]] && (( reference_list_bytes <= 600000 )) && [[ -s "$REFERENCE_FILES" ]]; then
  (cd -- "$ROOT" && xargs -0 grep -nHE "$path_regex" -- < "$REFERENCE_FILES" 2>/dev/null || true) | awk 'NR <= 200' |
  while IFS=: read -r source line source_line; do
    [[ -n "$source" && "$line" =~ ^[0-9]+$ ]] || continue
    source="${source#./}"
    # Test fixtures contain example paths that are not dependencies of this repository.
    [[ "$source" == tests/* && "$source_line" != *'$ROOT/'* ]] && continue
    while IFS= read -r reference; do
    [[ -n "$reference" ]] || continue
    [[ "$source" == tests/* && "$reference" != ROOT/* ]] && continue
    case "$reference" in github.com/*|gitlab.com/*|bitbucket.org/*|npmjs.com/*) continue ;; esac
    case "$reference" in
      ROOT/*|PACKAGE_ROOT/*) reference="${reference#*/}" ;;
      script_dir/*)
        candidate="$(dirname -- "$source")/${reference#*/}"
        if [[ -f "$ROOT/$candidate" ]]; then target="$candidate"; add_node file "$target"; add_edge "$source" "$target" reference "$source:$line"; continue; fi ;;
      COLLAB/*|COLLAB_DIR/*|TARGET/*|PROJECT/*|TMP/*|SYMLINK_PROJECT/*) continue ;;
    esac
    if [[ "$reference" == .agent-collab/* && ( "$source_line" == *'$TARGET/'* || "$source_line" == *'$PROJECT/'* || "$source_line" == *'$COLLAB_DIR/'* ) ]]; then continue; fi
    # Resolve relative to the referencing file first, then to the repo root.
    candidate="$(resolve_relative "$(dirname -- "$source")" "$reference" 2>/dev/null || true)"
    if [[ -n "$candidate" && -f "$ROOT/$candidate" ]]; then
      target="$candidate"
      add_node file "$target"
    else
      candidate="$(resolve_relative . "$reference" 2>/dev/null || true)"
      if [[ -n "$candidate" && -f "$ROOT/$candidate" ]]; then
        target="$candidate"
        add_node file "$target"
      else
        candidate="$(installed_source_for "$reference" 2>/dev/null || true)"
        if [[ -n "$candidate" ]]; then
          target="$reference"
          add_node expected "$target"
          add_node file "$candidate"
          add_edge "$target" "$candidate" generates 'scripts/install.sh'
        else
          target="missing:$reference"
          add_node unresolved "$target"
        fi
      fi
    fi
    add_edge "$source" "$target" reference "$source:$line"
    done < <(printf '%s\n' "$source_line" | grep -Eo "$path_regex" 2>/dev/null || true)
  done 3>>"$NODES" 4>>"$EDGES"
elif (( reference_list_bytes > 600000 )); then
  REFERENCE_ANALYSIS_SKIPPED=1
  printf '[project-map] %s bytes of documentation paths; skipping reference scan for speed. File inventory remains complete.\n' "$reference_list_bytes" >&2
fi

sort -u "$NODES" -o "$NODES"
if (( REFERENCE_ANALYSIS_SKIPPED )); then
  cp "$EDGES" "$TMP/edges.sorted"
else
  sort -u "$EDGES" -o "$TMP/edges.sorted"
  awk -F '\t' -v OFS='\t' '
  NR == 1 { from=$1; to=$2; kind=$3; evidence=$4; key=$1 FS $2 FS $3; next }
  { current=$1 FS $2 FS $3
    if (current == key) { evidence=evidence "; " $4; next }
    print from, to, kind, evidence
    from=$1; to=$2; kind=$3; evidence=$4; key=current
  }
  END { if (NR) print from, to, kind, evidence }
' "$TMP/edges.sorted" > "$EDGES"
fi
html() {
  local value
  if (($#)); then value="$1"; else value="$(cat)"; fi
  value="${value//&/&amp;}"
  value="${value//</&lt;}"
  value="${value//>/&gt;}"
  value="${value//\"/&quot;}"
  value="${value//\'/&#39;}"
  printf '%s' "$value"
}
html_escape_into() {
  local value="$1" target="$2"
  value="${value//&/&amp;}"
  value="${value//</&lt;}"
  value="${value//>/&gt;}"
  value="${value//\"/&quot;}"
  value="${value//\'/&#39;}"
  printf -v "$target" '%s' "$value"
}

{
  cat <<'HTML'
<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Mapa interactivo del proyecto</title>
<style>
:root{color-scheme:dark;--bg:#09090b;--panel:#121216;--panel2:#1a1a20;--line:#393943;--text:#f4f4f5;--muted:#a1a1aa;--accent:#f4ed36;--green:#f4ed36;--purple:#c7a6ff;--orange:#ffc857;--pink:#ff3b92}
*{box-sizing:border-box}body{margin:0;background:radial-gradient(ellipse at 15% 0%,#152b43 0,var(--bg) 48%);color:var(--text);font:14px/1.5 system-ui,sans-serif}header{padding:22px 26px;border-bottom:1px solid var(--line);background:#0d1726ed;position:sticky;top:0;z-index:3;backdrop-filter:blur(12px)}h1{font-size:24px;margin:0 0 4px;letter-spacing:.01em}p{margin:5px 0;color:var(--muted)}main{display:grid;grid-template-columns:250px minmax(380px,1fr) 320px;gap:14px;padding:14px;align-items:start}.panel{background:linear-gradient(160deg,#17263a,#101a2a);border:1px solid var(--line);border-radius:14px;overflow:hidden;box-shadow:0 12px 32px #0003}.toolbar,.panel-title{padding:12px;border-bottom:1px solid var(--line)}.panel-title{font-weight:700;letter-spacing:.02em}.toolbar input,.toolbar select{width:100%;padding:10px 11px;background:#0a1321;border:1px solid #354c69;border-radius:9px;color:var(--text);margin-bottom:8px}.toolbar select{margin-bottom:0}#stats{display:flex;flex-wrap:wrap;gap:7px;margin-top:12px}.badge{display:inline-block;background:#15263a;border:1px solid #334b67;border-radius:999px;padding:4px 9px;color:#c9d8e9;font-size:12px}.main-graph{padding:8px;background:linear-gradient(180deg,#0f1b2b,#101827)}svg{display:block;width:100%;height:430px;background:radial-gradient(ellipse at 50% 20%,#172940,#0c1522);border-radius:10px}.edge{stroke:#7c94b2;stroke-width:1.5;opacity:.55}.edge.reference{stroke:var(--green);stroke-width:2}.group-card rect{fill:#1a2a3e;stroke:#506985;stroke-width:1.5}.group-card.docs rect{fill:#25233e;stroke:var(--purple)}.group-card.tests rect{fill:#382d20;stroke:var(--orange)}.group-card.assets rect{fill:#382532;stroke:var(--pink)}.group-card.selected rect{stroke:#fff;stroke-width:3}.group-card text{fill:var(--text);font:12px system-ui}.group-card .count{fill:#b8c8db;font-size:11px}.group-card{cursor:pointer}.group-list{padding:8px;max-height:60vh;overflow:auto}.group-button{display:flex;width:100%;align-items:center;justify-content:space-between;text-align:left;background:transparent;border:1px solid transparent;color:var(--text);border-radius:8px;padding:8px;cursor:pointer}.group-button:hover,.group-button.active{background:#20334c;border-color:#44617f}.group-count{color:#9db1c8;font-size:11px}.file-list{max-height:60vh;overflow:auto;padding:7px}.file-row{display:flex;width:100%;flex-direction:column;text-align:left;background:#101b2a;border:1px solid #253951;border-radius:9px;padding:9px 11px;margin:4px 0;color:var(--text);cursor:pointer}.file-row:hover,.file-row.active{background:#1b3049;border-color:#79bfe3}.file-row small{color:var(--muted);margin-top:3px;overflow-wrap:anywhere}.file-row .kind{color:#9dd6f4}.more{display:block;margin:8px auto 12px;background:#203753;border:1px solid #416282;color:var(--text);border-radius:8px;padding:8px 14px;cursor:pointer}.details{padding:14px;max-height:calc(100vh - 190px);overflow:auto;position:sticky;top:165px}.details h2{font-size:17px;margin:0 0 8px;overflow-wrap:anywhere}.details h3{font-size:13px;margin:15px 0 4px;color:#c8d8e9}.details li{margin:8px 0;color:var(--muted);overflow-wrap:anywhere}.details a{color:#9ad9ff;overflow-wrap:anywhere}.note{padding:10px 12px;border-top:1px solid var(--line);font-size:12px;color:var(--muted)}.foot-panels{display:grid;grid-template-columns:1fr 1fr;gap:14px;padding:0 14px 16px}.foot-panels .panel{padding:14px}.empty{color:var(--muted);padding:18px;text-align:center}.selected-mark{color:var(--green)}@media(max-width:1120px){main{grid-template-columns:220px minmax(300px,1fr)}.details{position:static;grid-column:1/-1;max-height:none}}@media(max-width:720px){header{position:static;padding:16px}main{grid-template-columns:1fr}.group-list,.file-list{max-height:42vh}.foot-panels{grid-template-columns:1fr}svg{height:360px}}
 </style><style>.graph-controls{display:flex;justify-content:flex-end;gap:6px;padding:4px 0 9px}.graph-controls button{background:#203753;border:1px solid #416282;color:#e9f1fb;border-radius:8px;padding:6px 11px;cursor:pointer}.graph-controls button:focus-visible{outline:2px solid #f4ed36;outline-offset:2px}#graph{touch-action:none;cursor:grab}#graph:active{cursor:grabbing}</style></head><body>
<header><h1>Mapa interactivo del proyecto</h1><p>Explora el inventario completo por áreas, tipos de archivo y referencias documentales. Selecciona un grupo para filtrar archivos; el panel de detalle muestra su ubicación y vínculos encontrados.</p><div id="stats"></div></header>
<main><aside class="panel"><div class="toolbar"><input id="filter" type="search" placeholder="Buscar por ruta o nombre…"><select id="kind-filter"><option value="all">Todos los tipos</option><option value="docs">Documentación</option><option value="code">Código</option><option value="tests">Tests</option><option value="config">Configuración</option><option value="assets">Recursos</option></select></div><div class="panel-title">Áreas del proyecto</div><nav id="groups" class="group-list" aria-label="Grupos de archivos"></nav><button id="clear-group" class="more">Ver todo el proyecto</button></aside>
<section class="panel"><div class="panel-title">Mapa de áreas y relaciones <span id="scope-note" class="group-count"></span></div><div class="main-graph"><div class="graph-controls" role="group" aria-label="Controles del mapa"><button id="zoom-out" type="button" aria-label="Alejar">−</button><button id="zoom-in" type="button" aria-label="Acercar">+</button><button id="zoom-reset" type="button">Restablecer vista</button></div><svg id="graph" role="img" aria-label="Áreas del proyecto conectadas por referencias documentales y textuales"></svg></div><div class="toolbar"><strong>Archivos</strong> <span id="result-count" class="group-count"></span></div><div id="file-list" class="file-list"></div><button id="more" class="more">Mostrar más</button><div class="note">Arrastra el fondo para mover el diagrama o usa rueda/controles para acercar. Las tarjetas agrupan por carpeta principal. Las líneas verdes indican rutas que un archivo menciona y que resuelven a otro archivo. Las descripciones se estiman por ruta y extensión; abre cada archivo para confirmar su propósito.</div></section>
<aside class="panel"><div class="details" id="details"><h2>Vista general</h2><p>Elige una carpeta, un tipo o un archivo para ver su ubicación y las relaciones detectadas.</p></div></aside></main>
<div class="foot-panels"><section class="panel"><h2>Revisión independiente</h2>
<ul id="nodes" hidden>
HTML
  while IFS=$'\t' read -r kind path; do
    extension="${path##*.}"; [[ "$extension" != "$path" ]] || extension="(sin extensión)"
    purpose="Estructura de carpetas"
    if [[ "$kind" == file ]]; then
      case "$path" in
        *test*|*spec*) purpose="Prueba o fixture" ;;
        README*|*/README*) purpose="Documentación de entrada" ;;
        *.md) purpose="Documentación" ;;
        *.py) purpose="Código Python" ;;
        *.js|*.jsx|*.ts|*.tsx) purpose="Código JavaScript/TypeScript" ;;
        *.sh|*.bash) purpose="Script de shell" ;;
        *.html|*.css) purpose="Interfaz web" ;;
        *.json|*.toml|*.yaml|*.yml|*.ini|*.conf) purpose="Configuración o datos" ;;
        *.png|*.jpg|*.jpeg|*.svg|*.webp|*.mp4|*.wav) purpose="Recurso multimedia" ;;
        *) purpose="Archivo del proyecto" ;;
      esac
    fi
    html_escape_into "$kind" escaped_kind
    html_escape_into "$path" escaped_path
    html_escape_into "$extension" escaped_extension
    html_escape_into "$purpose" escaped_purpose
    printf '<li class="node-data" data-kind="%s" data-path="%s" data-extension="%s" data-purpose="%s">%s</li>\n' "$escaped_kind" "$escaped_path" "$escaped_extension" "$escaped_purpose" "$escaped_path"
  done < "$NODES"
  printf '</ul><ul id="edges" hidden>\n'
  while IFS=$'\t' read -r from to kind evidence; do
    html_escape_into "$from" escaped_from
    html_escape_into "$to" escaped_to
    html_escape_into "$kind" escaped_edge_kind
    html_escape_into "$evidence" escaped_evidence
    printf '<li data-from="%s" data-to="%s" data-kind="%s" data-evidence="%s"></li>\n' \
      "$escaped_from" "$escaped_to" "$escaped_edge_kind" "$escaped_evidence"
  done < "$EDGES"
  printf '</ul>\n'
  if [[ -n "$REVIEW_REPORT" ]]; then
    printf '<pre style="white-space:pre-wrap;overflow-wrap:anywhere;color:var(--muted)">%s</pre>\n' "$(html < "$REVIEW_REPORT")"
  else
    printf '<p>Este mapa todavía no tiene una revisión independiente de Claude.</p>\n'
  fi
  printf '</section><section class="panel" style="margin:0 14px 14px;padding:14px"><h2>Alcance del inventario</h2>\n'
  if (( REFERENCE_ANALYSIS_SKIPPED )); then
    printf '<p>El árbol y la ubicación de todos los archivos incluidos están completos. Se omitieron las referencias documentales por tamaño; las conexiones no se han verificado.</p>\n'
  elif (( CODE_REFERENCE_ANALYSIS_SKIPPED )); then
    printf '<p>Por tamaño, el mapa revisó hasta 300 documentos y 200 referencias literales; omitió el análisis de rutas de código. Las relaciones restantes no están verificadas y el catálogo de archivos sí está completo.</p>\n'
  else
    printf '<p>El árbol está completo y las conexiones mostradas proceden de referencias literales encontradas. La finalidad es una estimación por ruta y extensión, no un análisis semántico del contenido.</p>\n'
  fi
  printf '</section></div>\n'
  cat <<'HTML'
<script>
(()=>{
const NS='http://www.w3.org/2000/svg',svg=document.querySelector('#graph'),detail=document.querySelector('#details'),filter=document.querySelector('#filter'),kindFilter=document.querySelector('#kind-filter'),groupNav=document.querySelector('#groups'),fileList=document.querySelector('#file-list'),more=document.querySelector('#more');
const nodes=[...document.querySelectorAll('#nodes li')].map(e=>({path:e.dataset.path,kind:e.dataset.kind,extension:e.dataset.extension,purpose:e.dataset.purpose}));
const edges=[...document.querySelectorAll('#edges li')].map(e=>({...e.dataset})),files=nodes.filter(n=>n.kind==='file'),nodeByPath=new Map(nodes.map(n=>[n.path,n]));
const ext=n=>(n.extension||'').toLowerCase(),isDoc=n=>['md','rst','txt','adoc','html','pdf','docx'].includes(ext(n)),isTest=n=>/(^|\/)(tests?|specs?)(\/|$)|(^|[._-])(test|spec)[._-]/i.test(n.path),isConfig=n=>['json','toml','yaml','yml','ini','conf','env','lock'].includes(ext(n)),isAsset=n=>['png','jpg','jpeg','svg','webp','gif','mp4','wav','mp3','woff','woff2','ico'].includes(ext(n));
const category=n=>isTest(n)?'tests':isDoc(n)?'docs':isAsset(n)?'assets':isConfig(n)?'config':['py','js','jsx','ts','tsx','go','rs','java','c','cpp','cs','sh','bash','sql'].includes(ext(n))?'code':'other';
const groupOf=path=>path.includes('/')?path.slice(0,path.indexOf('/')):'(raíz)',groups=new Map();
for(const n of files){const g=groupOf(n.path);if(!groups.has(g))groups.set(g,{name:g,count:0,docs:0,tests:0,code:0,config:0,assets:0,other:0});const x=groups.get(g);x.count++;x[category(n)]=(x[category(n)]||0)+1}
const groupItems=[...groups.values()].sort((a,b)=>b.count-a.count||a.name.localeCompare(b.name));let activeGroup='',selectedPath='',page=0;const pageSize=100;
const esc=x=>String(x).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fileHref=path=>'../'+path.split('/').map(encodeURIComponent).join('/');
const catName={docs:'documentación',code:'código',tests:'tests',config:'configuración',assets:'recurso',other:'archivo'};
const docs=files.filter(isDoc).length,unresolved=edges.filter(e=>e.to.startsWith('missing:')).length;
document.querySelector('#stats').innerHTML=`<span class="badge">${files.length.toLocaleString()} archivos</span><span class="badge">${nodes.filter(n=>n.kind==='directory').length.toLocaleString()} carpetas</span><span class="badge">${docs.toLocaleString()} documentos</span><span class="badge">${groupItems.length} áreas</span><span class="badge">${edges.length.toLocaleString()} vínculos encontrados</span>${unresolved?`<span class="badge">${unresolved} rutas sin resolver</span>`:''}`;
function renderGroups(){groupNav.replaceChildren();for(const g of groupItems){const b=document.createElement('button');b.className='group-button'+(activeGroup===g.name?' active':'');b.innerHTML=`<span>${esc(g.name)}</span><span class="group-count">${g.count.toLocaleString()}</span>`;b.addEventListener('click',()=>{activeGroup=activeGroup===g.name?'':g.name;page=0;selectedPath='';renderGroups();renderGraph();renderFiles();showGroup(activeGroup||g.name)});groupNav.append(b)}}
function renderGraph(){const w=Math.max(svg.clientWidth,760),cardW=190,cardH=76,gapX=22,gapY=18,cols=Math.max(1,Math.floor((w-32)/(cardW+gapX))),rows=Math.ceil(groupItems.length/cols),h=Math.max(360,rows*(cardH+gapY)+34);svg.setAttribute('viewBox',`0 0 ${w} ${h}`);svg.replaceChildren();const defs=document.createElementNS(NS,'defs'),marker=document.createElementNS(NS,'marker');marker.setAttribute('id','arrow');marker.setAttribute('viewBox','0 0 10 10');marker.setAttribute('refX','9');marker.setAttribute('refY','5');marker.setAttribute('markerWidth','6');marker.setAttribute('markerHeight','6');marker.setAttribute('orient','auto-start-reverse');const tip=document.createElementNS(NS,'path');tip.setAttribute('d','M 0 0 L 10 5 L 0 10 z');tip.setAttribute('fill','#57d6a0');marker.append(tip);defs.append(marker);svg.append(defs);const pos=new Map();groupItems.forEach((g,i)=>pos.set(g.name,{x:16+(i%cols)*(cardW+gapX),y:16+Math.floor(i/cols)*(cardH+gapY)}));
const rel=new Map();for(const e of edges){if(e.kind!=='reference'||e.to.startsWith('missing:'))continue;const a=groupOf(e.from),b=groupOf(e.to);if(a===b||!groups.has(a)||!groups.has(b))continue;const key=a+'\u0000'+b;rel.set(key,(rel.get(key)||0)+1)}
for(const [key,count] of rel){const [aName,bName]=key.split('\u0000'),a=pos.get(aName),b=pos.get(bName);if(!a||!b)continue;const line=document.createElementNS(NS,'line');line.setAttribute('x1',a.x+cardW/2);line.setAttribute('y1',a.y+cardH/2);line.setAttribute('x2',b.x+cardW/2);line.setAttribute('y2',b.y+cardH/2);line.setAttribute('class','edge reference');line.setAttribute('marker-end','url(#arrow)');line.setAttribute('stroke-width',String(Math.min(5,1.3+Math.log2(count+1))));svg.append(line)}
for(const gdata of groupItems){const p=pos.get(gdata.name),g=document.createElementNS(NS,'g');g.setAttribute('class',`group-card ${gdata.docs?'docs':''} ${gdata.tests?'tests':''} ${gdata.assets?'assets':''} ${activeGroup===gdata.name?'selected':''}`);g.setAttribute('tabindex','0');g.setAttribute('role','button');g.setAttribute('aria-label',`${gdata.name}, ${gdata.count} archivos`);const r=document.createElementNS(NS,'rect');r.setAttribute('x',p.x);r.setAttribute('y',p.y);r.setAttribute('width',cardW);r.setAttribute('height',cardH);r.setAttribute('rx',12);const t=document.createElementNS(NS,'text');t.setAttribute('x',p.x+12);t.setAttribute('y',p.y+24);t.textContent=gdata.name.length>25?gdata.name.slice(0,22)+'…':gdata.name;const c=document.createElementNS(NS,'text');c.setAttribute('class','count');c.setAttribute('x',p.x+12);c.setAttribute('y',p.y+44);c.textContent=`${gdata.count.toLocaleString()} archivos · ${gdata.docs} docs · ${gdata.tests} tests`;g.append(r,t,c);const choose=()=>{activeGroup=activeGroup===gdata.name?'':gdata.name;page=0;selectedPath='';renderGroups();renderGraph();renderFiles();showGroup(activeGroup||gdata.name)};g.addEventListener('click',choose);g.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();choose()}});svg.append(g)}
document.querySelector('#scope-note').textContent=edges.length?`${rel.size} vínculos entre áreas`:'agrupación visual por carpeta principal';}
function matchingFiles(){const q=filter.value.trim().toLowerCase(),k=kindFilter.value;return files.filter(n=>(!q||n.path.toLowerCase().includes(q)||n.purpose.toLowerCase().includes(q))&&(!activeGroup||groupOf(n.path)===activeGroup)&&(k==='all'||category(n)===k))}
function renderFiles(){const matches=matchingFiles(),visible=matches.slice(0,(page+1)*pageSize);fileList.replaceChildren();document.querySelector('#result-count').textContent=`${matches.length.toLocaleString()} resultados`;if(!visible.length){fileList.innerHTML='<div class="empty">No hay archivos para este filtro.</div>'}for(const n of visible){const b=document.createElement('button');b.className='file-row'+(selectedPath===n.path?' active':'');const base=n.path.split('/').pop();b.innerHTML=`<span>${esc(base)} <span class="kind">· ${esc(catName[category(n)]||'archivo')}</span></span><small>${esc(n.path)} · ${esc(n.purpose)}</small>`;b.addEventListener('click',()=>{selectedPath=n.path;renderFiles();showFile(n)});fileList.append(b)}more.hidden=visible.length>=matches.length;document.querySelector('#display-status')?.remove();}
function showGroup(name){const g=groups.get(name);if(!g)return;detail.innerHTML=`<h2>${esc(name)}</h2><span class="badge">área del proyecto</span><p>${g.count.toLocaleString()} archivos en esta carpeta principal.</p><h3>Composición</h3><ul><li>${g.code} archivos de código</li><li>${g.docs} documentos</li><li>${g.tests} tests y fixtures</li><li>${g.config} configuraciones</li><li>${g.assets} recursos</li></ul><p>Elige un archivo de la lista para ver su propósito estimado, abrirlo y revisar sus vínculos detectados.</p>`}
function showFile(n){const out=edges.filter(e=>e.from===n.path),inc=edges.filter(e=>e.to===n.path),parent=n.path.includes('/')?n.path.slice(0,n.path.lastIndexOf('/')):'(raíz)',edgeRow=e=>e.to.startsWith('missing:')?`<li><span class="selected-mark">Ruta sin resolver:</span> ${esc(e.to.slice(8))}<br><small>Evidencia: ${esc(e.evidence)}</small></li>`:`<li><a href="${esc(fileHref(e.to))}">${esc(e.to)}</a><br><small>Evidencia: ${esc(e.evidence)}</small></li>`,outLinks=out.length?'<ul>'+out.map(edgeRow).join('')+'</ul>':'<p>No se encontraron referencias salientes.</p>',inLinks=inc.length?'<ul>'+inc.map(e=>`<li><a href="${esc(fileHref(e.from))}">${esc(e.from)}</a><br><small>Evidencia: ${esc(e.evidence)}</small></li>`).join('')+'</ul>':'<p>No se encontraron referencias entrantes.</p>';detail.innerHTML=`<h2>${esc(n.path.split('/').pop())}</h2><span class="badge">${esc(catName[category(n)]||'archivo')}</span><span class="badge">${esc(n.extension)}</span><h3>Ubicación</h3><p>${esc(n.path)}</p><p>Carpeta: ${esc(parent)} · Área: ${esc(groupOf(n.path))}</p><h3>Finalidad estimada</h3><p>${esc(n.purpose)}</p><p><small>Clasificación por nombre y extensión; abre el archivo para confirmar su función.</small></p><p><a href="${esc(fileHref(n.path))}" target="_blank" rel="noopener">Abrir archivo local ↗</a></p><h3>Vínculos salientes (${out.length})</h3>${outLinks}<h3>Vínculos entrantes (${inc.length})</h3>${inLinks}`}
document.querySelector('#clear-group').addEventListener('click',()=>{activeGroup='';selectedPath='';page=0;renderGroups();renderGraph();renderFiles();detail.innerHTML='<h2>Vista general</h2><p>Elige una carpeta, un tipo o un archivo para ver su ubicación y las relaciones detectadas.</p>'});
const zoomBy=factor=>{const b=svg.viewBox.baseVal,w=Math.max(300,b.width*factor),h=Math.max(240,b.height*factor),cx=b.x+b.width/2,cy=b.y+b.height/2;svg.setAttribute('viewBox',`${cx-w/2} ${cy-h/2} ${w} ${h}`)};
document.querySelector('#zoom-in').addEventListener('click',()=>zoomBy(.8));document.querySelector('#zoom-out').addEventListener('click',()=>zoomBy(1.25));document.querySelector('#zoom-reset').addEventListener('click',renderGraph);
svg.addEventListener('wheel',e=>{e.preventDefault();zoomBy(e.deltaY<0?.9:1.1)},{passive:false});let drag=null;svg.addEventListener('pointerdown',e=>{if(e.target.closest('.group-card'))return;drag={x:e.clientX,y:e.clientY,box:{x:svg.viewBox.baseVal.x,y:svg.viewBox.baseVal.y,width:svg.viewBox.baseVal.width,height:svg.viewBox.baseVal.height}};svg.setPointerCapture(e.pointerId)});svg.addEventListener('pointermove',e=>{if(!drag)return;const rect=svg.getBoundingClientRect(),dx=(e.clientX-drag.x)*drag.box.width/rect.width,dy=(e.clientY-drag.y)*drag.box.height/rect.height;svg.setAttribute('viewBox',`${drag.box.x-dx} ${drag.box.y-dy} ${drag.box.width} ${drag.box.height}`)});svg.addEventListener('pointerup',()=>{drag=null});svg.addEventListener('pointercancel',()=>{drag=null});
filter.addEventListener('input',()=>{page=0;renderFiles()});kindFilter.addEventListener('change',()=>{page=0;renderFiles()});more.addEventListener('click',()=>{page++;renderFiles()});window.addEventListener('resize',renderGraph);renderGroups();renderGraph();renderFiles();})();
</script></body></html>
HTML
} > "$OUTPUT"

printf '[project-map] generated %s (%s nodes, %s observed edges)\n' "$OUTPUT" "$(wc -l < "$NODES" | tr -d '[:space:]')" "$(wc -l < "$EDGES" | tr -d '[:space:]')"
