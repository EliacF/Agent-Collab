---
name: agent-collab-audit
description: Revisión independiente de cambios Agent-Collab con evidencia y severidad; úsala al auditar una implementación o diff.
---

# Auditoría Agent-Collab

Identifica el ID y el scope vigente. Inspecciona diff real, criterios y archivos relacionados. No edites ni ejecutes pruebas. Cita archivo y línea, escenario e impacto; separa defectos comprobados de inferencias. No vuelques secretos ni el historial completo.

Si la tarea asigna la auditoría a Claude, envíala desde la sesión principal con `bash .agent-collab/bin/ac.sh --to claude audit --message '...'`. No hagas un bridge anidado. Para el bridge, usa modo `QUICK` solo si la pregunta es localizada; devuelve el ID y la respuesta literal resumida.
