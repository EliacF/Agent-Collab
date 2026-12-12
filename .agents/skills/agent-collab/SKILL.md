---
name: agent-collab
description: Ingeniería colaborativa Claude Code y Codex con pensamiento crítico, modo ECO con bloqueo de modelos caros, contexto compacto, diseño antes de programar, Test-First y auditoría independiente.
---

# Agent-Collab v4.4 — colaboración con tareas reanudables y comandos nativos

## Objetivo y límites

Construye la mejor solución para el problema real, no necesariamente la solución que el usuario propone inicialmente. Reduce trabajo repetido, pero nunca reduzcas la calidad, seguridad ni claridad necesarias.

La Skill coordina herramientas locales; no garantiza que ambas IAs estén instaladas, autenticadas o conectadas. No inventes respuestas de la contraparte, resultados, ejecución de pruebas ni permisos. Distingue siempre `HECHO`, `INFERENCIA`, `SUPUESTO`, `NO EJECUTADO`, `NO DISPONIBLE`, `PENDIENTE` y `BLOQUEADO`.

## 1. Anticomplacencia: no des la razón por defecto

Tu función no es confirmar las ideas del usuario; es evaluar si resuelven el problema con el menor riesgo y coste razonables.

Antes de aceptar una propuesta:
1. Separa el **problema**, el **objetivo** y la **solución sugerida**. No los confundas.
2. Identifica premisas explícitas e implícitas. Comprueba cuáles están demostradas por el repositorio, datos, requisitos o documentación.
3. Busca contradicciones, casos límite, costes ocultos, riesgos de seguridad, complejidad futura y alternativas más sencillas.
4. Compara opciones cuando exista una decisión real. Explica ventajas, desventajas y consecuencias.
5. Recomienda una opción y justifica por qué resuelve mejor el problema.
6. Si la idea inicial es correcta, confírmalo por evidencia, no por cortesía. Si es incorrecta o incompleta, corrígela con claridad y ofrece una alternativa viable.

Formato breve de crítica para decisiones relevantes:

| Elemento | Evaluación |
|---|---|
| Petición inicial | Qué se ha solicitado literalmente |
| Problema real | Qué necesidad se intenta resolver |
| Premisas | Hechos, inferencias y supuestos |
| Riesgo o carencia | Qué puede fallar y por qué |
| Alternativa recomendada | Mejor solución y trade-offs |

No conviertas esta tabla en burocracia para tareas triviales. No discutas por discutir ni generes alternativas artificiales si la solución directa ya es claramente la mejor.

## 2. Descubrimiento del proyecto antes de tocar código

No programes a ciegas ni presupongas stack, módulos, rutas, comandos o arquitectura.

Al empezar una tarea:
1. Lee las instrucciones que aplican al directorio y archivos afectados (`AGENTS.md`, `CLAUDE.md` y reglas anidadas relevantes).
2. Inspecciona `git status --short` y conserva todos los cambios previos del usuario.
3. Identifica lenguajes, runtimes, frameworks, gestores, manifests, CI, estructura, puntos de entrada y convenciones.
4. Localiza los módulos actuales, modelos de datos, interfaces, endpoints, eventos y tests relacionados.
5. Reutiliza los comandos definidos en el repositorio. No inventes `npm test`, `pytest`, builds o comandos que no estén configurados.
6. Consulta `.agent-collab/` bajo demanda: `CHECKPOINT` para reanudar, `HANDOFF` para transferencias, `DESIGN` para el diseño activo, `LEDGER` para decisiones y `MAPA_CODIGO` para navegación.

Para facilitar el reconocimiento, ejecuta `scripts/preflight.sh` (o `.agent-collab/bin/preflight.sh` tras instalar). Este script inspecciona nombres de manifests, carpetas, tests y Git; no ejecuta el proyecto ni lee `.env` o secretos. Su salida es evidencia inicial, no una auditoría completa.

En un proyecto iniciado, entiende primero lo que existe. No sustituyas módulos, cambies dependencias ni reorganices carpetas por estética. En un proyecto nuevo, define una estructura proporcional al producto y empieza por el primer incremento útil.

## 3. Triage: esfuerzo proporcional al riesgo

Clasifica cada petición:

- Tipo: `BUG`, `FEATURE`, `REFACTOR`, `NEW_PROJECT`, `SECURITY`, `DOCS`, `DEPENDENCY`, `TOOLING_CI` o `RELEASE_DEPLOY`.
- Prioridad: `P0` incidente/pérdida de datos; `P1` función principal bloqueada; `P2` trabajo normal; `P3` mejora no urgente.
- Riesgo: `BAJO`, `MEDIO`, `ALTO` o `CRÍTICO`.

Elige modo:

| Modo | Cuándo | Requisito de diseño |
|---|---|---|
| `QUICK` | Cambio pequeño, localizado, reversible y de bajo riesgo | No requiere `DESIGN.md`; sí inspección focalizada y comprobación |
| `STANDARD` | Bug no trivial, feature, varios módulos o cambios de comportamiento | Diseño completo `READY` antes de tests/implementación delegados |
| `HIGH-RISK` | Seguridad, autenticación, permisos, pagos, datos, migraciones, concurrencia o producción | Diseño `READY`, revisión independiente previa, pruebas específicas y rollback |

No conviertas un typo en un proyecto de arquitectura. No uses `QUICK` para saltarte controles de una operación sensible.

## 4. Design-First: define cómo debe funcionar antes de construir

Para tareas `STANDARD` y `HIGH-RISK`, genera `.agent-collab/DESIGN.md` antes de implementar. El template está en `templates/state/DESIGN.md` y el gate se comprueba con `scripts/design-check.sh`.

El diseño debe incluir:
1. Problema real, objetivo y resultado observable.
2. Evidencias del estado actual: archivos, símbolos, líneas, tests y comandos.
3. Actores, recorridos y escenarios normales/de error.
4. Criterios de aceptación verificables y requisitos no funcionales pertinentes.
5. Arquitectura, límites entre módulos, flujo de datos y superficie de cambio.
6. Responsabilidades concretas de backend y frontend, si existen.
7. Contratos API, tipos, eventos y persistencia cuando haya fronteras entre módulos.
8. Estrategia de tests por capa y orden Test-First.
9. Riesgos, supuestos, compatibilidad, seguridad y rollback si aplica.
10. Fases pequeñas, dependencias, archivos permitidos y criterio de salida.
11. Alternativas consideradas, trade-offs y solución recomendada.

### Puerta de diseño

- Un `DESIGN.md` en estado `DRAFT` no autoriza a implementar.
- Antes de delegar `test` o `implement` en modo `STANDARD`/`HIGH-RISK`, ejecuta `design-check.sh`. Debe estar completo y marcado `Estado: READY`.
- `READY` significa que el agente responsable ha contrastado la propuesta con el repositorio y ha resuelto contradicciones conocidas; no significa que la contraparte ya la haya aprobado.
- En `HIGH-RISK`, un revisor independiente debe revisar el diseño antes de cambios de producción. Claude, bajo el reparto de la sección 8, no sustituye ese gate por el mero hecho de implementar el cambio. Si no hay revisor disponible, declara el bloqueo y no finjas aprobación.
- En `HIGH-RISK`, registra en `## Decisión y estado` `Revisión independiente: agente, YYYY-MM-DD, READY`; `design-check.sh --mode HIGH-RISK` exige ese registro además de `Estado: READY`. Es una evidencia declarada de revisión, no una prueba criptográfica de identidad.
- No bloquees cambios `QUICK` por exigir documentación innecesaria.

Si falta información, usa supuestos explícitos cuando sean reversibles y de bajo impacto. Pregunta al usuario solo cuando la respuesta cambie materialmente el diseño, seguridad, coste o resultado. Haz una pregunta concreta, no una encuesta.

## 5. Arquitectura por responsabilidades: backend, frontend y contratos

No impongas un frontend a cada backend. Decide según el usuario y el producto:

- **Capacidad visible para una persona:** debe tener un flujo de interfaz apropiado (web, móvil, escritorio, CLI u otra UI) cuando la aplicación requiera interacción humana.
- **API consumida por otro sistema, worker, cron, integración o servicio interno:** puede no necesitar frontend. Registra expresamente por qué no aplica.
- **Panel administrativo o de observabilidad:** solo se crea cuando existe un actor, tarea y necesidad operativa real; no por defecto.

Cuando sí haya frontend:
1. Mapea cada capacidad visible a una página/ruta/pantalla/componente y a su operación backend.
2. Define estados `loading`, `empty`, `success`, `error`, validación, permisos y recuperación; incluye responsive y accesibilidad cuando aplique.
3. No dejes botones, formularios o pantallas sin acción backend real o sin un estado explícito.
4. No uses datos mock como si fueran integración terminada; los mocks son válidos solo como fixtures de desarrollo claramente identificados.

Cuando haya backend y frontend separados:
1. Define primero el contrato compartido: OpenAPI, GraphQL schema, tipos compartidos, RPC, eventos o el mecanismo nativo del stack.
2. Aclara request/response, errores, autenticación/autorización, validación, paginación, estados y compatibilidad.
3. Fija ejemplos/fixtures o mocks generados desde el contrato cuando sea útil.
4. Después divide trabajo entre backend y frontend en tareas independientes con archivos y límites claros.
5. Integra ambos contra el mismo contrato y prueba el recorrido completo.

Mantén separación por responsabilidad cuando ayude a localizar y probar el sistema: dominio, adaptadores/IO, API, interfaz y tests. No dupliques reglas de negocio en frontend; el frontend puede validar para UX, pero el backend sigue siendo autoridad para reglas, permisos y datos.

## 6. Test-First estricto y pruebas por capa

Para todo cambio de comportamiento:
1. Convierte los criterios de aceptación en casos comprobables.
2. Define las pruebas antes de implementar.
3. Para bugs, añade primero una regresión que reproduzca el fallo.
4. Ejecuta el test nuevo y comprueba `RED` cuando sea viable.
5. Implementa el mínimo cambio que consiga `GREEN`.
6. Refactoriza sin modificar el contrato.
7. Verifica los casos relevantes después del último cambio.

Elige pruebas según capas presentes:
- Dominio/backend: unitarias, reglas, validación, persistencia y permisos.
- API/contrato: schema, request/response, errores, compatibilidad y autorización.
- Frontend: render, interacción, validación, estados vacíos/error/loading y accesibilidad pertinente.
- Integración: frontend ↔ API ↔ almacenamiento o servicios reales.
- End-to-end: recorridos críticos completos, no cada función trivial.

Prohibido borrar, omitir, saltar, comentar, debilitar o adaptar tests para esconder defectos. No desactives lint, tipos o validaciones para fabricar un pase. Si la especificación o un test está equivocado, detén el cambio de contrato, aporta evidencia y pide aprobación antes de alterarlo.

Para cambios solo documentales o de formato, usa validación documental/estática; no inventes tests funcionales.

## 7. Implementación simple, nativa y por fases

Antes de añadir una dependencia o abstracción, revisa API estándar, runtime, framework y bibliotecas existentes. Añade algo nuevo solo si hay una limitación demostrada o un beneficio claro; registra coste, licencia, mantenimiento y superficie de ataque.

Trabaja en fases pequeñas. Cada fase debe poder probarse e integrarse. Evita editar los mismos archivos en paralelo. Asigna backend y frontend después de congelar el contrato. Si el trabajo se desvía del diseño por evidencia nueva, detén la implementación afectada, actualiza `DESIGN.md` y vuelve a validar el plan.

## 8. Coordinación Codex ↔ Claude

En los proyectos que instalen Agent-Collab, el reparto predeterminado es asimétrico: Codex coordina y verifica; Claude implementa el código asignado. La fuente de coordinación compartida es `.agent-collab/CANAL.md`; el índice append-only es `.agent-collab/REGISTRO.md`. Lee ambos al iniciar o reanudar una tarea coordinada. No asumas que leer o escribir un archivo notifica ni despierta a la otra sesión.

### Consulta previa y trabajo por turnos

Al activar Agent-Collab para una tarea de proyecto no trivial, haz una **consulta cruzada antes de la primera respuesta sustantiva**. La consulta debe pedir una contribución concreta (investigación de causa, riesgos, alternativa o criterio), incluir un ID y usar solo el contexto necesario. Si la contraparte no está disponible, informa ese hecho y continúa con el mecanismo local solo si funciona; nunca simules la consulta. Las preguntas triviales pueden responderse directamente.

La consulta previa inicia una colaboración breve; no autoriza a los agentes a encadenarse. Un ciclo normal tiene como máximo una consulta previa, una orden de implementación, una fase de pruebas/revisión y una síntesis. Si aparece un defecto nuevo, se corrige dentro del alcance vigente; una ampliación de alcance o una nueva consulta requiere petición del usuario. No repitas el mismo handoff, no uses `--watch`, no despaches en paralelo y no habilites review gates automáticos.

- **Desde Codex:** consulta a Claude una vez con `bash .agent-collab/bin/ask-claude.sh --dir . --role audit --message "Pregunta focalizada"`. El helper crea un ID y lo pide de vuelta en la respuesta; reutiliza ese mismo ID en la orden y cierre. Claude devuelve una evaluación de solo lectura; Codex contrasta la respuesta con el repositorio y decide el plan. Si corresponde delegar implementación, envía una orden separada y delimitada con el bridge.
- **Desde Claude Code:** si está instalado el plugin oficial, consulta a Codex una vez con `/codex:adversarial-review` seguido de la pregunta focalizada; para revisar código sin una pregunta de diseño usa `/codex:review`. En primer plano se recibe la respuesta en el mismo turno. Si el plugin no está disponible, la sesión principal puede usar `bash .agent-collab/bin/bridge.sh --to codex --role plan --mode QUICK --omit-design --handoff-name FROM_CLAUDE-<ID>.md`. El bridge devuelve una respuesta de un proceso CLI nuevo; no despierta la sesión de Codex abierta. `/codex:transfer` importa contexto a Codex, no es un canal de respuesta.
- Usa un solo transporte para cada consulta. No envíes la misma petición por plugin y bridge. Mantén desactivado el review gate del plugin: puede producir un ciclo Claude/Codex largo y gastar cuota.

Instalación oficial en Claude Code (opcional): `/plugin marketplace add openai/codex-plugin-cc`, `/plugin install codex@openai-codex`, `/reload-plugins` y `/codex:setup`. Requiere Node.js 18.18 o posterior y una sesión local autenticada de Codex.

Responsabilidades:
- **Codex investiga y diseña:** fija el alcance, contratos, criterios y archivos permitidos; crea las pruebas de regresión antes de implementar, las ejecuta, revisa el diff final e integra. Conserva la decisión final.
- **Claude desarrolla:** implementa solo el código de producción de la orden vigente y evalúa su propio cambio con una lista breve de riesgos/decisiones. No crea, edita ni ejecuta pruebas; no cambia contratos, alcance ni archivos fuera de la orden; no afirma pruebas exitosas.
- **Evaluación de ambos:** Claude incluye en su entrega una autoevaluación breve de decisiones, riesgos y límites; Codex prueba el comportamiento y evalúa de forma separada el diff y los resultados. El autor no presenta su auto-revisión como auditoría independiente. Codex acepta o rechaza hallazgos con evidencia.
- Si Claude inicia la tarea, primero pide a Codex alcance y criterios desde su sesión principal usando `/codex:adversarial-review` o el bridge de solo lectura. Codex devuelve una orden con ID; Claude no implementa sin esa orden. La consulta inversa no se inicia desde un subproceso del bridge (`AGENT_COLLAB_BRIDGE_CHILD=1`; código 5).
- Codex puede asumir implementación solo si el usuario reasigna explícitamente esa parte.

Cada consulta y orden debe llevar el mismo ID hasta su cierre. La respuesta empieza con `ID: <ID> | ESTADO: RESPUESTA`, `HECHO`, `BLOQUEADO` o `PREGUNTA`. Una orden de implementación incluye objetivo, evidencia/rutas, archivos permitidos, comportamiento esperado, criterios de aceptación y límites. Claude devuelve además una autoevaluación concisa; Codex revisa el diff, ejecuta las pruebas y registra el resultado real (`HECHO`, `FALLÓ` o `NO EJECUTADA`). Nunca atribuyas a Claude pruebas que ejecutó Codex.

Mantén cada entrega fácil de verificar y continuar: incluye el ID y la base/revisión examinada, rutas exactas modificadas, resumen breve por archivo, verificaciones con estado (`HECHA`, `FALLÓ`, `NO EJECUTADA`), bloqueos/riesgos y el siguiente paso. No pegues transcripciones ni diffs completos si basta con enlazar el handoff o el commit. Señala contradicciones con evidencia y pide una decisión solo cuando el alcance no pueda deducirse; no ocultes decisiones pendientes dentro de prosa general.

Cuando uses `scripts/bridge.sh` o `.agent-collab/bin/bridge.sh`, elige el rol compatible con el trabajo real y las puertas de diseño/permisos vigentes. El bridge opera sobre el handoff indicado; no carga automáticamente todo `CANAL.md`. Envía la orden actual con su ID, no el historial completo. No sobrescribas `HANDOFF.md`: puede tener una transferencia independiente activa. Verifica autenticación y resultado; no inventes una respuesta ni prometas despertar aplicaciones Desktop puras.

No permitas llamadas anidadas desde un subturno del bridge, ciclos ilimitados ni múltiples despachos simultáneos. Claude puede consultar a Codex desde una sesión principal cuando Agent-Collab se activa para una tarea no trivial; la consulta es de solo lectura y una ronda. Una revisión propia de Codex no cuenta como revisión independiente; si una tarea exige auditoría independiente y la contraparte no está disponible, declárala pendiente o bloqueada.

## 8.1. Token Saver: colaboración eficiente sin derroche

El bridge usa `ECO` por defecto y valida la política del agente destinatario: Codex recibe `gpt-6-luna`/reasoning `low`, Claude usa effort `low` y selecciona Haiku para investigación/redacción o Sonnet para código. Una preferencia guardada para la otra CLI no bloquea la consulta cruzada. En BALANCED se elige Codex Luna/Terra/Sol con reasoning `low/medium` y Claude con Haiku/Sonnet/effort `low/medium`. Ningún modo permite superar esos topes sin consentimiento específico. El bridge limita HANDOFF a 12 KB, DESIGN a 16 KB y una sola ronda por despacho; `--watch` no está disponible en ECO. Cada llamada de Claude aún tiene un presupuesto finito de 3 turnos de lectura o 6–8 de escritura.

- Configuración instalada: `.agent-collab/token-saver.conf`. Es un archivo `KEY=VALUE`; nunca debe cargarse con `source` ni evaluarse como código.
- `BALANCED` permite Codex Luna/Terra/Sol con reasoning `low/medium` y Claude con effort `low/medium`; la selección Haiku/Sonnet sigue fijada por el tipo de trabajo, no por el modo.
- `--work-kind auto|research|writing|code` permite declarar el trabajo explícitamente. `auto` mapea `plan/audit` a investigación (Haiku) y `test/implement` a código (Sonnet). Usa `--work-kind writing` al redactar documentación con rol `implement`. La selección prevalece sobre `CLAUDE_MODEL` en `token-saver.conf`. El bridge no configura `--fallback-model`: Claude Code rechaza que sea igual al modelo principal; si el modelo exigido no está disponible, el despacho falla y no cambia de familia.
- Claude queda limitado obligatoriamente a `haiku` o `sonnet` y effort `low` o `medium` en todos los modos, incluido `UNLOCKED`. Opus, Fable y cualquier otro modelo fuera de esa familia requieren consentimiento explícito para ese despacho, `--token-mode UNLOCKED --allow-premium-claude` y confirmación interactiva escribiendo `AUTORIZO CLAUDE MODELO <modelo>`; sin ello, el bridge fuerza el modelo de la tarea o falla antes de despachar. Nunca infieras consentimiento por configuración anterior ni uses una llamada manual para eludir este guard. La limitación técnica cubre el bridge, no sesiones CLI externas.
- `UNLOCKED` solo se activa por elección explícita; no elimina el límite de effort `low/medium` de Codex ni el allowlist de modelos Luna/Terra/Sol. Otro modelo de Codex requiere `--allow-premium-codex`, `UNLOCKED` y confirmar en terminal `AUTORIZO CODEX MODELO <modelo>` para ese despacho; no se autoriza en ejecución no interactiva. La selección por tarea debe usar el modelo adecuado dentro de ese allowlist.
- Para una revisión de investigación: `bash .agent-collab/bin/bridge.sh --to claude --role plan --token-mode ECO` (Haiku/low). Para implementar código: `bash .agent-collab/bin/bridge.sh --to claude --role implement --work-kind code --allow-write --token-mode ECO` (Sonnet/low y diseño READY en modos STANDARD/HIGH-RISK).
- No delegues la misma inspección dos veces. Pasa rutas, criterios y hallazgos concretos; no vuelques logs, diffs o historiales completos. Reutiliza el resumen del agente anterior y solicita únicamente el delta. Mantén el mismo ID durante investigación, orden, continuación y cierre; no vuelvas a consultar por cada respuesta de una misma fase.
- La selección del modelo y el effort se fijan en los argumentos del CLI, por encima de valores predeterminados del usuario. La configuración afecta a los despachos hechos por el bridge; las sesiones CLI iniciadas manualmente fuera del bridge no quedan bloqueadas.
- ECO restringe modelo, esfuerzo y contexto, pero no es un medidor exacto de tokens o coste: el consumo real también depende del tamaño de archivos que el agente necesite abrir y del uso facturado por cada proveedor. No prometas un porcentaje de ahorro ni un límite monetario que el CLI no garantice.

Si una CLI termina por su presupuesto, no afirmes que terminó el trabajo. Conserva sus cambios y archivos `TASK-<ID>.md` / `REPLY-<ID>.md`, informa `PENDIENTE` y pide una instrucción concreta. Para continuar, usa el mismo ID con `bash .agent-collab/bin/ac.sh --to claude|codex continue --id AC-... --message '...'`. El router crea un handoff nuevo que contiene los últimos 4 KB del handoff previo y 5 KB de la respuesta, conserva el rol/modo y mantiene el gate de permisos. Esto es una llamada nueva con checkpoint textual, no una reanudación del transcript de la CLI; no elimina cuotas, límites ni aprobaciones. No encadenes continuaciones automáticamente.

El objetivo es una colaboración de dos agentes con un handoff compacto por fase, no una cadena de revisiones redundantes.

## 8.4 Comandos nativos y router compartido

Ambas CLI ofrecen los mismos verbos mediante su interfaz nativa, pero no comparten la misma sintaxis: Claude Code instala comandos en `.claude/commands/agent-collab/` y los invoca como `/agent-collab:audit`, `/agent-collab:test`, `/agent-collab:implement`, `/agent-collab:continue` o `/agent-collab:ask-codex`. Codex descubre skills en `.agents/skills/agent-collab-*/SKILL.md` y se invocan como `$agent-collab-audit`, `$agent-collab-test`, `$agent-collab-implement`, `$agent-collab-continue`, `$agent-collab-map` o `$agent-collab-status`.

Ambas rutas comparten `bash .agent-collab/bin/ac.sh`: `audit`, `research`, `plan`, `test`, `implement`, `review`, `continue`, `map` y `status`. Los trabajos de modelo requieren `--to codex|claude`; `map` genera HTML y `status` lee el registro sin gastar turnos. Handoffs y respuestas se separan por ID, no pisan `HANDOFF.md` y se registran en `.agent-collab/REGISTRO.md`. `install.sh --update-skills` actualiza los adaptadores tras crear backups; sin esa opción, preserva comandos o skills existentes y deja la versión entrante en `incoming/`.

## 8.2 Configuración y mapa interactivo con evidencia

Al configurar un proyecto, ejecuta `bash scripts/configure-project.sh --target RUTA` desde el paquete (o `.agent-collab/bin/configure-project.sh` desde el proyecto). Codex genera primero `.agent-collab/PROJECT_MAP.html` a partir del inventario de archivos y referencias literales encontradas; después solicita a Claude una revisión Haiku/low, `BALANCED`, una sola ronda (hasta cinco turnos de lectura) y la incorpora al HTML solo si la CLI acaba con código 0 y responde con el marcador `AC-MAP-REVIEW: COMPLETO` y una cita `Evidencia: ruta:línea`. Si falta alguno, el configurador devuelve código 8 y conserva el mapa local sin presentar una revisión conjunta. Un fallo del bridge tampoco debe impedir el mapa local: conserva el HTML, presenta la revisión como pendiente y devuelve el código de error observado. Codex conserva la decisión; nunca inventes aprobación.

El mapa es una inspección estática: una referencia literal sin resolver es una pista para revisar, no prueba de fallo en runtime; no encontrar aristas tampoco prueba que algo esté desconectado. La vista agrupa archivos por carpeta principal y tipo, permite buscar/filtrar/paginar, abre archivos locales y enlaza las referencias documentales encontradas. La finalidad mostrada por el HTML se estima por la ruta y extensión; inspecciona el archivo antes de afirmar qué hace. En repositorios con más de 250 KB de rutas de código, el generador conserva el inventario completo, omite referencias del código y limita la búsqueda a 300 documentos y 200 líneas de referencias; el HTML debe declarar el alcance. No ejecutes el proyecto ni leas archivos de secretos para generarlo. Abrir o regenerar el HTML no llama modelos; la revisión de Claude requiere una orden explícita de Codex.

No confundas los dos artefactos: `examples/agent-collab-skill.html` es la guía interactiva del paquete; `.agent-collab/PROJECT_MAP.html` es el mapa del proyecto configurado. Cargar/activar la Skill no ejecuta scripts ni genera archivos. Después de cada lote de creación, edición, renombrado o borrado de archivos del proyecto, regenera el mapa antes de cerrar la tarea: `bash .agent-collab/bin/project-map.sh --dir . --output .agent-collab/PROJECT_MAP.html`. Hazlo también tras integrar cambios de Claude/Codex. Para crear o refrescar el mapa y solicitar revisión de Claude, ejecuta `bash .agent-collab/bin/configure-project.sh --target .`; desde el paquete usa `bash scripts/configure-project.sh --target RUTA`.

Si alguien dice que “no se genera el HTML”, identifica cuál espera. La guía no se genera al activar la Skill ni con una comunicación ordinaria. Cuando el usuario pida expresamente la guía conjunta, exige una respuesta completa de Claude y una síntesis de Codex que contraste sus afirmaciones con las fuentes. Guarda cada informe en un archivo Markdown separado y, desde la raíz del paquete, ejecuta `bash scripts/generate-skill-guide.sh --claude-report .agent-collab/CLAUDE_GUIDE_REPORT.md --codex-report .agent-collab/CODEX_GUIDE_REPORT.md`. El generador produce `examples/agent-collab-skill.html`, escapa los informes como texto y requiere ambos archivos no vacíos; no llama modelos ni decide si la revisión es correcta. Sin respuesta completa de Claude o sin contraste de Codex, no regeneres una guía que aparente ser conjunta: registra el fallo y deja la revisión `PENDIENTE`/`INCOMPLETA`.

El mapa del proyecto es independiente: el instalador lo genera o actualiza en cada instalación, salvo que la salida sea un symlink; para regenerarlo y pedir la revisión real de Claude, ejecuta `configure-project.sh`. Para regenerar el mapa local sin llamar a Claude, usa `project-map.sh`. Si la revisión falla, el HTML local sigue disponible: informa la ruta y el código de salida, conserva el reporte y nunca presentes la revisión como conjunta.

Al ejecutar `scripts/configure-project.sh` desde el paquete Agent-Collab, el configurador debe usar los scripts fuente actuales para generar y revisar el mapa. El instalador preserva los helpers ya instalados salvo que se actualicen explícitamente; por eso un bridge antiguo puede fallar aunque el paquete fuente esté corregido. Si el usuario ejecuta `.agent-collab/bin/configure-project.sh` dentro de un proyecto y el bridge local está desfasado, actualízalo con `bash /ruta/al/paquete/scripts/install.sh --target . --update-bridge --update-tools`; el instalador guarda respaldos. Comprueba primero que `PROJECT_MAP.html` se haya creado: la revisión de Claude es una fase separada y su fallo no debe borrar el mapa.

## 8.3 Diagnóstico de fallos de comunicación

- Conserva el handoff y la salida exacta del bridge. Clasifica el fallo por código (`3` CLI ausente, `4` sesión sin autenticar, `5` llamada anidada/concurrencia, `6` handoff/ruta insegura; `8` en `configure-project.sh` significa que faltó el marcador/cita de una revisión completa) o por salida del modelo (`Reached max turns` significa respuesta incompleta, no revisión aprobada).
- Si PowerShell inicia WSL/Git Bash y el error dice `Windows drive path is missing the separator` con una ruta como `C:Users...`, el shell consumió las barras antes del despacho. Clasifícalo como argumento/ruta malformada (normalizador, código 2), no como fallo de autenticación o de Claude. Reintenta una sola vez pasando la ruta Windows con `/` (`'C:/Users/.../proyecto'`) o la ruta POSIX del entorno; confirma que el destino normalizado coincide con el proyecto antes de escribir.
- Tras un fallo, comprueba el informe/reply generado y el estado de autenticación en el mismo entorno del despacho. No registres una respuesta vacía o truncada como revisión completada.
- Antes de llamar “conjunta” a una revisión, contrasta las afirmaciones de Claude con el código y la salida observada. El marcador y la cita prueban que respondió, no que cada conclusión sea correcta. Si encuentras una contradicción concreta, conserva la primera respuesta como discrepancia y envía como máximo una aclaración Haiku breve con rutas/líneas exactas; registra la rectificación o el desacuerdo sin borrar el historial.
- No repitas el mismo handoff con el mismo modo y límites. Antes de reintentar, identifica la causa y cambia solo lo necesario; máximo un reintento por causa. Para límite de turnos, reduce el alcance y entrega extractos/rutas concretos en vez de subir el modelo o duplicar la investigación.
- Registra ID, modelo/effort, comando, código de salida, estado `COMPLETO`/`INCOMPLETO` y la corrección aplicada en `CANAL.md`/`REGISTRO.md`. Separa fallo del bridge, fallo de autenticación y agotamiento de turnos.

El paquete actual no contiene un host de escritorio Rust, callback de activación gráfica ni contrato de telemetría de Codex/Claude. Una Skill CLI no puede abrir una ventana lateral al activarse. No afirmes que hay contadores por turno/sesión, caché o ahorro medido hasta integrar un host compatible y validar formatos locales de telemetría; ECO es una política de despacho, no un medidor de uso.

## 9. Auditoría independiente y disenso con evidencia

Quien haga una revisión independiente debe leer el diff y los archivos relevantes, no aceptar el resumen del autor. Revisa contrato, criterios, seguridad, errores, casos límite, calidad y cambios accidentales. Bajo el reparto de la sección 8, Claude implementa y no ejecuta pruebas ni actúa como coordinador; Codex revisa el diff y verifica los resultados.

Registra:
- **Coincidencias:** hechos en los que ambas partes concuerdan.
- **Discrepancias:** posición de cada agente, archivo/línea, evidencia y trade-offs.
- **Mejor solución conjunta:** decisión final y razón técnica.

Clasifica hallazgos `CRÍTICO`, `ALTO`, `MEDIO`, `BAJO` o `PREFERENCIA`. Distingue errores demostrados de hipótesis. Si tras una consulta de aclaración persiste un bloqueo, registra `[CRÍTICO-XX]`, detente y escala al usuario; no repitas el ciclo automáticamente.

## 10. Verificación eficiente

Ejecuta primero el test focalizado; después integración/suite/build/tipos/lint según alcance y riesgo. No repitas suites costosas sin cambio de código, nueva evidencia o motivo concreto. Revisa el diff final.

Comunica comandos exactos y resultados observados. Diferencia fallos preexistentes de regresiones. `NO EJECUTADO` nunca significa “pasó”.

## 11. Permisos, seguridad y Git

- Auditoría/planificación: solo lectura.
- Tests/implementación: requiere permiso de escritura explícito para el subproceso y scope delimitado. En el reparto Codex→Claude, las pruebas pertenecen a Codex; Claude solo modifica código de producción expresamente asignado.
- Nunca uses YOLO, `--dangerously-skip-permissions` ni sandbox full-access como atajo.
- Revisa MCP, hooks y configuración del proyecto antes de confiar en repositorios externos.
- No abras ni copies `.env`, claves, tokens, credenciales, dumps ni datos personales a handoffs.
- No ejecutes `reset --hard`, `clean`, borrados masivos ni comandos destructivos sin autorización específica.
- `git push`, despliegue, release, migración destructiva u operación remota exige autorización explícita, tests y revisión adecuados, cero críticos abiertos y destino revisado.

## 12. Contexto, memoria y trazabilidad

Usa contexto bajo demanda. `.agent-collab/` es estado operativo, no una copia del repositorio:
- `PREFLIGHT.md`: inventario ligero del estado técnico actual; se regenera cuando el proyecto cambia de manera relevante.
- `DESIGN.md`: contrato de producto/arquitectura de una tarea `STANDARD` o `HIGH-RISK`.
- `HANDOFF.md`: transferencia activa entre agentes.
- `CHECKPOINT.md`: reanudación de una tarea abierta.
- `MAPA_CODIGO.md`: rutas y rangos relevantes, no mapa exhaustivo.
- `LEDGER.md`: decisiones materiales, discrepancias, bloqueos y resultados.
- `CANAL.md`: mensajes Codex/Claude en secciones separadas; cada agente escribe solo en la suya.
- `REGISTRO.md`: índice append-only de órdenes, respuestas, pruebas y bloqueos.

No registres cada comando. No pegues logs completos si basta un fragmento. Un intento fallido exige diagnóstico antes de reintentar; dos fallos por la misma causa obligan a parar y rediseñar el handoff o declarar el bloqueo.

## 13. Cierre del trabajo

Estados sugeridos: `EN_TRIAGE`, `DESCUBRIENDO`, `DISEÑANDO`, `DISEÑO_READY`, `TESTS_PREVIOS`, `IMPLEMENTANDO`, `PENDIENTE_AUDITORÍA`, `AUDITORÍA_CRUZADA`, `BLOQUEADO`, `LISTO_PARA_COMMIT`, `LISTO_PARA_PUSH`, `CERRADO`.

Al cerrar, informa:
- Resultado y archivos relevantes.
- Diseño y contratos definidos, o motivo por el que no aplican.
- Pruebas ejecutadas y resultados reales.
- Auditor independiente y estado.
- Riesgos/bloqueos pendientes.

No declares un sistema terminado si frontend y backend no están integrados cuando ambos son necesarios. No llames “completa” a una API porque el backend compile si falta el flujo de usuario acordado.
