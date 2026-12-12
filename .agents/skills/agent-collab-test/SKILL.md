---
name: agent-collab-test
description: Diseña y ejecuta pruebas focalizadas primero para cambios Agent-Collab; Codex es el responsable de tests.
---

# Tests Agent-Collab

Contrasta diseño READY y contrato; reproduce el fallo con una prueba focalizada antes de cambiar producción. Codex escribe y ejecuta los tests. Claude no edita ni ejecuta tests: desde su sesión principal puede solicitar la fase mediante `bash .agent-collab/bin/ac.sh --to codex test --message '...'`.

Registra comando exacto, estado de salida y limitaciones. No alteres un test para fabricar un pase.
