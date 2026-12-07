# Agent-Collab v4

[![Validate Agent-Collab](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml/badge.svg)](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-4.0.0-blue)
![Shell](https://img.shields.io/badge/installer-Bash-informational)

**Repositorio oficial:** [github.com/EliacF/Agent-Collab](https://github.com/EliacF/Agent-Collab)


**Flujo de ingeniería eficiente entre Claude Code y Codex.** Contexto bajo demanda, Test-First, auditoría independiente, handoffs compactos y protección de Git.

> Agent-Collab es un conjunto de Skills, instrucciones breves, plantillas y scripts locales. No conecta automáticamente dos suscripciones o sesiones, no necesita claves de API y no sustituye los permisos, tests, CI ni revisión humana del proyecto.

## Qué mejora la v4

- **Contexto bajo demanda:** no obliga a leer todos los documentos de estado en cada tarea.
- **Una Skill, dos agentes:** una fuente maestra sincronizada con los directorios de Skills de Claude Code y Codex.
- **Tres modos de trabajo:** `QUICK`, `STANDARD` y `HIGH-RISK`, según alcance e impacto.
- **Verificación proporcional:** primero pruebas focalizadas; suite completa solo cuando aporta valor por alcance o riesgo.
- **Test-First sin trampas:** pruebas antes de implementar cambios de comportamiento; nunca se debilitan para esconder fallos.
- **Auditoría independiente:** el autor no se declara revisor independiente de su propio cambio.
- **Handoff compacto:** contexto suficiente para auditar, sin copiar el repositorio entero.
- **Estado mínimo:** checkpoint, handoff, mapa y ledger se consultan y actualizan solo cuando sirven.
- **Instalador conservador:** preserva instrucciones y registros existentes; las Skills se actualizan con backup y consentimiento explícito.
- **Sin dependencias de aplicación:** scripts Bash y utilidades estándar.

## Diseño

```text
Solicitud
   │
   ▼
Contexto bajo demanda ──► Git + instrucciones + archivos relacionados
   │
   ▼
Triage ──► QUICK / STANDARD / HIGH-RISK
   │
   ▼
Contrato y tests previos (si cambia comportamiento)
   │
   ▼
Cambio mínimo y nativo
   │
   ▼
Verificación focalizada + revisión del diff
   │
   ├──► Handoff a la contraparte (cuando esté disponible)
   │
   ▼
Estado mínimo: ledger / checkpoint / mapa
   │
   ▼
Commit / push / deploy solo con permisos y aprobación
```

## Estructura

```text
.
├── skills/agent-collab/SKILL.md              # fuente maestra
├── .claude/skills/agent-collab/SKILL.md      # Claude Code
├── .agents/skills/agent-collab/SKILL.md      # Codex
├── templates/state/                          # archivos iniciales .agent-collab/
├── integrations/                              # fragmentos para instrucciones existentes
├── examples/
├── scripts/
│   ├── install.sh
│   ├── sync-skills.sh
│   └── validate.sh
├── tests/test_installer.sh
├── .github/
│   ├── ISSUE_TEMPLATE/                      # Bug y feature request
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── workflows/validate.yml
├── AGENTS.md
├── CLAUDE.md
├── CHANGELOG.md
├── CONTRIBUTING.md
└── SECURITY.md
```

La fuente maestra está en `skills/agent-collab/SKILL.md`. Ejecuta `bash scripts/sync-skills.sh` tras modificarla. `--check` verifica que las copias de ambos agentes no se hayan desincronizado.

## Requisitos

- Bash.
- `cp`, `cmp`, `grep`, `date`, `mktemp` y utilidades estándar.
- Git es opcional; se usa solo para mostrar el estado del repositorio.
- No se instalan dependencias del proyecto ni se requieren claves de API.

Probado con Bash en un entorno Linux. En macOS y otros entornos POSIX con Bash, revisa el resultado del validador antes de usarlo en un repositorio importante.

## Instalación

### 1. Clona el repositorio

```bash
git clone https://github.com/EliacF/Agent-Collab.git
cd Agent-Collab
```

### 2. Instálalo en el proyecto

Desde la carpeta del paquete:

```bash
bash scripts/install.sh --target /ruta/al/proyecto
```

Para instalar en la carpeta actual:

```bash
bash scripts/install.sh --target .
```

Simula el plan sin escribir archivos:

```bash
bash scripts/install.sh --target /ruta/al/proyecto --dry-run
```

El instalador:
- instala Skills en `.claude/skills/` y `.agents/skills/`;
- crea `CLAUDE.md`, `AGENTS.md` y plantillas de estado solo cuando faltan;
- nunca sobrescribe instrucciones ni estado ya existente;
- deja la nueva Skill en `.agent-collab/incoming/` si encuentra una versión distinta;
- permite actualizar las Skills con `--update-skills`, guardando antes una copia en `.agent-collab/backups/`.

### 3. Actualizar Skills

Primero inspecciona las copias entrantes o el diff. Después, para reemplazar ambas Skills instaladas con copia de seguridad:

```bash
bash scripts/install.sh --target /ruta/al/proyecto --update-skills
```

`CLAUDE.md`, `AGENTS.md` y los registros de estado existentes no se reemplazan. Integra manualmente los fragmentos de `.agent-collab/integrations/` cuando ya tengas instrucciones personalizadas.

## Enlaces del proyecto

- [Repositorio GitHub](https://github.com/EliacF/Agent-Collab)
- [Issues](https://github.com/EliacF/Agent-Collab/issues)
- [Pull requests](https://github.com/EliacF/Agent-Collab/pulls)
- [Ejecuciones de validación](https://github.com/EliacF/Agent-Collab/actions)

## Uso

### Claude Code

La Skill está en `.claude/skills/agent-collab/`. Puedes invocarla con:

```text
/agent-collab Corrige este bug. Inspecciona solo el área afectada, escribe primero una prueba de regresión y no modifiques archivos fuera del scope.
```

### Codex

La Skill está en `.agents/skills/`. Pide a Codex que la use:

```text
Usa la Skill agent-collab. Audita este diff como revisor independiente. Verifica el estado real del repositorio, los criterios de aceptación y los resultados de tests; no confíes solo en el handoff.
```

Ambos agentes deben tener acceso al mismo repositorio para inspeccionar el mismo diff. Si trabajan en sesiones separadas, el traspaso suele ser manual: copia el contenido de `.agent-collab/HANDOFF.md` a la otra sesión o usa una integración que hayas configurado expresamente.

## Modos de trabajo

| Modo | Cuándo | Qué hace |
|---|---|---|
| `QUICK` | Cambio pequeño y reversible | Inspección focalizada, cambio y comprobación específica |
| `STANDARD` | Bug, feature o varios archivos | Criterios, tests previos, cambio, pruebas y revisión |
| `HIGH-RISK` | Seguridad, permisos, datos, migraciones o producción | Análisis de impacto, pruebas específicas, revisión independiente y plan de rollback |

La Skill clasifica además tipo de tarea (`BUG`, `FEATURE`, `REFACTOR`, `SECURITY`, `DOCS`, etc.), prioridad y riesgo. No exige documentación extensa para una tarea trivial.

## Scripts

### Sincronizar Skills del repositorio

```bash
bash scripts/sync-skills.sh
bash scripts/sync-skills.sh --check
```

### Validar paquete o instalación

Desde el paquete:

```bash
bash scripts/validate.sh
bash scripts/validate.sh --tests
```

Para validar un proyecto donde ya está instalado:

```bash
bash scripts/validate.sh --target /ruta/al/proyecto
```

O usa la copia instalada:

```bash
bash .agent-collab/bin/validate.sh .
```

### Qué valida

- Presencia de las Skills de Claude y Codex.
- Metadatos básicos de `SKILL.md`.
- Sincronización de las dos copias y de la fuente maestra cuando exista.
- Sintaxis Bash de los scripts presentes.
- Estado Git, si está disponible.
- Con `--tests`, comportamiento del instalador en un directorio temporal.

El validador no ejecuta la suite del proyecto, no certifica seguridad y no afirma que la auditoría cruzada haya ocurrido.

## Estado compartido

Los archivos se consultan bajo demanda:

| Archivo | Uso |
|---|---|
| `.agent-collab/CHECKPOINT.md` | Reanudar una tarea que quedó abierta |
| `.agent-collab/HANDOFF.md` | Transferir una tarea a otro agente |
| `.agent-collab/MAPA_CODIGO.md` | Localizar archivos/símbolos relevantes |
| `.agent-collab/LEDGER.md` | Decisiones, bloqueos, discrepancias y resultados |

No son una copia del código ni un registro de cada comando. No guardes secretos, `.env`, tokens, datos personales ni dumps de producción. Revisa estos archivos antes de versionarlos en un repositorio público.

## Seguridad y límites reales

- Una Skill instruye al agente; no puede garantizar por sí sola el cumplimiento. Refuerza controles sensibles con permisos, revisión humana y CI.
- La auditoría independiente requiere otra instancia/agente real. La auto-revisión no cuenta como revisión cruzada.
- No se simula una conexión entre cuentas o suscripciones. No se necesita ni se presupone una API key.
- Ningún `git push`, despliegue, operación destructiva o cambio remoto se realiza sin autorización explícita para esa operación.
- Los handoffs y los registros deben excluir secretos y datos sensibles.
- No se deben instalar herramientas ni dependencias automáticamente solo para hacer que el paquete parezca más completo.

## Contribuir

Consulta [CONTRIBUTING.md](CONTRIBUTING.md). Antes de enviar una PR, sincroniza Skills, valida el paquete y ejecuta las pruebas del instalador.

## Licencia

El paquete no declara una licencia todavía. Elige y añade una licencia antes de permitir reutilización pública. No asumas que publicar en GitHub concede automáticamente derechos de reutilización.