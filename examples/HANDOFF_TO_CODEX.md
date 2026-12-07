# Handoff de ejemplo para Codex

Usa `.agents/skills/agent-collab/SKILL.md`.

Actúa como auditor independiente del diff de la tarea `AC-20261207-preference-default`. Vuelve a inspeccionar el estado actual y revisa solo los archivos del scope. Contrasta el diff con estos criterios:

1. El valor vacío usa el default definido por el dominio.
2. Los valores válidos se conservan.
3. La prueba de regresión reproduce el bug antes del fix.
4. No se modifican archivos fuera del scope.

Devuelve `APROBADO`, `APROBADO_CON_RESERVAS`, `RECHAZADO` o `BLOQUEADO`; incluye hallazgos por severidad con archivo/líneas, pruebas ejecutadas y no ejecutadas y evidencia. No supongas que los resultados del implementador son correctos.
