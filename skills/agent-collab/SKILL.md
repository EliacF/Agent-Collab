---
name: agent-collab
description: Ingeniería colaborativa Claude Code y Codex con pensamiento crítico, modo ECO con bloqueo de modelos caros, contexto compacto, diseño antes de programar, Test-First y auditoría independiente.
---

# Agent-Collab v4.3 — Design-First, Token Saver y automatización útil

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
- En `HIGH-RISK`, la contraparte debe revisar el diseño antes de cambios de producción. Si no está disponible, declara el bloqueo y no finjas aprobación.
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

## 8. Automatización Claude Code ↔ Codex

Cuando la tarea se beneficie de criterio independiente:
1. El agente principal ejecuta preflight y prepara el diseño.
2. Despacha automáticamente un rol `plan` a la contraparte para cuestionar premisas y revisar arquitectura en modo lectura.
3. Procesa discrepancias y actualiza `DESIGN.md`; solo lo marca `READY` si hay base suficiente.
4. Define tests previos y asigna implementación/tests según roles.
5. Tras implementar, despacha `audit` a la otra CLI para revisar el diff real y los resultados.
6. Integra hallazgos; máximo dos rondas por desacuerdo.

Usa `scripts/bridge.sh` o `.agent-collab/bin/bridge.sh`. No asumas que una CLI está instalada o autenticada; verifica el resultado. Si no está disponible, conserva el handoff y declara revisión pendiente. No prometas despertar aplicaciones Desktop puras.

Roles:
- `plan`: crítico de producto/arquitectura, solo lectura.
- `audit`: revisor independiente del diff, solo lectura.
- `test`: tester independiente; escritura solo para tests/fixtures con `--allow-write`.
- `implement`: implementador limitado al diseño y scope; requiere `--allow-write` y diseño `READY` para `STANDARD`/`HIGH-RISK`.

No cuentes una auto-revisión como auditoría independiente. No permitas llamadas anidadas, ciclos ilimitados ni múltiples despachos simultáneos.

## 8.1. Token Saver: colaboración eficiente sin derroche

El bridge usa `ECO` por defecto. Este modo fija Codex en `gpt-6-luna` con reasoning `low` y Claude Code en `haiku` con effort `low`; rechaza otros modelos/efforts, limita el handoff a 12 KB, el diseño a 16 KB y el bridge a una única ronda. También desactiva los agentes secundarios de Codex y limita Claude a 3 turnos de solo lectura o 4 de escritura. `--watch` queda bloqueado en ECO.

- Configuración instalada: `.agent-collab/token-saver.conf`. Es un archivo `KEY=VALUE`; nunca debe cargarse con `source` ni evaluarse como código.
- `BALANCED` permite Codex Luna/Terra/Sol con reasoning `low/medium` y Claude Haiku/Sonnet con effort `low/medium`. Admite hasta dos rondas si se solicita explícitamente con `--max-rounds 2`.
- `UNLOCKED` solo se activa por elección explícita (`--token-mode UNLOCKED` o editando el archivo de configuración); permite elegir otros modelos y efforts, pero no aumenta automáticamente el número de rondas.
- Para cambiar de modo: `bash .agent-collab/bin/bridge.sh --to codex --role audit --token-mode BALANCED`.
- No delegues la misma inspección dos veces. Pasa rutas, criterios y hallazgos concretos; no vuelques logs, diffs o historiales completos. Reutiliza el resumen del agente anterior y solicita únicamente el delta.
- La selección del modelo y el effort se fijan en los argumentos del CLI, por encima de valores predeterminados del usuario. La configuración afecta a los despachos hechos por el bridge; las sesiones CLI iniciadas manualmente fuera del bridge no quedan bloqueadas.
- ECO restringe modelo, esfuerzo y contexto, pero no es un medidor exacto de tokens o coste: el consumo real también depende del tamaño de archivos que el agente necesite abrir y del uso facturado por cada proveedor. No prometas un porcentaje de ahorro ni un límite monetario que el CLI no garantice.

El objetivo es una colaboración de dos agentes con un solo handoff compacto por defecto, no una cadena de revisiones redundantes.

## 8.2 Configuración y mapa interactivo con evidencia

Al configurar un proyecto con instalación y revisión cruzada, ejecuta `bash scripts/configure-project.sh --target RUTA` desde el paquete (o `.agent-collab/bin/configure-project.sh` desde el proyecto). Codex genera `.agent-collab/PROJECT_MAP.html` a partir de las rutas reales y referencias literales encontradas; Claude recibe un único handoff breve en modo lectura/ECO para contrastar el mapa y señalar contradicciones. La respuesta se adjunta al HTML. Si Claude no está instalado o autenticado, conserva el mapa y muestra la revisión como pendiente; no inventes aprobación.

El mapa es una inspección estática: una referencia literal sin resolver es una pista para revisar, no prueba de fallo en runtime; no encontrar aristas tampoco prueba que algo esté desconectado. No ejecutes el proyecto ni leas archivos de secretos para generarlo. Abrir o regenerar el HTML no llama modelos; la revisión de Claude solo se solicita durante `configure-project.sh`.

El paquete actual no contiene un host de escritorio Rust, callback de activación gráfica ni contrato de telemetría de Codex/Claude. Una Skill CLI no puede abrir una ventana lateral al activarse. No afirmes que hay contadores por turno/sesión, caché o ahorro medido hasta integrar un host compatible y validar formatos locales de telemetría; ECO es una política de despacho, no un medidor de uso.

## 9. Auditoría independiente y disenso con evidencia

El auditor debe leer diff y archivos relevantes, no aceptar el resumen del autor. Revisa contrato, criterios, seguridad, errores, casos límite, calidad y cambios accidentales.

Registra:
- **Coincidencias:** hechos en los que ambas partes concuerdan.
- **Discrepancias:** posición de cada agente, archivo/línea, evidencia y trade-offs.
- **Mejor solución conjunta:** decisión final y razón técnica.

Clasifica hallazgos `CRÍTICO`, `ALTO`, `MEDIO`, `BAJO` o `PREFERENCIA`. Distingue errores demostrados de hipótesis. Si tras dos rondas persiste un bloqueo, registra `[CRÍTICO-XX]`, detente y escala al usuario.

## 10. Verificación eficiente

Ejecuta primero el test focalizado; después integración/suite/build/tipos/lint según alcance y riesgo. No repitas suites costosas sin cambio de código, nueva evidencia o motivo concreto. Revisa el diff final.

Comunica comandos exactos y resultados observados. Diferencia fallos preexistentes de regresiones. `NO EJECUTADO` nunca significa “pasó”.

## 11. Permisos, seguridad y Git

- Auditoría/planificación: solo lectura.
- Tests/implementación: requiere permiso de escritura explícito para el subproceso y scope delimitado.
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

No registres cada comando. No pegues logs completos si basta un fragmento. Dos fallos iguales obligan a parar y analizar causa raíz antes de reintentar.

## 13. Cierre del trabajo

Estados sugeridos: `EN_TRIAGE`, `DESCUBRIENDO`, `DISEÑANDO`, `DISEÑO_READY`, `TESTS_PREVIOS`, `IMPLEMENTANDO`, `PENDIENTE_AUDITORÍA`, `AUDITORÍA_CRUZADA`, `BLOQUEADO`, `LISTO_PARA_COMMIT`, `LISTO_PARA_PUSH`, `CERRADO`.

Al cerrar, informa:
- Resultado y archivos relevantes.
- Diseño y contratos definidos, o motivo por el que no aplican.
- Pruebas ejecutadas y resultados reales.
- Auditor independiente y estado.
- Riesgos/bloqueos pendientes.

No declares un sistema terminado si frontend y backend no están integrados cuando ambos son necesarios. No llames “completa” a una API porque el backend compile si falta el flujo de usuario acordado.
