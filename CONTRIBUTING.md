# Contribuir a Agent-Collab v4.2

1. Edita la fuente maestra `skills/agent-collab/SKILL.md`.
2. Sincroniza las copias con `bash scripts/sync-skills.sh`.
3. Ejecuta las comprobaciones:
   ```bash
   bash -n scripts/*.sh tests/*.sh
   bash scripts/validate.sh --tests
   ```
4. Para cambios de comportamiento, actualiza primero tests/criterios; no debilites pruebas para ocultar defectos.
5. Mantén `DESIGN.md` y el gate de diseño coherentes con el flujo de trabajo.
6. No afirmes que la contraparte real participó o que CI pasó sin evidencia verificable.
7. No añadas dependencias, módulos, UI o automatizaciones si no resuelven una necesidad demostrada.
8. Actualiza README y CHANGELOG cuando cambie el comportamiento público.

Las contribuciones deben preservar instrucciones/estado del usuario y no incluir secretos ni datos personales.
