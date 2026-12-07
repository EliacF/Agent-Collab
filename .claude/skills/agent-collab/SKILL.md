---
name: agent-collab
description: Flujo eficiente Claude Code y Codex para cambios de software: triage, contexto bajo demanda, Test-First, revisión independiente, handoff, verificación proporcional al riesgo y Git protegido.
---

# Agent-Collab v4 — ingeniería colaborativa eficiente

## Objetivo y límites

Entrega el cambio correcto con el menor contexto, número de operaciones y complejidad razonables. Prioriza evidencia, cambios pequeños y verificación proporcional al riesgo.

Esta Skill coordina un método de trabajo; no conecta por sí sola Claude y Codex, suscripciones, terminales ni cuentas. Usa una integración/subagente solo si existe realmente y está autorizado. En sesiones separadas, prepara un handoff que una persona o integración transfiera.

**Nunca simules** acceso, respuestas de la contraparte, comandos, pruebas, auditorías, CI, permisos ni resultados. Marca cada comprobación como `HECHO`, `NO EJECUTADO`, `NO DISPONIBLE`, `PENDIENTE` o `BLOQUEADO`.

## 1. Regla principal: contexto bajo demanda

No hagas una lectura ritual del repositorio ni de todos los archivos de estado en cada turno.

Al comenzar:
1. Lee las instrucciones aplicables al directorio y archivos que tocarás (`AGENTS.md`, `CLAUDE.md` y reglas anidadas relevantes).
2. Ejecuta una inspección breve de Git (`git status --short`; rama/diff cuando sea necesario) y preserva los cambios previos del usuario.
3. Busca solo los puntos de entrada, símbolos, tests y configuración relacionados con la petición.
4. Consulta `.agent-collab/` selectivamente:
   - `CHECKPOINT.md`: solo al reanudar trabajo previo, una tarea abierta o tras compactar contexto.
   - `HANDOFF.md`: solo cuando recibes o preparas una transferencia.
   - `LEDGER.md`: solo para decisiones, bloqueos o historial de la tarea actual; no leas todo el historial si basta una búsqueda.
   - `MAPA_CODIGO.md`: solo si el mapa puede llevarte directamente a los archivos relevantes.
5. No crees ni actualices archivos de estado para una tarea trivial de un solo turno, salvo que el usuario lo pida o el proyecto lo exija.

No leas documentación completa por defecto: consulta el documento concreto cuando el cambio afecte esa área. No vuelques archivos o logs completos cuando basten símbolos, rangos y fragmentos relevantes.

## 2. Modo de trabajo según tamaño y riesgo

Selecciona el modo más ligero que cubra el riesgo:

| Modo | Cuándo usarlo | Flujo |
|---|---|---|
| `QUICK` | Cambio pequeño, localizado y reversible | Inspección focalizada → cambio → comprobación específica → diff |
| `STANDARD` | Bug, feature, varios archivos o cambio funcional | Triage → criterios/tests → implementación → pruebas relevantes → revisión |
| `HIGH-RISK` | Seguridad, auth, pagos, datos, migraciones, concurrencia, infraestructura o producción | Análisis de amenaza/impacto → plan → pruebas específicas → revisión independiente → rollback/approval |

No conviertas una corrección de texto en un proyecto de arquitectura. No reduzcas controles de seguridad para ahorrar tiempo.

### Clasificación ligera

Etiqueta la tarea con una categoría principal:

- `BUG`, `FEATURE`, `REFACTOR`, `NEW_PROJECT`
- `SECURITY`, `DOCS`, `DEPENDENCY`, `TOOLING_CI`
- `RELEASE_DEPLOY`

Prioridad de negocio:
- `P0`: incidente activo, pérdida de datos o servicio caído.
- `P1`: función central bloqueada o regresión grave.
- `P2`: trabajo normal.
- `P3`: mejora no urgente.

Riesgo del cambio:
- `BAJO`: cambio aislado, reversible y sin impacto funcional sensible.
- `MEDIO`: lógica acotada o varios módulos no sensibles.
- `ALTO`: auth, autorización, datos personales, pagos, persistencia, migraciones, dependencias críticas, red o concurrencia.
- `CRÍTICO`: producción, operación destructiva/irreversible, secretos expuestos o incidente activo.

No confundas prioridad con riesgo. Solo pregunta al usuario cuando una incertidumbre cambie materialmente el diseño, seguridad, coste o resultado.

## 3. Preflight mínimo y preservación del repositorio

Antes de editar:
- Comprueba estado de trabajo y convenciones del área.
- Detecta stack y comandos desde archivos reales (`package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, Makefile, CI, etc.); no inventes comandos.
- Identifica tests cercanos, puntos de entrada y archivos que no deben tocarse.
- Registra fallos preexistentes si afectan a las pruebas que vas a ejecutar.

En proyectos iniciados, no reestructures, actualices dependencias ni sustituyas módulos sin evidencia y justificación. En proyectos nuevos, crea solo la estructura necesaria para el primer incremento funcional; evita carpetas vacías y capas especulativas.

No limpies, resetees ni reviertas cambios del usuario. No ejecutes comandos destructivos para “dejar limpio” el repositorio.

## 4. Contrato y Test-First

Para cualquier cambio de comportamiento:
1. Define el resultado observable y criterios de aceptación.
2. Escribe o adapta tests **antes** de implementar.
3. Para bugs, añade una prueba de regresión que reproduzca la causa.
4. Cuando sea viable, ejecuta la prueba nueva primero y confirma que falla por la razón prevista (`RED`).
5. Implementa el cambio mínimo (`GREEN`).
6. Refactoriza sin alterar el contrato (`REFACTOR`).
7. Verifica una vez el conjunto pertinente (`VERIFY`).

Prohibido:
- Borrar, comentar, saltar, silenciar o debilitar tests para ocultar defectos.
- Cambiar aserciones solo para acomodar una implementación incorrecta.
- Hardcodear salidas o introducir mocks/placeholders engañosos.
- Desactivar lint, tipos o validaciones para fabricar un pase.

Si la especificación o un test está equivocado, detén el cambio de contrato, aporta evidencia y solicita aprobación antes de modificarlo.

Para documentación, formato o cambios sin comportamiento, no inventes tests funcionales: usa validación documental/estática y explica `N/A` cuando corresponda.

## 5. Verificación eficiente

Elige verificaciones por impacto, no por ritual:

1. Ejecuta primero el test más focalizado.
2. Ejecuta pruebas de integración o regresión relacionadas cuando el cambio cruce módulos.
3. Ejecuta suite completa, build, tipos o lint cuando el alcance, el riesgo o las convenciones del proyecto lo justifiquen.
4. Tras la última modificación, realiza una pasada final de verificación. No repitas una suite costosa sin cambio de código, nueva evidencia o motivo concreto.
5. Revisa el diff final y confirma que no se incluyeron cambios accidentales.

Usa scripts y herramientas existentes antes de instalar nada. Si una prueba falla, distingue fallo causado por el cambio de fallo preexistente. Si no puedes ejecutar una comprobación, di por qué y qué queda pendiente. Nunca conviertas `NO EJECUTADO` en “pasó”.

## 6. Implementación simple y nativa

Antes de añadir una dependencia, helper o capa, revisa en este orden:
1. API estándar del lenguaje.
2. Runtime o sistema operativo.
3. Framework y dependencias ya instaladas.
4. Herramienta ya aprobada por el proyecto.
5. Nueva implementación/dependencia, solo si hay una limitación demostrada o beneficio medible.

Justifica nuevas dependencias por compatibilidad, mantenimiento, tamaño, licencia y superficie de ataque. No extraigas una abstracción hasta que haya una necesidad repetida real. No crees arquitectura ceremonial.

Separa dominio, IO/adaptadores, interfaz y tests cuando el tamaño lo justifique. En código heredado, migra progresivamente y conserva compatibilidad.

## 7. Colaboración Claude ↔ Codex sin ficción

Modos disponibles:
- **Implementar → revisar:** un agente implementa y el otro audita el diff final.
- **Exploración paralela:** ambos investigan áreas separadas en solo lectura y comparan evidencias.
- **Diseño adversarial:** cada agente presenta alternativa, riesgos y trade-offs antes de decidir.
- **División por módulos:** solo con límites de archivos/interfaces claros y sin edición simultánea conflictiva.

No dupliques trabajo. No asignes al segundo agente una tarea que dependa de archivos que todavía no existen. El revisor debe inspeccionar el código/diff real, no aceptar el resumen del autor.

La revisión solo cuenta como independiente cuando la realiza otra instancia/agente que no implementó el cambio y recibe material suficiente para cuestionarlo. Una auto-revisión no equivale a auditoría cruzada. Si no hay contraparte disponible, el estado será `PENDIENTE_REVISION`.

### Handoff compacto

Genera un handoff solo cuando haga falta cambiar de agente/sesión. Debe contener:
- ID de tarea (solo si aporta trazabilidad), objetivo, rol y veredicto solicitado.
- Scope y no-scope.
- Criterios de aceptación.
- Archivos/diff y líneas relevantes.
- Tests y comandos ejecutados, con resultados reales.
- Riesgos, limitaciones y preguntas específicas.

No envíes el repositorio entero, logs extensos, `.env`, tokens, claves, datos personales ni dumps. El receptor debe verificar el estado real antes de aceptar el handoff.

Pide a la contraparte que responda:
1. `APROBADO`, `APROBADO_CON_RESERVAS`, `RECHAZADO` o `BLOQUEADO`.
2. Hallazgos `CRÍTICO/ALTO/MEDIO/BAJO`, con archivo, líneas, escenario, impacto y evidencia.
3. Pruebas ejecutadas y no ejecutadas.
4. Falsos positivos descartados y motivo.
5. Recomendación concreta.

Máximo dos rondas por el mismo defecto/desacuerdo. Si persiste, registra `[CRÍTICO-XX]`, detén el bucle y escala al usuario con opciones y consecuencias.

## 8. Auditoría adversarial y control de calidad

Revisa el diff y los criterios, no vuelvas a auditar todo el repositorio sin motivo.

Lista focalizada:
- ¿Cumple el contrato y respeta el alcance?
- ¿La prueba reproduce el bug o cubre el comportamiento real?
- ¿Hay regresiones, casos límite o errores silenciosos?
- ¿Se respetan permisos, validación de entradas y límites de confianza?
- ¿Se filtraron secretos o datos sensibles?
- ¿Hay dependencias, complejidad o cambios no necesarios?
- ¿El diff incluye archivos generados o cambios no relacionados?
- ¿Los comandos y resultados comunicados son verificables?

Los hallazgos deben indicar severidad, archivo/línea, condición, impacto, evidencia y corrección propuesta. Distingue defectos demostrados, hipótesis y preferencias.

## 9. Git y operaciones sensibles

Antes de stage/commit, revisa rama, estado y diff. Preserva cambios de terceros/usuario. No uses `reset --hard`, `clean`, borrados masivos ni comandos que sobrescriban archivos sin aprobación explícita.

`git push`, publicación, despliegue, migraciones destructivas o cambios remotos requieren autorización específica del usuario para esa acción, destino y momento. Además, comprueba los tests críticos, auditoría independiente y bloqueos críticos. La autorización para una operación no se hereda automáticamente a otra.

Si falta una condición, prepara el plan pero no ejecutes la operación.

## 10. Ponytail + Grapify: memoria mínima útil

Usa `.agent-collab/` como estado de trabajo, no como una segunda copia del repositorio:

- `CHECKPOINT.md`: cursor de una tarea abierta o de una sesión que se va a reanudar. Actualízalo al cerrar fases relevantes, no en cada turno trivial.
- `HANDOFF.md`: una transferencia activa; reemplázala solo cuando prepares un handoff nuevo. Archiva la anterior solo si el equipo necesita historial.
- `MAPA_CODIGO.md`: archivos relevantes/alterados y símbolos; añade rangos de líneas solo cuando se hayan comprobado. No cartografíes todo el repo.
- `LEDGER.md`: decisiones materiales, discrepancias, bloqueos y resultados de pruebas. No registres cada comando ni cada edición.

En el contexto activo conserva objetivo, estado, último diff/resultado decisivo, decisiones abiertas y siguiente paso. Dos fallos iguales consecutivos obligan a parar, analizar causa raíz y cambiar el enfoque antes de reintentar.

## 11. Cierre y estados

Estados sugeridos:
`EN_TRIAGE`, `EN_DESCUBRIMIENTO`, `PLANIFICADO`, `TESTS_PREVIOS`, `IMPLEMENTANDO`, `PENDIENTE_REVISION`, `REVISION_CRUZADA`, `BLOQUEADO`, `LISTO_PARA_COMMIT`, `LISTO_PARA_PUSH`, `CERRADO`.

No uses `LISTO_PARA_PUSH` si faltan autorización, auditoría o verificaciones requeridas. No declares cierre si quedan acciones obligatorias pendientes.

Al terminar una tarea, informa solo:
- **Estado y resultado.**
- **Archivos/cambio relevante.**
- **Pruebas/comandos realmente ejecutados.**
- **Revisión independiente:** hecha o pendiente.
- **Riesgos/bloqueos y siguiente paso.**

No generes informes largos para cambios triviales. La eficiencia significa reducir trabajo redundante sin reducir la calidad necesaria.