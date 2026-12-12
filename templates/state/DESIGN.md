# Diseño de tarea — Agent-Collab

- **Tarea:** [identificador breve]
- **Tipo / prioridad / riesgo:** [BUG|FEATURE|REFACTOR|SECURITY] / [P0-P3] / [BAJO-MEDIO-ALTO-CRÍTICO]
- **Estado:** DRAFT
- **Responsable del diseño:** [agente]
- **Contraparte revisora:** [agente o PENDIENTE]

> No programes a partir de este borrador. Completa las secciones, cuestiona la premisa inicial y cambia el estado a `READY` solo después de comprobar evidencia, criterios y contratos. Para tareas QUICK puede omitirse este documento.

## Problema y resultado

Describe el problema observable, a quién afecta, por qué importa y cuál es el resultado medible. Separa el problema de la solución que se ha pedido.

## Evidencia del estado actual

Incluye archivos/símbolos/líneas, salidas de comandos y comportamiento reproducible. Distingue HECHOS, INFERENCIAS y SUPUESTOS. No inventes estado del repositorio.

## Usuarios y flujos

Identifica actores y flujos principales. Describe el camino normal, errores, estados vacíos, permisos y recuperación cuando corresponda.

## Criterios de aceptación

Enumera resultados observables y verificables. Incluye casos límite y requisitos no funcionales relevantes.

## Arquitectura y límites

Describe componentes, responsabilidades, flujo de datos, límites de confianza y archivos/módulos afectados. Explica qué queda fuera del alcance y por qué.

## Backend

Describe servicios, dominio, persistencia, validación, autorización, errores, eventos y operaciones externas que realmente aplican. Evita crear capas que no aporten valor.

## API y contratos

Define endpoints/esquemas/eventos, request/response, códigos de error, compatibilidad y versionado. Usa el formato nativo del stack existente. Si no aplica, explica por qué no existe una frontera API entre módulos.

## Frontend e interfaz

Mapea cada capacidad visible para una persona a pantalla, ruta o componente y a su flujo backend/API. Incluye loading, empty, success, error, validación, permisos, responsive y accesibilidad cuando aplique. Si no se requiere UI, explica por qué el producto es API-only, background o integración interna.

## Plan Test-First

Define primero tests de dominio, contrato/API, UI y end-to-end según las capas afectadas. Indica el test que debe fallar inicialmente, datos/fixtures seguros y comandos reales detectados.

## Riesgos y supuestos

Separa riesgos técnicos, seguridad, privacidad, rendimiento, mantenimiento y dependencias. Lista supuestos y qué evidencia los confirmaría o refutaría.

## Fases de implementación

Divide en tareas pequeñas y ordenadas. Define dependencias, dueño, archivos permitidos y criterio de salida por tarea. Backend y frontend pueden paralelizarse solo después de acordar el contrato.

## Decisión y estado

- **Alternativas consideradas:** al menos dos cuando exista una decisión arquitectónica real; si no, explica por qué la solución directa es suficiente.
- **Premisa inicial cuestionada:** qué parte de la petición se confirmó, corrigió o descartó.
- **Solución elegida y trade-offs:** por qué supera a las alternativas.
- **Revisión independiente:** agente, YYYY-MM-DD, READY/CHANGES_REQUESTED/PENDING.
- **Estado:** DRAFT (usar `READY` solo al completar el diseño y resolver bloqueos).
