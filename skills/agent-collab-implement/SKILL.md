---
name: agent-collab-implement
description: Implementación acotada entre Claude Code y Codex con ID, diseño READY, archivos permitidos y checkpoint.
---

# Implementación Agent-Collab

Codex crea tests, diseño y una orden con ID, scope y criterios antes de delegar. Para delegar producción a Claude, ejecuta `bash .agent-collab/bin/ac.sh --to claude implement --mode STANDARD --message '...'`. Claude implementa solo la orden vigente; no cambia tests ni ejecuta tests. No hagas push, despliegue o migración destructiva.

Si el CLI llega a su límite, conserva el ID, handoff y cambios parciales. Revisa el último estado antes de continuar; no repitas el trabajo ni amplíes alcance. Declara explícitamente `CONTINUE`, `COMPLETE` o `BLOCKED` y qué queda pendiente.
