---
name: agent-collab-status
description: Consulta el último estado, bloqueo o resultado registrado de Agent-Collab sin invocar un modelo.
---

# Estado Agent-Collab

Ejecuta `bash .agent-collab/bin/ac.sh --dir . status`. Lee solo el ID activo y las últimas filas necesarias del registro. No llames a Claude/Codex ni conviertas `PENDIENTE` en éxito.
