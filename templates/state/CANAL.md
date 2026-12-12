# Canal Codex ↔ Claude

Estado: ACTIVO. Este archivo registra la coordinación en el mismo repositorio; no envía notificaciones ni despierta otra sesión. Para tareas no triviales iniciadas bajo Agent-Collab, haz una consulta cruzada con la contraparte antes del plan o respuesta sustantiva; declara si no está disponible.

## Reglas del canal

- Codex escribe únicamente en `## Codex`; Claude escribe únicamente en `## Claude`.
- Lo más reciente va al principio de la sección correspondiente. No se borran ni reescriben mensajes anteriores.
- Cada tarea tiene un ID estable. Claude responde con el mismo ID que recibió en la orden.
- La consulta previa, la orden, la implementación, las pruebas y la evaluación conservan el mismo ID. Un ciclo normal no repite consultas ni encadena revisiones automáticas.
- Codex mantiene `REGISTRO.md` append-only y añade allí cada orden, respuesta, prueba o bloqueo; Claude no edita el registro.
- Si la tarea se inicia en Claude, Claude consulta a Codex en solo lectura desde su sesión principal usando el plugin o `--to codex --role plan`/`audit`, con un handoff nuevo `FROM_CLAUDE-<ID>.md`. Codex devuelve el criterio y conserva la decisión. No se permite desde un subproceso del bridge.
- No se usa ni sobrescribe `HANDOFF.md` para esta conversación: puede contener otra transferencia activa.
- Mensajes concretos y breves: rutas, hallazgos, criterios y resultados; sin secretos ni volcados de logs/diffs.

## Reparto obligatorio de responsabilidades

| Trabajo | Codex | Claude |
|---|---|---|
| Triage, requisitos, arquitectura y plan | Responsable | Sigue el plan vigente |
| Decide alcance, archivos permitidos y criterios | Responsable | No amplía ni cambia el alcance |
| Diseña, añade y ejecuta pruebas | Responsable | No crea, edita ni ejecuta pruebas |
| Implementa código de producción asignado | Coordina y revisa | Responsable de la implementación ordenada |
| Evaluación del cambio | Revisa diff y pruebas | Autoevalúa decisiones/riesgos en la entrega |
| Integra, verifica y decide el resultado | Responsable | Informa cambios y bloqueos; no declara pruebas pasadas |

Codex puede programar si el usuario reasigna explícitamente esa tarea. Claude no modifica tests, contratos ni instrucciones del repositorio (`AGENTS.md`, `CLAUDE.md`); tampoco modifica el registro ni archivos fuera del código asignado y su sección de `CANAL.md`. Si la orden es contradictoria, insegura o imposible, Claude responde `BLOQUEADO` o `PREGUNTA` con evidencia y espera; no improvisa otra solución.

## Ciclo de una tarea

1. El agente que recibe el pedido crea un ID y consulta una vez a la contraparte con una pregunta focalizada y contexto mínimo.
2. Codex contrasta la respuesta con el proyecto, fija alcance/criterios y escribe una `ORDEN`; si el usuario inició en Claude, la orden de Codex es requisito para implementar.
3. Codex prepara pruebas de regresión primero; Claude implementa únicamente la orden vigente y autoevalúa decisiones/riesgos en la misma entrega. Claude no prueba ni declara pruebas pasadas.
4. Codex ejecuta pruebas, revisa el diff y registra su evaluación independiente.
5. Codex integra y publica el resultado con el mismo ID. Cierra el ciclo; una nueva consulta requiere defecto fuera del alcance o petición del usuario.
6. Codex añade cada evento al final de `REGISTRO.md`. Una prueba no ejecutada se marca `NO EJECUTADA`.

La comunicación puede hacerse leyendo/escribiendo este archivo o mediante un handoff explícito que cite el ID. El bridge no lee automáticamente todo el canal; no envíes el historial completo cuando baste la orden vigente.

## Formato de mensaje

    ### [ID] AAAA-MM-DD HH:MM UTC — ESTADO
    Objetivo:
    Evidencia/rutas:
    Archivos permitidos:
    Criterios de aceptación:
    Límites:
    Respuesta o resultado:
    Evaluación/acuse: `ID: <ID> | ESTADO: ...`

Estados de Codex: `ORDEN`, `ACEPTADO`, `RECHAZADO`, `PRUEBA_OK`, `PRUEBA_FALLA`, `NO EJECUTADA`, `CERRADO`.
Estados de Claude: `EN_CURSO`, `HECHO`, `BLOQUEADO`, `PREGUNTA`.

## Codex — planifica, ordena, prueba e integra

<!-- Codex escribe aquí, lo más nuevo arriba. -->

## Claude — implementa solo la orden vigente; no prueba

<!-- Claude escribe aquí, lo más nuevo arriba. -->
