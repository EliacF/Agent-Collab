#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
  cat <<'USAGE'
Uso:
  bash scripts/generate-skill-guide.sh --claude-report FILE --codex-report FILE [--output FILE]

Genera la guía interactiva desde los informes revisados de ambos agentes.
La salida predeterminada es examples/agent-collab-skill.html, relativa al paquete.
Los informes se resuelven desde el directorio actual. No llama modelos ni ejecuta informes.
USAGE
}

fail() {
  local code="$1"; shift
  printf '[generate-skill-guide] ERROR: %s\n' "$*" >&2
  exit "$code"
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PACKAGE_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
TEMPLATE="$PACKAGE_ROOT/templates/agent-collab-skill.template.html"
CLAUDE_REPORT=""
CODEX_REPORT=""
OUTPUT="$PACKAGE_ROOT/examples/agent-collab-skill.html"

while (($#)); do
  case "$1" in
    --claude-report) (($# >= 2)) || fail 2 '--claude-report requiere un archivo'; CLAUDE_REPORT="$2"; shift 2 ;;
    --codex-report) (($# >= 2)) || fail 2 '--codex-report requiere un archivo'; CODEX_REPORT="$2"; shift 2 ;;
    --output) (($# >= 2)) || fail 2 '--output requiere un archivo'; OUTPUT="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) fail 2 "argumento desconocido: $1" ;;
  esac
done

[[ -n "$CLAUDE_REPORT" ]] || fail 2 '--claude-report es obligatorio'
[[ -n "$CODEX_REPORT" ]] || fail 2 '--codex-report es obligatorio'

check_report() {
  local label="$1" path="$2" size
  [[ -f "$path" && ! -L "$path" ]] || fail 3 "el informe de $label debe ser un archivo regular, no symlink: $path"
  [[ -s "$path" ]] || fail 3 "el informe de $label está vacío: $path"
  size="$(wc -c < "$path" | tr -d '[:space:]')"
  [[ "$size" =~ ^[0-9]+$ ]] && (( size <= 12288 )) || fail 3 "el informe de $label supera 12 KB: $path"
}
canonical_file() {
  local parent
  parent="$(cd -- "$(dirname -- "$1")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$parent" "$(basename -- "$1")"
}
check_report Claude "$CLAUDE_REPORT"
check_report Codex "$CODEX_REPORT"

CLAUDE_REPORT="$(canonical_file "$CLAUDE_REPORT")" || fail 3 'no se pudo resolver el informe de Claude'
CODEX_REPORT="$(canonical_file "$CODEX_REPORT")" || fail 3 'no se pudo resolver el informe de Codex'
[[ "$CLAUDE_REPORT" != "$CODEX_REPORT" ]] || fail 3 'los informes de Claude y Codex deben ser archivos distintos'

[[ -f "$TEMPLATE" && ! -L "$TEMPLATE" ]] || fail 4 "template no encontrado o inseguro: $TEMPLATE"
TEMPLATE="$(canonical_file "$TEMPLATE")" || fail 4 'no se pudo resolver el template'

OUTPUT_DIR="$(dirname -- "$OUTPUT")"
OUTPUT_NAME="$(basename -- "$OUTPUT")"
[[ -d "$OUTPUT_DIR" && ! -L "$OUTPUT_DIR" ]] || fail 3 "el directorio de salida debe existir y no ser symlink: $OUTPUT_DIR"
parent_check="$OUTPUT_DIR"
while [[ "$parent_check" != . && "$parent_check" != / && -n "$parent_check" ]]; do
  [[ ! -L "$parent_check" ]] || fail 3 "la ruta de salida atraviesa un directorio symlink: $parent_check"
  parent_check="$(dirname -- "$parent_check")"
done
OUTPUT_DIR="$(cd -- "$OUTPUT_DIR" && pwd -P)"
OUTPUT="$OUTPUT_DIR/$OUTPUT_NAME"
[[ ! -L "$OUTPUT" ]] || fail 3 "la salida no puede ser symlink: $OUTPUT"
if [[ -e "$OUTPUT" && ! -f "$OUTPUT" ]]; then fail 3 "la salida existente no es un archivo regular: $OUTPUT"; fi

for input in "$CLAUDE_REPORT" "$CODEX_REPORT" "$TEMPLATE"; do
  [[ "$(canonical_file "$OUTPUT")" != "$(canonical_file "$input")" ]] || fail 3 "la salida no puede sobrescribir un informe o el template: $input"
done

count_marker() {
  awk -v marker="$1" '{ line=$0; while ((at=index(line, marker)) > 0) { count++; line=substr(line, at+length(marker)); } } END { print count+0 }' "$TEMPLATE"
}
[[ "$(count_marker '__CLAUDE_REPORT__')" == 1 ]] || fail 4 'el template debe contener exactamente un marcador __CLAUDE_REPORT__'
[[ "$(count_marker '__CODEX_REPORT__')" == 1 ]] || fail 4 'el template debe contener exactamente un marcador __CODEX_REPORT__'

TMP_FILE="$(mktemp "$OUTPUT_DIR/.generate-skill-guide.XXXXXX")" || fail 3 'no se pudo crear el archivo temporal de salida'
CLAUDE_ESCAPED="$TMP_FILE.claude"
CODEX_ESCAPED="$TMP_FILE.codex"
cleanup() { rm -f -- "$TMP_FILE" "$CLAUDE_ESCAPED" "$CODEX_ESCAPED"; }
trap cleanup EXIT

escape_html() {
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' -e "s/'/\\&\#39;/g" "$1"
}
escape_html "$CLAUDE_REPORT" > "$CLAUDE_ESCAPED"
escape_html "$CODEX_REPORT" > "$CODEX_ESCAPED"

awk -v claude_file="$CLAUDE_ESCAPED" -v codex_file="$CODEX_ESCAPED" '
  function emit(file, line) {
    while ((getline line < file) > 0) print line
    close(file)
  }
  {
    if (index($0, "__CLAUDE_REPORT__")) {
      at = index($0, "__CLAUDE_REPORT__")
      printf "%s", substr($0, 1, at - 1)
      emit(claude_file)
      printf "%s\n", substr($0, at + length("__CLAUDE_REPORT__"))
      next
    }
    if (index($0, "__CODEX_REPORT__")) {
      at = index($0, "__CODEX_REPORT__")
      printf "%s", substr($0, 1, at - 1)
      emit(codex_file)
      printf "%s\n", substr($0, at + length("__CODEX_REPORT__"))
      next
    }
    print
  }
' "$TEMPLATE" > "$TMP_FILE" || fail 4 'falló el renderizado del template'

if grep -Fq '__CLAUDE_REPORT__' "$TMP_FILE" || grep -Fq '__CODEX_REPORT__' "$TMP_FILE"; then
  fail 4 'el HTML resultante contiene marcadores sin sustituir'
fi
chmod 644 "$TMP_FILE" || fail 3 'no se pudieron establecer permisos de lectura en la guía'
mv -f -- "$TMP_FILE" "$OUTPUT" || fail 3 "no se pudo publicar atómicamente la guía: $OUTPUT"
rm -f -- "$CLAUDE_ESCAPED" "$CODEX_ESCAPED"
trap - EXIT
printf '[generate-skill-guide] guía interactiva creada: %s\n' "$OUTPUT"
