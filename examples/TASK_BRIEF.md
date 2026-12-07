# Brief de tarea — ejemplo mínimo

- **Objetivo:** corregir el error al guardar una preferencia vacía.
- **Tipo / prioridad / riesgo:** `BUG` / `P2` / `MEDIO`.
- **Scope:** `src/preferences/` y sus tests.
- **No-scope:** rediseño de configuración.
- **Aceptación:** una preferencia vacía se normaliza al valor por defecto; preferencias válidas se conservan.
- **Prueba previa:** test de regresión que falla con el comportamiento actual.
- **Auditor:** agente distinto del implementador.
