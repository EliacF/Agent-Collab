# Agent-Collab v4.3.0

[![Validate Agent-Collab](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml/badge.svg)](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-4.3.0-blue)
![Installer](https://img.shields.io/badge/installer-Bash-informational)

**Repositorio:** [github.com/EliacF/Agent-Collab](https://github.com/EliacF/Agent-Collab)

Agent-Collab es un protocolo y conjunto de herramientas locales para Claude Code y Codex. Su objetivo es construir la solución correcta, no aceptar la primera idea por cortesía: descubre el proyecto, cuestiona premisas, diseña el comportamiento y los contratos, escribe tests antes del código y utiliza una contraparte independiente para revisar decisiones y cambios.

La comunicación automática usa los CLI locales y sus sesiones guardadas. No necesita claves API cuando se reutiliza el login de suscripción. No conecta transcripciones privadas entre sesiones ni puede despertar una aplicación Desktop que no exponga un CLI o integración local.

## Qué aporta la v4.3

- **Anticomplacencia:** separa problema, objetivo y solución sugerida; comprueba premisas y recomienda alternativas con evidencia.
- **No programar a ciegas:** las tareas `STANDARD` y `HIGH-RISK` necesitan un diseño completo `READY` antes de delegar tests o implementación.
- **Preflight automático:** reconoce manifests, estructura, indicios de frontend/backend, tests y estado Git sin ejecutar el proyecto ni leer secretos.
- **Frontend solo cuando corresponde:** las capacidades visibles para personas necesitan un flujo de interfaz; APIs, workers y procesos de fondo no reciben una UI artificial.
- **Contratos antes de paralelizar:** backend y frontend acuerdan API, tipos, eventos y estados antes de dividir el trabajo.
- **Test-First por capas:** dominio, API/contrato, UI, integración y end-to-end según el impacto real.
- **Bridge bidireccional:** Claude Code CLI puede invocar Codex CLI y Codex CLI puede invocar Claude Code CLI.
- **Control de permisos:** auditoría y planificación en solo lectura; tests e implementación requieren `--allow-write`.
- **Automatización acotada:** máximo dos rondas, bloqueo de llamadas anidadas y concurrencia, watcher limitado y fallback manual.
- **TOKEN SAVER ECO:** fija modelos económicos para Claude/Codex, reasoning/effort bajo, una ronda, contexto compacto y agentes secundarios Codex desactivados.
- **Mapa local interactivo:** la instalación crea `.agent-collab/PROJECT_MAP.html`; `configure-project.sh` añade una revisión Claude en una llamada ECO de solo lectura y muestra el estado si falta autenticación.
- **Bloqueo de modelos caros:** ECO rechaza modelos fuera de la lista permitida; BALANCED y UNLOCKED requieren elección explícita.
- **Instalador conservador:** preserva instrucciones y estado existentes; las actualizaciones requieren opciones explícitas y backups.

## Flujo de trabajo

```text
Solicitud desde Claude Code o Codex
             │
             ▼
      Preflight del proyecto
             │
             ▼
     Triage: QUICK / STANDARD / HIGH-RISK
             │
             ▼
   Cuestionar la premisa y definir el problema
             │
             ▼
    Diseño: flujos, arquitectura y criterios
             │
             ▼
 Contratos API/types/eventos + decisión de UI
             │
             ▼
   Revisión de diseño por la contraparte
             │
             ▼
    Tests primero: backend / API / UI / E2E
             │
             ▼
 Implementación por módulos y límites claros
             │
             ▼
    Integración + auditoría independiente
             │
             ▼
 Verificación final y registro de discrepancias
             │
             ▼
 Commit / push / deploy con autorización
```

### Regla frontend/backend

No se crea un frontend por cada backend de forma automática. Primero se identifica quién consume la capacidad:

- Si una persona debe utilizarla, se diseña la pantalla, interacción, estados y conexión al backend.
- Si es una API para otro sistema, un worker o una integración de fondo, puede no haber frontend; el diseño debe explicar por qué.
- Cuando existen ambas capas, se define primero el contrato compartido y después se desarrollan en paralelo con límites de archivos claros.

## Estructura

```text
.
├── skills/agent-collab/SKILL.md              # fuente maestra
├── .claude/skills/agent-collab/SKILL.md      # Claude Code
├── .agents/skills/agent-collab/SKILL.md      # Codex
├── templates/state/                          # DESIGN, HANDOFF, LEDGER, etc.
├── integrations/                              # fragmentos de instrucciones
├── examples/
├── scripts/
│   ├── install.sh
│   ├── sync-skills.sh
│   ├── validate.sh
│   ├── preflight.sh
│   ├── design-check.sh
│   ├── project-map.sh
│   ├── configure-project.sh
│   └── bridge.sh
├── tests/
│   ├── test_installer.sh
│   ├── test_bridge.sh
│   ├── test_design.sh
│   ├── test_map.sh
│   └── test_configure.sh
├── .github/workflows/validate.yml
├── AGENTS.md
├── CLAUDE.md
├── CHANGELOG.md
├── CONTRIBUTING.md
└── SECURITY.md
```

La fuente maestra es `skills/agent-collab/SKILL.md`. Después de editarla, sincroniza las dos copias:

```bash
bash scripts/sync-skills.sh
bash scripts/sync-skills.sh --check
```

## Modo ahorro de tokens

El bridge utiliza **ECO por defecto**. La configuración queda en `.agent-collab/token-saver.conf`:

- Codex: `gpt-6-luna`, modelo que OpenAI describe como su opción más eficiente para tareas focalizadas; reasoning `low`.
- Claude Code: alias `haiku`, effort `low`, con fallback fijado a Haiku.
- Una ronda cruzada por defecto, sin `--watch` ni agentes secundarios Codex.
- Handoff limitado a 12 KB y diseño a 16 KB; Claude queda limitado a 3 turnos en lectura y 4 en escritura.
- Si el archivo de configuración solicita un modelo fuera de la lista ECO, el bridge falla antes de invocar el CLI.

Modos disponibles:

| Modo | Política |
|---|---|
| `ECO` | Predeterminado; modelos y esfuerzos fijados, una ronda y contexto pequeño |
| `BALANCED` | Codex Luna, GPT-6.1 Sol/Terra o GPT-6.2 Sol low/medium; Claude Haiku/Sonnet low/medium; hasta dos rondas si se piden |
| `UNLOCKED` | Desbloqueo manual para otros modelos y niveles de esfuerzo |

Ejemplo para permitir Sonnet y dos rondas: cambia `TOKEN_MODE=BALANCED`, `CLAUDE_MODEL=sonnet` y `MAX_ROUNDS=2` en `.agent-collab/token-saver.conf`, manteniendo `CLAUDE_EFFORT=low`. Para un despacho puntual, añade `--token-mode BALANCED --max-rounds 2`. Para desactivar expresamente la lista de modelos permitidos, utiliza `--token-mode UNLOCKED`.

**Límite importante:** ECO fija el modelo, reduce razonamiento y contexto y limita llamadas del bridge; no establece un techo exacto universal de tokens o de coste. El consumo final también depende del código y los archivos que haya que inspeccionar y de las tarifas del proveedor. La protección se aplica a los despachos realizados mediante el bridge, no a sesiones Claude/Codex iniciadas manualmente fuera de él.

## Requisitos

- Bash y utilidades estándar (`cp`, `cmp`, `grep`, `awk`, `sed`, `mktemp`, `date`).
- Git es recomendable para obtener estado y metadatos de cambios.
- Para bridge automático: `codex` y/o `claude` instalados en el mismo entorno y autenticados con sus sesiones locales.
- Codex usa `codex login` y el acceso de ChatGPT; Claude Code usa `claude auth login` y la sesión claude.ai.
- No se instalan dependencias pesadas ni se requieren API keys al reutilizar esas sesiones.

Las pruebas del paquete usan CLIs simulados; no consumen uso de las suscripciones. No equivalen a una prueba real de extremo a extremo con cuentas autenticadas.

## Instalación

```bash
git clone https://github.com/EliacF/Agent-Collab.git
cd Agent-Collab
bash scripts/install.sh --target /ruta/al/proyecto
```

Para configurar y pedir la revisión cruzada inicial del mapa:

```bash
bash scripts/configure-project.sh --target /ruta/al/proyecto
```

El instalador genera un HTML offline a partir del árbol de archivos y rutas literales verificables. El orquestador envía un único handoff compacto a Claude Code en modo plan/solo lectura con ECO, y adjunta su respuesta al mapa. Si Claude no está instalado o autenticado, conserva el diagrama y registra la revisión como pendiente; no finge que Codex y Claude lo validaron. Reabrir o regenerar el HTML no llama modelos.

El mapa distingue jerarquía de carpetas, referencias literales resueltas y rutas literales sin resolver. Una ruta sin referencia textual no demuestra que un componente esté desconectado en runtime; el mapa no ejecuta el proyecto ni interpreta todas las formas de imports dinámicos. Trata los casos sin aristas como “sin conexión observada” y compruébalos en la revisión.

Instalar en el directorio actual:

```bash
bash scripts/install.sh --target .
```

Simular la instalación sin escribir:

```bash
bash scripts/install.sh --target /ruta/al/proyecto --dry-run
```

El instalador crea Skills, instrucciones breves, plantillas y helpers si faltan. Nunca sobrescribe `CLAUDE.md`, `AGENTS.md` ni el estado de trabajo existentes. Las Skills distintas se dejan en `incoming/` salvo `--update-skills`; el bridge requiere `--update-bridge`; preflight/design-check requieren `--update-tools`. Cada actualización explícita conserva una copia anterior.

### Actualizar una instalación existente

```bash
bash scripts/install.sh \
  --target /ruta/al/proyecto \
  --update-skills \
  --update-bridge \
  --update-tools
```

Revisa antes los backups y las instrucciones propias del proyecto.

## Uso: diseño antes de código

### 1. Descubrir el proyecto

```bash
bash .agent-collab/bin/preflight.sh \
  --dir . \
  --output .agent-collab/PREFLIGHT.md
```

El informe identifica señales de stack, frontend/backend, contratos, tests y estado Git. No ejecuta comandos de build ni abre `.env` o secretos. Puede incluir la ruta local, la rama y el número de cambios; se guarda como archivo ignorado por Git. Comprueba los archivos reales antes de concluir la arquitectura.

### 2. Completar el diseño

Rellena `.agent-collab/DESIGN.md` con:

- Problema y resultado esperado.
- Evidencia del código actual.
- Usuarios y flujos.
- Criterios de aceptación.
- Arquitectura y límites.
- Backend y contratos API.
- Frontend/UI o motivo explícito por el que no aplica.
- Plan de tests Test-First.
- Riesgos, alternativas y fases.

El diseño comienza como `DRAFT`. Solo cuando esté contrastado y listo se cambia a `Estado: READY` dentro de la sección `Decisión y estado`.

Validarlo:

```bash
bash .agent-collab/bin/design-check.sh \
  --file .agent-collab/DESIGN.md \
  --mode STANDARD
```

El gate comprueba la estructura y que el estado sea `READY`; no demuestra por sí solo que la arquitectura sea buena. La revisión de contenido la realizan el agente responsable y la contraparte cuando corresponda.

### 3. Invocar la contraparte

Claude Code → Codex:

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role plan --mode STANDARD --round 1
```

Codex → Claude Code:

```bash
bash .agent-collab/bin/bridge.sh \
  --to claude --role plan --mode STANDARD --round 1
```

El rol `plan` debe cuestionar premisas, revisar arquitectura, contratos, criterios y necesidad de UI. El agente principal resuelve las discrepancias con evidencia y actualiza el diseño.

### 4. Tests e implementación

Para tareas `STANDARD` y `HIGH-RISK`, el bridge bloquea `test` e `implement` si `DESIGN.md` no está completo y `READY`.

Tests (escritura solo en tests/fixtures):

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role test --allow-write --mode STANDARD --round 1
```

Implementación:

```bash
bash .agent-collab/bin/bridge.sh \
  --to claude --role implement --allow-write --mode STANDARD --round 1
```

El CLI destino recibe el handoff y el diseño, además de metadatos Git. No recibe por defecto el diff completo. Inspecciona el diff real en el workspace. Backend y frontend deben seguir el mismo contrato compartido.

### 5. Auditoría final

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role audit --mode STANDARD --round 1
```

La revisión independiente debe listar veredicto, hallazgos con archivo/línea, evidencia y pruebas ejecutadas/no ejecutadas. Máximo dos rondas por desacuerdo.

## Roles y permisos

| Rol | Acceso | Propósito |
|---|---|---|
| `plan` | Solo lectura | Cuestionar la idea y proponer diseño/alternativas |
| `audit` | Solo lectura | Revisar diff y entregar hallazgos independientes |
| `test` | `--allow-write` obligatorio | Crear/ejecutar pruebas sin modificar módulos de producción |
| `implement` | `--allow-write` obligatorio | Implementar el scope definido por el diseño |

Codex usa sandbox `read-only` para plan/audit y `workspace-write` con aprobaciones `on-request` para tareas con escritura. Claude Code usa modo `plan` para lectura y `acceptEdits` con prompts no aprobados denegados para escritura. No se usa YOLO ni se salta el sandbox.

**Advertencia Codex:** si el proyecto ya es de confianza, puede cargar `.codex/config.toml` y MCP del proyecto. Esos servidores pueden ejecutar acciones fuera del sandbox. Revisa esa configuración antes de usar el bridge. En Claude, el bridge restringe fuentes de configuración y desactiva MCP del proyecto; revisa también los permisos de usuario.

## Rondas y watcher

El límite por tarea es de dos rondas:

```bash
bash .agent-collab/bin/bridge.sh \
  --to claude --role audit --mode STANDARD --round 2 --max-rounds 2
```

Watcher acotado:

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role audit --watch \
  --watch-interval 2 --watch-timeout 900 --max-rounds 2
```

El watcher observa cambios de `HANDOFF.md` y requiere CLI instalado y autenticado. No puede abrir aplicaciones Desktop puras. Si no encuentra la CLI, devuelve el código `3` y conserva el handoff para transferencia manual.

## Scripts y validación

```bash
bash scripts/sync-skills.sh --check
bash scripts/validate.sh --tests
```

El validador comprueba metadatos de Skill, sincronización Claude/Codex, sintaxis Bash, instalación conservadora, diseño, preflight y bridge usando CLIs simulados. No certifica que las sesiones reales de Claude/Codex estén autenticadas ni que la aplicación del usuario pase sus propios tests.

## Estado compartido

| Archivo | Función |
|---|---|
| `.agent-collab/PREFLIGHT.md` | Inventario técnico ligero generado por preflight |
| `.agent-collab/DESIGN.md` | Diseño y contratos de una tarea en curso |
| `.agent-collab/HANDOFF.md` | Transferencia activa entre agentes |
| `.agent-collab/CHECKPOINT.md` | Reanudación de trabajo abierto |
| `.agent-collab/MAPA_CODIGO.md` | Rutas y símbolos relevantes |
| `.agent-collab/LEDGER.md` | Decisiones, discrepancias y verificación |

No guardes secretos, tokens, `.env`, dumps ni datos personales en estos archivos.

## Seguridad y límites

- La Skill guía al agente, pero no sustituye permisos, sandbox, CI ni revisión humana.
- Una auto-revisión no es una auditoría independiente.
- El bridge reutiliza sesiones locales y no crea ni almacena API keys.
- La automatización CLI no comparte transcripciones privadas ni puede controlar Desktop sin una interfaz de automatización real.
- Ningún `git push`, despliegue u operación destructiva ocurre sin autorización explícita.
- Revisa scripts, instrucciones, MCP y hooks antes de ejecutar agentes en un repositorio no confiable.

## Contribuir

Consulta [CONTRIBUTING.md](CONTRIBUTING.md). Edita la Skill maestra, ejecuta `bash scripts/sync-skills.sh` y valida con `bash scripts/validate.sh --tests`.

## Licencia

No se ha añadido una licencia. Decide y añade una licencia antes de permitir reutilización pública; publicar el código no concede automáticamente derechos de reutilización.
