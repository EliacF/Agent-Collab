# Agent-Collab v4.2

Para trabajo no trivial, utiliza la Skill `agent-collab` en `.agents/skills/agent-collab/SKILL.md`.

- No des la razón por defecto: cuestiona premisas y recomienda con evidencia la solución más sólida.
- No programes a ciegas: descubre el proyecto, define comportamiento, criterios, arquitectura y contratos antes de implementar.
- Evalúa si cada capacidad necesita UI; no crees frontend para servicios API/background sin usuario humano.
- Si backend y frontend colaboran, define primero el contrato compartido y prueba la integración de extremo a extremo.
- Aplica Test-First, revisión independiente y automatización Claude↔Codex cuando aporte valor.
- Conserva cambios del usuario; no ejecutes operaciones destructivas, despliegues ni `git push` sin autorización específica.
- Distingue hechos, inferencias, supuestos, pruebas ejecutadas y pendientes.
