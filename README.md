# Agent-Collab v4.4.0

[![Validate Agent-Collab](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml/badge.svg)](https://github.com/EliacF/Agent-Collab/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-4.4.0-blue)
![Installer](https://img.shields.io/badge/installer-Bash-informational)

**Repositorio:** [github.com/EliacF/Agent-Collab](https://github.com/EliacF/Agent-Collab)

Agent-Collab es un protocolo y conjunto de herramientas locales para Claude Code y Codex. En tareas no triviales, el agente que recibe el pedido consulta una vez a su contraparte antes de la primera respuesta sustantiva. Codex investiga, diseña, crea y ejecuta tests e integra; Claude implementa el código asignado y autoevalúa decisiones/riesgos; Codex revisa el diff y los resultados. Así ambos evalúan fases distintas sin cadenas automáticas.

La comunicación usa los CLI locales autenticados o, desde Claude Code, el plugin oficial de Codex. El bridge crea una ejecución nueva con el handoff indicado; no enlaza transcripciones entre sesiones ni despierta una aplicación Desktop que no exponga un CLI o integración local. La Skill limita cada tarea a una consulta cruzada inicial y evita despachos duplicados.

## Configuración inicial: haz esto antes de trabajar

### 1. Instala y sincroniza las skills

La fuente maestra es `skills/agent-collab/SKILL.md`. Las copias del repositorio permiten que cada agente encuentre su propia skill: Claude Code usa `.claude/skills/agent-collab/SKILL.md` y Codex usa `.agents/skills/agent-collab/SKILL.md`.

Desde la carpeta del paquete:

```bash
bash scripts/sync-skills.sh
bash scripts/sync-skills.sh --check
bash scripts/install.sh --target /ruta/al/proyecto
```

En Windows, abre Git Bash en la carpeta del paquete y puedes instalar esta copia en el proyecto NEXUS así:

```bash
bash scripts/sync-skills.sh
bash scripts/sync-skills.sh --check
bash scripts/install.sh --target 'C:/Users/YonaPc/Documents/GitHub/Nexus'
```

Al invocar Git Bash desde PowerShell, usa barras `/` en rutas Windows (`C:/...`) para evitar que el pase de argumentos consuma las barras invertidas. El helper también acepta `C:\...` cuando Bash recibe esos caracteres intactos y los normaliza al formato local.

El instalador coloca las skills, los comandos nativos de Claude en `.claude/commands/agent-collab/`, las skills de tareas de Codex en `.agents/skills/agent-collab-*/`, y el bridge/router en `.agent-collab/bin/`. Desde la raíz del proyecto puedes invocar `/agent-collab:audit` o `/agent-collab:continue` en Claude Code y `$agent-collab-audit` o `$agent-collab-continue` en Codex. También puedes usar el router directamente: `bash .agent-collab/bin/ac.sh --to claude audit --message '...'`. Desde este repositorio fuente, usa `scripts/bridge.sh --dir 'C:/ruta/al/proyecto'`.

El instalador coloca las dos skills, las instrucciones de cada agente y el estado compartido (`.agent-collab/CANAL.md`, `REGISTRO.md` y `token-saver.conf`) en el proyecto destino. Conserva los archivos que ya existan. Si una skill instalada difiere, la deja en `.agent-collab/incoming/`; usa `--update-skills` solo cuando quieras reemplazarla, y el instalador guarda una copia anterior.

Para actualizar un proyecto que ya tenía Agent-Collab y recibir este flujo, ejecuta `bash scripts/install.sh --target RUTA --update-skills --update-bridge --update-tools`. El instalador guarda backups antes de actualizar skills, comandos, bridge y helpers; conserva el canal, registro y demás estado existente.

Inicia Claude Code y Codex desde el proyecto destino. Claude Code encuentra skills de proyecto en `.claude/skills/` y carga `CLAUDE.md`; Codex encuentra las suyas en `.agents/skills/` y carga `AGENTS.md`. La descripción permite seleccionar la skill cuando encaja el trabajo; puedes invocarla directamente con `/agent-collab` en Claude Code y `$agent-collab` en Codex. Si editas la fuente maestra, vuelve a ejecutar `sync-skills.sh` y confirma con `--check`. Consulta la [documentación de skills de Claude Code](https://code.claude.com/docs/en/skills) y la [guía de skills de Codex](https://developers.openai.com/codex/skills).

### 2. Comprueba los CLI y las sesiones

Los dos comandos deben estar instalados, autenticados y visibles para el mismo usuario y entorno de terminal que ejecutará el bridge:

```bash
claude --version
claude auth status
codex.exe --version
codex.exe login status
```

Claude debe indicar `loggedIn: true` con el método de cuenta esperado; Codex debe confirmar una sesión iniciada con ChatGPT. En Windows, usa Git Bash para los scripts `.sh` y comprueba el CLI nativo `codex.exe`; el bridge prefiere ese ejecutable si el shim `codex` de Node no es compatible. Si tu instalación no ofrece `codex.exe`, usa `codex` en esos dos comandos. No añadas API keys al repositorio: el bridge reutiliza los logins locales y comprueba la autenticación al despachar cada tarea.

### 3. Entiende el intercambio en ambas direcciones

El canal es un archivo compartido, no un sistema de notificaciones. Leer o escribir `.agent-collab/CANAL.md` no despierta a la otra sesión. Codex sigue siendo responsable del plan, alcance, pruebas e integración. Claude implementa solo una orden vigente y devuelve preguntas, bloqueos o resultados con el mismo ID.

**Codex → Claude:** Codex registra una orden acotada en `CANAL.md`, crea un handoff nuevo (por ejemplo `FROM_CODEX-C-123.md`) y llama al bridge:

```bash
bash .agent-collab/bin/bridge.sh \
  --to claude --role plan --mode QUICK --token-mode ECO \
  --round 1 --handoff-name FROM_CODEX-C-123.md --omit-design
```

Para implementar, la orden debe enumerar los archivos y criterios permitidos; usa `--role implement --allow-write` y cumple el gate de diseño para `STANDARD`/`HIGH-RISK`. El bridge devuelve la respuesta de Claude a Codex. Codex la revisa y la registra; no atribuye a Claude pruebas que no ejecutó.

El ejemplo se ejecuta desde la raíz de un proyecto instalado. Desde la carpeta fuente del paquete, la forma equivalente es `bash scripts/bridge.sh --dir /ruta/al/proyecto --to claude ...`.

**Claude → Codex:** desde una sesión principal e independiente de Claude Code, cuando el usuario pida una aclaración o revisión de Codex, Claude puede crear un handoff nuevo y llamar al mismo bridge con `--to codex --role plan` (o `audit` para una revisión auxiliar). Ambos roles son de solo lectura: Claude no cambia tests, contratos ni alcance; Codex conserva la decisión final. Claude espera una orden nueva antes de ampliar implementación. No se puede iniciar este retorno desde una llamada de Claude que ya fue lanzada como subproceso del bridge: `AGENT_COLLAB_BRIDGE_CHILD=1` hace que el bridge la rechace con código 5.

Si usas Claude Code, el [plugin oficial codex-plugin-cc](https://github.com/openai/codex-plugin-cc) ofrece ese trayecto directamente desde la sesión: `/codex:review` devuelve una revisión de solo lectura y `/codex:rescue` delega una tarea a Codex. Para turnos cortos, ejecútalo en primer plano y deja desactivado el review gate automático, que puede producir un ciclo largo. El plugin no reemplaza el trayecto Codex → Claude; para ese sentido usa `ask-claude.sh` abajo. No despaches la misma petición por ambos medios.

Instalación en Claude Code: `/plugin marketplace add openai/codex-plugin-cc`, `/plugin install codex@openai-codex`, `/reload-plugins` y `/codex:setup` (requiere Node.js 18.18+ y Codex autenticado localmente).

```bash
bash .agent-collab/bin/bridge.sh \\
  --to codex --role plan --mode QUICK --token-mode ECO \\
  --round 1 --handoff-name FROM_CLAUDE-C-123.md --omit-design
```

Cada dirección requiere su CLI autenticado en el entorno que hace el despacho. Usa un nombre de handoff único y no sobrescribas `.agent-collab/HANDOFF.md` si contiene otra transferencia. Para preguntar a Claude desde Codex sin cambiar archivos, también existe `bash scripts/ask-claude.sh --dir /ruta/al/proyecto --role plan --message "Pregunta concreta"`.

Una comprobación completa requiere que Claude ejecute el despacho desde su sesión principal y reciba en stdout la respuesta del CLI de Codex. Tener ambos CLIs instalados, autenticados o escribir en `CANAL.md` no demuestra por sí solo esa comunicación.

### Comandos y continuación

Claude Code instala `/agent-collab:audit`, `/agent-collab:test`, `/agent-collab:implement`, `/agent-collab:continue` y `/agent-collab:ask-codex`. Codex carga las skills `$agent-collab-audit`, `$agent-collab-test`, `$agent-collab-implement`, `$agent-collab-continue`, `$agent-collab-map` y `$agent-collab-status`. Los nombres difieren porque Claude expone comandos slash y Codex expone skills; ambos comparten el router.

```bash
bash .agent-collab/bin/ac.sh --to claude audit --message 'Revisa la orden vigente y enumera riesgos con ruta y línea.'
bash .agent-collab/bin/ac.sh --to claude implement --mode STANDARD --message 'Implementa solo los archivos y criterios de la orden con ID AC-...'
bash .agent-collab/bin/ac.sh --to claude continue --id AC-... --message 'Sigue desde el último checkpoint y resuelve el criterio pendiente.'
bash .agent-collab/bin/ac.sh status
bash .agent-collab/bin/ac.sh map
```

Cada despacho crea `TASK-<ID>.md` y `REPLY-<ID>.md`, exige un acuse con el mismo ID y añade el resultado a `REGISTRO.md`. `continue` conserva el ID y agrega el handoff/respuesta previos con un límite para no inflar el prompt; no sobrescribe turnos anteriores. Es una nueva llamada con contexto resumido, no reanudación del historial interno, y no evita límites de cuenta o aprobación. Git no es necesario en la misma máquina: el bridge local es el transporte; una rama remota sería una opción futura para hosts separados y requiere configuración explícita.

### 4. Configura el proyecto y valida la instalación

Opcionalmente, genera el mapa local y solicita una revisión inicial de Claude:

```bash
bash scripts/configure-project.sh --target /ruta/al/proyecto
```

Antes de una tarea real, comprueba los archivos instalados y la suite de validación local:

```bash
bash scripts/sync-skills.sh --check
bash scripts/validate.sh --tests
```

La suite usa CLIs simulados; verifica el contrato del bridge, pero no sustituye un intercambio real autenticado. En este entorno, el 10-12-2026, Codex recibió una revisión real de Claude (AC-README-VERIFY-002, bridge exit 0) y una sesión principal de Claude recibió una respuesta real de Codex (AC-README-003, bridge exit 0; `codex-cli 0.174.0-alpha.17`). Codex respondió con el estado del bridge y el CLI, pero no repitió el token literal de acuse; quedó verificada la comunicación, no ese criterio estricto de correlación. El primer despacho ECO agotó sus 3 turnos y no cuenta como revisión; la revisión completada usó BALANCED con Claude Haiku/low. La guía HTML resume la evidencia y sus límites.

La guía HTML conjunta, con la respuesta de Claude y la verificación de Codex, está en [`examples/agent-collab-skill.html`](examples/agent-collab-skill.html). Para generarla o actualizarla tras una comunicación completada, usa `scripts/generate-skill-guide.sh` con ambos informes. El mapa interactivo generado de este repositorio está en [`.agent-collab/PROJECT_MAP.html`](.agent-collab/PROJECT_MAP.html); es otro artefacto.

En AC-MODEL-HTML-013, Claude confirmó por el bridge Haiku/low (código 0) la causa: la guía de la Skill no tenía generador; `configure-project.sh` genera únicamente `PROJECT_MAP.html`, y activar una Skill no ejecuta scripts. Agent-Collab ahora incluye un generador explícito para la guía: requiere informes de ambos agentes, no llama modelos por sí mismo y no se ejecuta en despachos ordinarios. Un intento de implementación Sonnet que agotó turnos se conserva como incompleto; Codex revisó y completó el cambio.

El mapa de este repositorio se regeneró con 100 nodos y 290 relaciones textuales observadas. Claude revisó el flujo de generación con Haiku/low y confirmó el filtro, la selección de nodos, el funcionamiento offline y el aviso visible cuando no hay revisión. La configuración exige ahora el marcador y una cita `ruta:línea`; una salida CLI vacía o incompleta no se inserta en el HTML.

## Mejoras detalladas de la versión 4.4.0

La versión 4.4.0 mejora el flujo completo de trabajo compartido: primero descubre y diseña, después fija contratos y permisos, y finalmente coordina implementación, pruebas y revisión. Las herramientas siguen siendo locales y usan las sesiones CLI ya autenticadas.

### Coordinación y comandos

- **Router común (`scripts/ac.sh`):** reúne `audit`, `research`, `plan`, `test`, `implement`, `review`, `continue`, `map` y `status`. `map` y `status` son locales y no llaman a un modelo; los demás crean un handoff nuevo, llaman al bridge y registran el resultado.
- **Skills y comandos nativos:** Claude Code instala comandos `/agent-collab:*`; Codex instala skills `$agent-collab-*`. Ambos usan el mismo router, canal y registro, con nombres adaptados a cada CLI.
- **Consulta cruzada con límites claros:** en una tarea no trivial se consulta una vez a la contraparte antes de la primera respuesta sustantiva. Cada turno lleva un ID; se bloquean llamadas anidadas y no se presume que escribir en el canal despierte otra sesión.
- **Responsabilidades explícitas:** Codex investiga, define el alcance, prepara y ejecuta pruebas, revisa e integra. Claude implementa solo una orden vigente y devuelve su evaluación de riesgos. Auditoría y planificación son de solo lectura; `test` e `implement` requieren autorización de escritura.
- **Continuación por checkpoint:** `continue --id AC-...` crea archivos nuevos con el mismo ID, rol y modo, y añade el último handoff y resultado como contexto resumido. No sobrescribe intentos previos ni reanuda el transcript interno del modelo; tampoco evita cuotas o límites de la CLI.

Ejemplos del router instalado:

```bash
bash .agent-collab/bin/ac.sh --to claude audit --message 'Revisa la orden vigente e identifica riesgos.'
bash .agent-collab/bin/ac.sh --to claude implement --mode STANDARD --message 'Implementa la orden vigente con el ID AC-...'
bash .agent-collab/bin/ac.sh --to claude continue --id AC-... --message 'Continúa desde el último checkpoint.'
bash .agent-collab/bin/ac.sh map
bash .agent-collab/bin/ac.sh status
```

### Descubrimiento, diseño y calidad

- **Preflight sin ejecutar el proyecto:** resume manifests, estructura, señales de frontend/backend, contratos, tests y estado Git. No ejecuta builds ni lee `.env` o secretos.
- **Diseño antes de delegar:** las tareas `STANDARD` y `HIGH-RISK` requieren un diseño completo en estado `READY` antes de delegar implementación o tests. El gate revisa estructura y estado; el agente responsable contrasta la propuesta con el código.
- **Decisiones de interfaz y contratos:** se diseña UI cuando una persona necesita usar la capacidad. Para APIs, workers e integraciones de fondo puede no aplicar. Si backend y frontend colaboran, se fijan primero API, tipos, eventos, errores y estados compartidos.
- **Test-First por impacto:** se eligen pruebas de dominio, API/contrato, interfaz, integración o extremo a extremo según el recorrido afectado. Codex mantiene la responsabilidad de las pruebas y verifica el cambio después de la implementación.

### Modelos, permisos y recuperación

- **ECO valida el destinatario real:** una preferencia guardada para Codex no bloquea una consulta a Claude, ni se usa para escoger el modelo de Claude. ECO fija Codex en `gpt-6-luna` con reasoning `low`; para Claude usa Haiku/low en investigación y redacción y Sonnet/low en código.
- **Contexto acotado:** ECO usa una ronda por despacho y límites de tamaño para handoff y diseño. Las llamadas adicionales son explícitas; no se inicia un ciclo automático entre agentes.
- **Sin cambio silencioso de modelo Claude:** si Haiku o Sonnet no está disponible, el despacho falla en vez de cambiar de familia. Modelos premium requieren consentimiento explícito y modo `UNLOCKED`.
- **Permisos y fallos visibles:** plan/audit permanecen en solo lectura; las tareas de escritura piden `--allow-write`. Las respuestas incompletas, errores de CLI y bloqueos se registran como pendientes, sin presentarlos como éxitos.

### Compatibilidad e instalación

- **Rutas Windows y WSL:** `path-utils.sh` convierte rutas absolutas Windows con `cygpath` en Git Bash o `wslpath` en WSL. Las rutas pueden incluir espacios; se recomienda escribirlas con `/` al invocar Bash desde PowerShell.
- **Instalación conservadora:** crea skills, comandos, instrucciones y helpers que falten; preserva instrucciones y estado existentes. Las actualizaciones requieren opciones explícitas y guardan backups.
- **Sin credenciales nuevas:** el bridge reutiliza las sesiones CLI locales. No guarda API keys ni requiere dependencias pesadas.

### Mapa y documentación visual

- **Mapa local interactivo:** `configure-project.sh` genera `.agent-collab/PROJECT_MAP.html` antes de solicitar la revisión opcional de Claude. Incluye agrupación, búsqueda, catálogo paginado y enlaces a archivos; queda disponible aunque falle el bridge.
- **Guía HTML bajo petición:** `scripts/generate-skill-guide.sh` toma informes revisados de Claude y Codex y actualiza `examples/agent-collab-skill.html` mediante escritura atómica. No contacta modelos y no se ejecuta al cargar una Skill ni en despachos ordinarios.

Para verificar la copia de las Skills y la instalación del paquete, ejecuta `bash scripts/sync-skills.sh --check` y `bash scripts/validate.sh --tests`.

## Flujo de trabajo

```text
Solicitud y coordinación desde Codex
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
   Codex fija diseño y criterios
             │
             ▼
    Tests primero: backend / API / UI / E2E
             │
             ▼
 Claude implementa la orden acotada
             │
             ▼
       Codex integra y prueba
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
├── templates/state/                          # DESIGN, HANDOFF, CANAL, REGISTRO, etc.
├── templates/agent-collab-skill.template.html # base de la guía HTML generada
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
│   ├── generate-skill-guide.sh
│   ├── path-utils.sh
│   └── bridge.sh
├── tests/
│   ├── test_installer.sh
│   ├── test_bridge.sh
│   ├── test_design.sh
│   ├── test_map.sh
│   ├── test_configure.sh
│   └── test_skill_guide.sh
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

- Codex: ECO fija `gpt-6-luna` con reasoning `low`. BALANCED permite Luna/Terra/Sol con reasoning `low/medium`; un modelo fuera de esa familia requiere `UNLOCKED`, `--allow-premium-codex` y confirmación interactiva por despacho. No se permite effort alto/máximo.
- Claude Code: Haiku/low para investigación y redacción; Sonnet/low para código y tests. El bridge aplica la regla por tarea sin configurar un fallback idéntico (Claude Code lo rechaza); si el modelo no está disponible, falla sin cambiar de familia.
- Una ronda cruzada por defecto, sin `--watch` ni agentes secundarios Codex.
- Handoff limitado a 12 KB y diseño a 16 KB; Claude queda limitado a 3 turnos en lectura y 4 en escritura.
- `CLAUDE_MODEL` no puede cambiar la selección por tarea. El bridge ignora esa preferencia para los despachos normales y fija Haiku o Sonnet según `--work-kind`.

En instalaciones existentes, el instalador conserva `.agent-collab/token-saver.conf`. En ECO, el bridge aplica el modelo `gpt-6-luna` aunque el archivo guardado tenga otra preferencia; revisa la configuración solo si quieres cambiar el modo de ahorro de tokens.

Modos disponibles:

| Modo | Política |
|---|---|
| `ECO` | Predeterminado; Codex low, Claude Haiku para investigación/redacción y Sonnet para código, una ronda y contexto pequeño |
| `BALANCED` | Codex Luna, GPT-6.1 Sol/Terra o GPT-6.2 Sol low/medium; Claude low/medium con selección Haiku/Sonnet obligatoria por tarea |
| `UNLOCKED` | No elimina el allowlist de Codex ni el límite low/medium; otros modelos requieren consentimiento interactivo por despacho. Claude sigue limitado a Haiku/Sonnet. |

El modelo de Claude no se elige con `CLAUDE_MODEL`: el bridge fuerza Haiku para investigación/redacción y Sonnet para código/tests en ECO, BALANCED y UNLOCKED. `--work-kind auto` deriva el tipo del rol (`plan/audit` → investigación; `test/implement` → código). Para una implementación de documentación usa `--work-kind writing`, que fija Haiku. Opus, Fable u otro modelo fuera de Haiku/Sonnet solo se habilita con consentimiento para ese despacho, `--token-mode UNLOCKED --allow-premium-claude` y escribiendo `AUTORIZO CLAUDE MODELO <modelo>` en una terminal interactiva; sin esa confirmación, el bridge aplica la selección obligatoria. El bridge no configura `--fallback-model` duplicado; si el modelo exigido falla, no cambia de familia.

**Límite importante:** ECO fija el modelo, reduce razonamiento y contexto y limita llamadas del bridge; no establece un techo exacto universal de tokens o de coste. El consumo final también depende del código y los archivos que haya que inspeccionar y de las tarifas del proveedor. La protección se aplica a los despachos realizados mediante el bridge, no a sesiones Claude/Codex iniciadas manualmente fuera de él.

### Registro honesto de tokens y coste

No se deben inferir tokens del número de turnos, del tamaño del handoff, de caracteres o del coste estimado de una suscripción. Claude Code y Codex pueden no exponer contadores comparables en stdout; en ese caso se escribe `no_expuesto_por_interfaz` para input/output/total y coste, sin rellenar los gráficos con ceros. El proyecto conserva el contrato de telemetría aún propuesto en `.agent-collab/USAGE-EVENT-v1.md`; hasta que se implemente y valide la captura/deduplicación por proveedor, no hay una serie fiable de consumo para `xychart-beta` ni `pie`.

El registro por tarea se guarda en el `.agent-collab/token-usage.log` del proyecto auditado. Separa **interfaz de origen**, **agente/fase** y **modelo verificado**: un despacho Claude iniciado desde Codex se atribuye al agente Claude, con interfaz de origen Codex; no se mezcla con uso de una sesión principal de Claude. El formato mínimo documenta input, output, total y USD como cifras exactas, estimaciones claramente etiquetadas o `no_expuesto_por_interfaz`, más fuente y cobertura. Los gráficos comparativos de consumo se generan solo cuando ambos lados aportan mediciones de semántica comparable. Para revisiones sin medición, el log incluye un evento de indisponibilidad, no una cifra fabricada.

Ejemplo de registro sin telemetría disponible:

```text
2026-12-11 | tarea AC-... | interfaz Codex | agente Claude (código) | Sonnet/low
input=no_expuesto_por_interfaz | output=no_expuesto_por_interfaz | total=no_expuesto_por_interfaz
costo_USD=no_expuesto_por_interfaz | fuente=respuesta CLI; cobertura parcial
```

La latencia, rondas, estado de handoff y pruebas se pueden graficar por separado como métricas operativas, pero no se deben rotular como tokens ni gasto. Cuando la captura UsageEvent v1 esté implementada, el informe deberá separar `Exact`, `Derived`, `Partial` y `Unknown`, evitar sumar snapshots y deltas juntos, y marcar la cobertura antes de comparar interfaces.

```mermaid
flowchart LR
  I[Interfaz de origen] --> A[Agente y fase]
  A --> M[Modelo y esfuerzo verificados]
  M --> U{Contadores del proveedor disponibles?}
  U -->|Sí| E[Normalizar y deduplicar UsageEvent]
  E --> C{Cobertura y semántica comparables?}
  C -->|Sí| G[xychart-beta y pie de tokens/coste]
  C -->|No| P[Marcar Partial o Unknown]
  U -->|No| N[Registrar no_expuesto_por_interfaz]
  P --> N
```

## Requisitos

- Bash y utilidades estándar (`cp`, `cmp`, `grep`, `awk`, `sed`, `mktemp`, `date`).
- En Windows, usa Git Bash; el instalador convierte rutas absolutas `C:\...` y `C:/...` con `cygpath`. En WSL convierte rutas Windows con `wslpath`. También puedes pasar la ruta POSIX nativa del entorno.
- Git es recomendable para obtener estado y metadatos de cambios.
- Para bridge automático: `codex` y/o `claude` instalados en el mismo entorno y autenticados con sus sesiones locales.
- Para usar `gpt-6.2-sol` en modo BALANCED, Codex CLI debe ser 0.166 o posterior. Si Windows tiene un shim `codex` antiguo y un `codex.exe` más nuevo, el bridge prefiere este último y convierte la ruta del proyecto para ese ejecutable.
- Codex usa `codex login` y el acceso de ChatGPT; Claude Code usa `claude auth login` y la sesión claude.ai.
- No se instalan dependencias pesadas ni se requieren API keys al reutilizar esas sesiones.

Las pruebas del paquete usan CLIs simulados; no consumen uso de las suscripciones. No equivalen a una prueba real de extremo a extremo con cuentas autenticadas.

## Instalación

```bash
git clone https://github.com/EliacF/Agent-Collab.git
cd Agent-Collab
bash scripts/install.sh --target /ruta/al/proyecto
```

En Git Bash también puedes usar la ruta Windows directamente:

```bash
bash scripts/install.sh --target 'C:/Users/YonaPc/Documents/GitHub/Nexus'
```

Para configurar y pedir la revisión cruzada inicial del mapa:

```bash
bash scripts/configure-project.sh --target /ruta/al/proyecto
```

El configurador genera primero un HTML offline a partir del árbol de archivos y rutas literales verificables. Después envía un único handoff compacto a Claude Code en modo plan/solo lectura con Haiku/low, BALANCED y una sola ronda; adjunta su respuesta solo si la CLI termina con éxito y devuelve `AC-MAP-REVIEW: COMPLETO` junto con `Evidencia: ruta:línea`. Ese marcador comprueba que la respuesta llegó completa, no garantiza que sus afirmaciones sean correctas: Codex debe contrastarlas con el código y anotar cualquier discrepancia antes de presentar la conclusión conjunta. Si falta el marcador/cita, `configure-project.sh` devuelve 8; si Claude falla, conserva el diagrama local, muestra el estado pendiente y devuelve el código observado. Reabrir o regenerar el HTML no llama modelos.

El mapa distingue jerarquía de carpetas, referencias literales resueltas y rutas literales sin resolver. Una ruta sin referencia textual no demuestra que un componente esté desconectado en runtime; el mapa no ejecuta el proyecto ni interpreta todas las formas de imports dinámicos. Trata los casos sin aristas como “sin conexión observada” y compruébalos en la revisión.

**Son dos HTML distintos:** `examples/agent-collab-skill.html` es la guía interactiva del paquete; `.agent-collab/PROJECT_MAP.html` es el mapa del proyecto. Activar la Skill no ejecuta scripts ni genera archivos. Para crear o refrescar la guía tras una comunicación real, guarda la respuesta completa de Claude y la síntesis verificada de Codex en dos informes Markdown y ejecuta desde la raíz de Agent-Collab:

```bash
bash scripts/generate-skill-guide.sh \
  --claude-report .agent-collab/CLAUDE_GUIDE_REPORT.md \
  --codex-report .agent-collab/CODEX_GUIDE_REPORT.md
```

El script exige ambos informes no vacíos, inserta su texto escapado en paneles separados y escribe la salida de forma atómica. No contacta con Claude ni invoca modelos. Ejecuta este paso solo cuando el usuario pide la guía conjunta y Codex ha contrastado la respuesta de Claude; no después de cada despacho. La instalación crea o actualiza el mapa local por defecto; `--skip-project-map` lo omite. Para regenerarlo y solicitar revisión real de Claude, ejecuta `bash .agent-collab/bin/configure-project.sh --target .`; para regenerarlo localmente sin Claude, ejecuta `bash .agent-collab/bin/project-map.sh --dir . --output .agent-collab/PROJECT_MAP.html`. En repositorios grandes, el inventario sigue completo y el mapa limita explícitamente la muestra de referencias documentales. Si Claude no termina correctamente, el mapa local se conserva y la revisión queda pendiente; comprueba el informe y su código de salida.

**Si el HTML no aparece:** ejecutar `configure-project.sh` desde el paquete usa ahora sus scripts fuente actuales. Esto evita que un bridge local antiguo —que el instalador conserva deliberadamente— detenga la revisión cruzada antes de producir el mapa. Si ejecutas el configurador instalado dentro del proyecto, actualiza sus helpers con `bash /ruta/al/paquete/scripts/install.sh --target . --update-bridge --update-tools`; se guardan respaldos. Un fallo de Claude debe dejar el mapa local en su sitio y mostrar la revisión como `PENDIENTE`.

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

El gate comprueba la estructura y que el estado sea `READY`; no demuestra por sí solo que la arquitectura sea buena. Codex contrasta la propuesta con el repositorio. Si el nivel de riesgo exige revisión independiente, la realiza un tercero y se registra explícitamente.

### 3. Consulta cruzada antes de responder

Al usar Agent-Collab en una tarea no trivial, el agente que recibe el pedido consulta una vez a su contraparte antes de presentar el plan o la respuesta sustantiva. La pregunta es concreta, lleva un ID y comparte solo el contexto necesario. Desde Codex:

```bash
bash .agent-collab/bin/ask-claude.sh --dir . --role audit \
  --message "Identifica el riesgo principal de este enfoque."
```

Desde Claude Code, usa `/codex:adversarial-review` con una pregunta focalizada; si no está disponible el plugin, usa el bridge a Codex en rol `plan`. El plugin y bridge son transportes alternativos: no envíes la misma consulta por ambos. Si la contraparte no está disponible, dilo y sigue solo cuando el trabajo pueda avanzar con seguridad.

El ID debe volver en la primera línea como `ID: <ID> | ESTADO: RESPUESTA` o `BLOQUEADO`. La consulta previa no se repite automáticamente. No habilites review gate ni `--watch` para hacer que los agentes se llamen entre sí.

### 4. Ordenar implementación a Claude

Codex define primero el objetivo, evidencia, archivos permitidos y criterios en `.agent-collab/CANAL.md`. Asigna un ID y añade la orden al final de `.agent-collab/REGISTRO.md`. Envía a Claude solo esa orden; el canal compartido no despierta la otra sesión.

Para despachar la orden existente mediante el bridge:

```bash
bash .agent-collab/bin/bridge.sh \
  --to claude --role implement --allow-write --mode STANDARD --round 1
```

Claude implementa el alcance vigente y responde en su sección de `CANAL.md` con el mismo ID. Si no hay una orden concreta, no modifica código. No sobrescribe `HANDOFF.md` si contiene otra transferencia activa.

### 5. Tests, implementación y evaluación cruzada

Para tareas `STANDARD` y `HIGH-RISK`, el bridge bloquea `test` e `implement` si `DESIGN.md` no está completo y `READY`.

Codex crea o actualiza primero las pruebas de regresión; Claude desarrolla únicamente la orden vigente y evalúa sus decisiones/riesgos. Claude no crea, edita ni ejecuta tests. Codex ejecuta las pruebas y revisa el diff; Claude puede hacer una evaluación final separada y de solo lectura cuando aporta valor. Codex integra y emite la decisión final:

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role test --allow-write --mode STANDARD --round 1
```

Tras la implementación, Codex inspecciona el diff real, integra y verifica. Backend y frontend deben seguir el contrato compartido fijado en el diseño. El CLI destino recibe el handoff y el diseño, además de metadatos Git; no recibe por defecto el diff completo.

### 6. Auditoría final

```bash
bash .agent-collab/bin/bridge.sh \
  --to codex --role audit --mode STANDARD --round 1
```

Codex registra veredicto, hallazgos con archivo/línea, evidencia y pruebas ejecutadas/no ejecutadas. Claude puede aportar una auditoría independiente de solo lectura; Codex confirma o rechaza cada hallazgo con evidencia. No se repiten revisiones salvo que se encuentre un defecto concreto y exista una corrección dentro del alcance. Máximo una aclaración adicional por defecto demostrado.

## Roles y permisos

| Rol | Acceso | Propósito |
|---|---|---|
| `plan` | Solo lectura | Consultar alternativas; Codex conserva la decisión y el plan |
| `audit` | Solo lectura | Revisión auxiliar; una auto-revisión no es independiente |
| `test` | `--allow-write` obligatorio | Rol de pruebas asignado a Codex en este protocolo |
| `implement` | `--allow-write` obligatorio | Claude implementa únicamente una orden delimitada por Codex |

Codex usa sandbox `read-only` para plan/audit y `workspace-write` con aprobaciones `on-request` para tareas con escritura. Claude Code usa modo `plan` para lectura y `acceptEdits` con prompts no aprobados denegados para escritura. No se usa YOLO ni se salta el sandbox.

En cada despacho, Codex recibe modelo, razonamiento, aprobación y sandbox explícitos; el bridge usa `--ignore-user-config` para evitar que la configuración personal cambie esos valores, pero conserva el login de `CODEX_HOME`. Claude también conserva su sesión de cuenta y el bridge excluye las fuentes de settings/MCP del proyecto.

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
| `.agent-collab/CANAL.md` | Órdenes Codex y respuestas Claude en secciones separadas |
| `.agent-collab/REGISTRO.md` | Índice append-only de órdenes, respuestas, pruebas y bloqueos; lo mantiene Codex |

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
