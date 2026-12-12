---
name: agent-collab-continue
description: Reanuda una tarea Agent-Collab incompleta con el mismo ID, último handoff, respuesta y cambios del workspace.
---

# Continuación Agent-Collab

Requiere el ID explícito de una tarea en estado pendiente/incompleto y la nueva instrucción del usuario. Primero revisa el último handoff y respuesta y el diff actual. No repitas el descubrimiento ni descartes cambios parciales.

Ejecuta `bash .agent-collab/bin/ac.sh --dir . --to claude|codex continue --id AC-... --message '...'`. El router conserva el ID y compacta el handoff/respuesta previos en un archivo nuevo, mantiene el rol y el modo anteriores y respeta el gate de diseño y permisos. Es una nueva llamada con contexto resumido; no promete reanudar el transcript interno, evitar cuotas ni elevar el límite de la CLI.

Declara `CONTINUE`, `COMPLETE` o `BLOCKED`, el progreso confirmado y el siguiente paso. No inicies un ciclo automático o una llamada anidada.
