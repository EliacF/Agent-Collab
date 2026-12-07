# Contribuir

1. Edita la fuente maestra `skills/agent-collab/SKILL.md`.
2. Sincroniza las copias: `bash scripts/sync-skills.sh`.
3. Ejecuta:
   ```bash
   bash -n scripts/*.sh tests/*.sh
   bash scripts/validate.sh --tests
   ```
4. Mantén `CLAUDE.md` y `AGENTS.md` breves; la lógica extensa pertenece a la Skill.
5. No añadas un documento, dependencia o automatización si no elimina un coste o riesgo real.
6. No afirmes que Claude/Codex se comunicaron o que CI pasó sin evidencia.
7. Actualiza README y CHANGELOG cuando cambie el comportamiento público.

Las contribuciones deben preservar instrucciones/estado del usuario y no incluir secretos ni datos personales.
