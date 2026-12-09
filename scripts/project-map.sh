#!/usr/bin/env bash
set -Eeuo pipefail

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
INSTALLER="$ROOT/scripts/install.sh"
: > "$TMP/install-features"
if [[ -f "$INSTALLER" ]]; then
  grep -Fq 'install_skill ".claude/skills/agent-collab/SKILL.md"' "$INSTALLER" && echo 'skills' >> "$TMP/install-features" || true
  grep -Fq 'BRIDGE_SOURCE="$PACKAGE_ROOT/scripts/bridge.sh"' "$INSTALLER" && echo 'bridge' >> "$TMP/install-features" || true
  grep -Fq 'for TOOL in preflight.sh design-check.sh project-map.sh configure-project.sh' "$INSTALLER" && echo 'tools' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/scripts/validate.sh"' "$INSTALLER" && echo 'validate' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/templates/token-saver.conf"' "$INSTALLER" && echo 'token' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/templates/state/$name"' "$INSTALLER" && echo 'state' >> "$TMP/install-features" || true
  grep -Fq 'copy_if_missing "$PACKAGE_ROOT/integrations/$name"' "$INSTALLER" && echo 'integrations' >> "$TMP/install-features" || true
  grep -Fq 'MAP_OUTPUT="$TARGET/.agent-collab/PROJECT_MAP.html"' "$INSTALLER" && echo 'map' >> "$TMP/install-features" || true
  grep -Fq -- '--output FILE' "$ROOT/scripts/preflight.sh" 2>/dev/null && echo 'preflight-output' >> "$TMP/install-features" || true
fi
: > "$NODES"
: > "$EDGES"
add_node() {
  local kind="$1" path="$2"
  if grep -Fqx "$(printf '%s\t%s' "$kind" "$path")" "$NODES"; then return 0; fi
  printf '%s\t%s\n' "$kind" "$path" >> "$NODES"
}
add_edge() { printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$EDGES"; }
installed_source_for() {
  local destination="$1" name="${1##*/}"
  [[ -f "$INSTALLER" ]] || return 1
  case "$destination" in
    .claude/skills/agent-collab/SKILL.md|.agents/skills/agent-collab/SKILL.md)
      grep -Fq 'skills' "$TMP/install-features" && grep -Fq "install_skill \"$destination\"" "$INSTALLER" && [[ -f "$ROOT/skills/agent-collab/SKILL.md" ]] && printf 'skills/agent-collab/SKILL.md' ;;
    .agent-collab/bin/bridge.sh)
      grep -Fq 'bridge' "$TMP/install-features" && [[ -f "$ROOT/scripts/bridge.sh" ]] && printf 'scripts/bridge.sh' ;;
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
  \( -type d \( -name .git -o -name .agent-collab -o -name .ssh -o -iname '*secret*' -o -iname '*credential*' -o -name node_modules -o -name vendor -o -name target -o -name dist -o -name build -o -name .venv -o -name venv -o -name __pycache__ \) -prune \) -o \
  \( -type f ! -iname '.env*' ! -iname '*.pem' ! -iname '*.key' ! -iname 'id_rsa*' ! -iname '*secret*' ! -iname '*credential*' -print0 \) |
  while IFS= read -r -d '' absolute; do
    relative="${absolute#"$ROOT"/}"
    # TSV/HTML graph data cannot represent control characters safely.
    [[ "$relative" != *$'\t'* && "$relative" != *$'\n'* ]] || continue
    add_node file "$relative"
    directory="$(dirname -- "$relative")"
    while [[ "$directory" != . ]]; do
      add_node directory "$directory"
      add_edge "$directory" "$relative" contains 'filesystem hierarchy'
      directory="$(dirname -- "$directory")"
    done
  done

# Extract only explicit repository-relative path literals from text-like files.
# An unresolved literal is a review signal, not proof of a runtime defect.
cp "$NODES" "$TMP/source-nodes.tsv"
while IFS=$'\t' read -r kind source; do
  [[ "$kind" == file ]] || continue
  case "$source" in
    *.md|*.sh|*.bash|*.yml|*.yaml|*.json|*.toml|*.rs|*.py|*.js|*.jsx|*.ts|*.tsx|*.go|*.java|*.html|*.css|*.xml) ;;
    *) continue ;;
  esac
  absolute="$ROOT/$source"
  path_regex='([[:alnum:]_.-]+/)+[[:alnum:]_.-]+\.(sh|bash|md|yml|yaml|json|toml|rs|py|js|jsx|ts|tsx|go|java|html|css|xml)'
  while IFS=: read -r line source_line; do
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
  done < <(grep -nE "$path_regex" "$absolute" 2>/dev/null || true)
done < "$TMP/source-nodes.tsv"

sort -u "$NODES" -o "$NODES"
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
html() { sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' -e "s/'/\&#39;/g"; }

{
  cat <<'HTML'
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Mapa interactivo del proyecto</title>
<style>
:root{color-scheme:dark;--bg:#10151d;--panel:#19222d;--line:#344354;--text:#e7edf4;--muted:#aab8c7;--good:#58c99a;--warn:#f0bb58;--accent:#8ac8ff}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:14px/1.5 system-ui,sans-serif}header{padding:18px 24px;border-bottom:1px solid var(--line);background:#141c26;position:sticky;top:0;z-index:2}h1{font-size:20px;margin:0 0 4px}p{margin:4px 0;color:var(--muted)}main{display:grid;grid-template-columns:minmax(0,1.7fr) minmax(280px,1fr);gap:14px;padding:14px}.panel{background:var(--panel);border:1px solid var(--line);border-radius:10px;overflow:hidden}.toolbar{padding:10px;border-bottom:1px solid var(--line)}input{width:100%;padding:9px 11px;background:#0f151c;border:1px solid var(--line);border-radius:7px;color:var(--text)}svg{display:block;width:100%;min-height:440px;background:#111821}.node rect{fill:#202d3a;stroke:#71849a;stroke-width:1.5}.node.directory rect{stroke:var(--accent)}.node.unresolved rect{fill:#3a2818;stroke:var(--warn);stroke-dasharray:5 3}.node text{fill:var(--text);font:12px system-ui}.edge{stroke:#65778a;stroke-width:1.3;opacity:.65}.edge.reference{stroke:var(--good)}.edge.unresolved{stroke:var(--warn);stroke-dasharray:5 4}.edge.contains{stroke:#607b98;opacity:.35}.selected rect{stroke:#fff;stroke-width:3}.details{padding:12px;max-height:70vh;overflow:auto}.details h2{font-size:16px;margin:0 0 8px;overflow-wrap:anywhere}.details h3{font-size:13px;margin:14px 0 4px}.details li{margin:5px 0;color:var(--muted);overflow-wrap:anywhere}.badge{display:inline-block;border:1px solid var(--line);border-radius:999px;padding:2px 8px;margin:0 4px 4px 0;color:var(--muted)}.note{padding:10px 12px;border-top:1px solid var(--line);font-size:12px;color:var(--muted)}@media(max-width:850px){main{grid-template-columns:1fr}header{position:static}svg{min-height:360px}}
 .node.expected rect{fill:#2c2340;stroke:#c0a3ff;stroke-dasharray:2 2}.node.file.unlinked rect{fill:#20262d;stroke:#59616b}.edge.generates{stroke:#c0a3ff}
 </style></head><body>
<header><h1>Mapa interactivo del proyecto</h1><p>Estructura real de archivos y referencias literales observadas. Selecciona un nodo para ver la evidencia.</p><div id="stats"></div></header>
<main><section class="panel"><div class="toolbar"><input id="filter" type="search" placeholder="Filtrar nodos por ruta…"></div><svg id="graph" role="img" aria-label="Componentes del proyecto y conexiones observadas"></svg><div class="note">Azul: contención en carpetas. Verde: una ruta literal que resuelve a un archivo. Violeta: artefacto creado por el instalador. Ámbar discontinuo: ruta literal sin resolver; revísala antes de llamarla rota.</div></section><aside class="panel"><div class="details" id="details"><h2>Inventario del proyecto</h2><p>Selecciona un nodo del diagrama.</p></div></aside></main>
<ul id="nodes" hidden>
HTML
  while IFS=$'\t' read -r kind path; do
    printf '<li class="node-data" data-kind="%s" data-path="%s">%s</li>\n' "$(printf '%s' "$kind" | html)" "$(printf '%s' "$path" | html)" "$(printf '%s' "$path" | html)"
  done < "$NODES"
  printf '</ul><ul id="edges" hidden>\n'
  while IFS=$'\t' read -r from to kind evidence; do
    printf '<li data-from="%s" data-to="%s" data-kind="%s" data-evidence="%s"></li>\n' \
      "$(printf '%s' "$from" | html)" "$(printf '%s' "$to" | html)" "$(printf '%s' "$kind" | html)" "$(printf '%s' "$evidence" | html)"
  done < "$EDGES"
  printf '</ul><section class="panel" style="margin:0 14px 14px;padding:14px"><h2>Revisión independiente</h2>\n'
  if [[ -n "$REVIEW_REPORT" ]]; then
    printf '<pre style="white-space:pre-wrap;overflow-wrap:anywhere;color:var(--muted)">%s</pre>\n' "$(html < "$REVIEW_REPORT")"
  else
    printf '<p>Este mapa todavía no tiene una revisión independiente de Claude.</p>\n'
  fi
  cat <<'HTML'
<script>
(()=>{const NS='http://www.w3.org/2000/svg',svg=document.querySelector('#graph'),detail=document.querySelector('#details'),filter=document.querySelector('#filter');
const nodes=[...document.querySelectorAll('#nodes li')].map(e=>({path:e.dataset.path,kind:e.dataset.kind}));
const edges=[...document.querySelectorAll('#edges li')].map(e=>({...e.dataset}));
document.querySelector('#stats').innerHTML=`<span class="badge">${nodes.length} nodos</span><span class="badge">${edges.length} conexiones observadas</span><span class="badge">${edges.filter(e=>e.kind==='reference'&&e.to.startsWith('missing:')).length} rutas sin resolver</span>`;
const esc=(x)=>x.replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function render(){const q=filter.value.toLowerCase(),visible=nodes.filter(n=>n.path.toLowerCase().includes(q));const shown=new Set(visible.map(n=>n.path));const w=Math.max(svg.clientWidth,760),cols=Math.max(1,Math.floor(w/210)),rowH=82,cellW=w/cols,h=Math.max(440,Math.ceil(visible.length/cols)*rowH+30);svg.setAttribute('viewBox',`0 0 ${w} ${h}`);svg.replaceChildren();const pos=new Map();visible.forEach((n,i)=>pos.set(n.path,{x:(i%cols)*cellW+12,y:Math.floor(i/cols)*rowH+12}));
for(const e of edges){if(!shown.has(e.from)||!shown.has(e.to))continue;const a=pos.get(e.from),b=pos.get(e.to);if(!a||!b)continue;const line=document.createElementNS(NS,'line');line.setAttribute('x1',a.x+88);line.setAttribute('y1',a.y+24);line.setAttribute('x2',b.x+88);line.setAttribute('y2',b.y+24);line.setAttribute('class',`edge ${e.kind} ${e.to.startsWith('missing:')?'unresolved':''}`);svg.append(line)}
for(const n of visible){const p=pos.get(n.path),g=document.createElementNS(NS,'g');g.setAttribute('class',`node ${n.kind}`);g.setAttribute('tabindex','0');g.setAttribute('role','button');g.setAttribute('aria-label',n.path);g.dataset.path=n.path;const r=document.createElementNS(NS,'rect');r.setAttribute('x',p.x);r.setAttribute('y',p.y);r.setAttribute('width',176);r.setAttribute('height',48);r.setAttribute('rx',7);const t=document.createElementNS(NS,'text');t.setAttribute('x',p.x+9);t.setAttribute('y',p.y+29);t.textContent=n.path.length>23?'…'+n.path.slice(-22):n.path;g.append(r,t);g.addEventListener('click',()=>select(n.path,g));g.addEventListener('keydown',e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();select(n.path,g)}});svg.append(g)}
}
function select(path,g){document.querySelectorAll('.node.selected').forEach(n=>n.classList.remove('selected'));g.classList.add('selected');const out=edges.filter(e=>e.from===path),inc=edges.filter(e=>e.to===path),node=nodes.find(n=>n.path===path),types={file:'archivo',directory:'carpeta',expected:'artefacto previsto de instalación',unresolved:'referencia sin resolver'},edgeTypes={contains:'contiene',reference:'referencia textual',generates:'se genera desde'};let state='sin conexión textual observada · runtime sin verificar';if(node?.kind==='unresolved'||path.startsWith('missing:'))state='ruta literal sin resolver · revisar';else if(node?.kind==='expected')state='artefacto previsto de instalación';else if(out.some(e=>e.to.startsWith('missing:')))state='menciona ruta sin resolver · revisar';else if([...out,...inc].some(e=>e.kind==='reference'||e.kind==='generates'))state='conexión textual observada';detail.innerHTML=`<h2>${esc(path)}</h2><span class="badge">${esc(types[node?.kind||'file'])}</span><span class="badge">${esc(state)}</span><h3>Conexiones salientes (${out.length})</h3>${out.length?'<ul>'+out.map(e=>`<li>${esc(edgeTypes[e.kind]||e.kind)} → ${esc(e.to)}<br><small>Evidencia: ${esc(e.evidence)}</small></li>`).join('')+'</ul>':'<p>El análisis no observó conexiones salientes.</p>'}<h3>Conexiones entrantes (${inc.length})</h3>${inc.length?'<ul>'+inc.map(e=>`<li>${esc(e.from)} → ${esc(edgeTypes[e.kind]||e.kind)}<br><small>Evidencia: ${esc(e.evidence)}</small></li>`).join('')+'</ul>':'<p>El análisis no observó conexiones entrantes.</p>'}`}
filter.addEventListener('input',render);window.addEventListener('resize',render);render();})();
</script></body></html>
HTML
} > "$OUTPUT"

printf '[project-map] generated %s (%s nodes, %s observed edges)\n' "$OUTPUT" "$(wc -l < "$NODES" | tr -d '[:space:]')" "$(wc -l < "$EDGES" | tr -d '[:space:]')"
