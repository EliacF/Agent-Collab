# Changelog

## [4.3.0] - 2026-12-08

### Ahorro de tokens y control de modelos
- Añadido TOKEN SAVER con ECO como política predeterminada: Codex `gpt-6-luna`/reasoning low y Claude `haiku`/effort low.
- El modo ECO rechaza modelos y esfuerzos fuera de su allowlist, limita el bridge a una ronda y bloquea `--watch`.
- Reducidos los límites de contexto de HANDOFF/DESIGN y los turnos de Claude; desactivados los agentes secundarios de Codex.
- Añadidos modos BALANCED y UNLOCKED con elección explícita.
- Añadida configuración segura KEY=VALUE en `.agent-collab/token-saver.conf`; nunca se evalúa como shell.
- Ampliadas pruebas de bridge e instalación para verificar el pinning de modelos y el bloqueo ECO.


## [4.2.0] - 2026-12-07

### Pensamiento crítico y diseño previo
- Añadido protocolo explícito de anticomplacencia: distinguir problema, objetivo, premisas y solución solicitada; contrastar alternativas y recomendar con evidencia.
- Añadida puerta Design-First para tareas STANDARD/HIGH-RISK mediante `.agent-collab/DESIGN.md` y `design-check.sh`.
- Añadida detección inicial del proyecto con `preflight.sh`, sin ejecutar código ni inspeccionar secretos.
- Definida arquitectura por capacidades: UI para flujos humanos, sin frontend forzado para APIs/worker/background.
- Requeridos contratos compartidos antes de paralelizar backend y frontend.
- Añadidas pruebas por capa: dominio, API/contrato, UI, integración y E2E según impacto.

### Automatización y calidad
- El bridge incluye el diseño en el contexto de la contraparte y bloquea roles de escritura STANDARD/HIGH-RISK si el diseño no está completo y READY.
- El rol `plan` se refuerza como revisión adversarial de producto/arquitectura.
- Instalador actualizado para DESIGN.md, preflight y design-check con preservación de archivos y actualización explícita de herramientas.
- Ampliadas pruebas de diseño, gate de escritura y detección preflight.

## [4.1.0] - 2026-12-07

### Comunicación local Claude Code ↔ Codex
- Añadido `scripts/bridge.sh` para despachar un turno no interactivo a Codex CLI o Claude Code CLI con la sesión local existente.
- Añadidos roles `audit`, `plan`, `test` e `implement`; auditoría/planificación quedan en solo lectura por defecto.
- Escritura exige `--allow-write`; Codex usa `workspace-write` con aprobaciones `on-request` y Claude Code usa `acceptEdits` con prompts no aprobados denegados.
- Añadidos límites estrictos de dos rondas, lock de concurrencia, bloqueo de llamadas anidadas, validación de handoff y límites de tamaño.
- Añadido `--watch` para observar cambios en `HANDOFF.md` cuando el CLI destino está disponible. No intenta despertar aplicaciones Desktop.

### Instalación y calidad
- El instalador copia el bridge a `.agent-collab/bin/bridge.sh`.
- Las actualizaciones del bridge requieren `--update-bridge` y guardan backup; por defecto se preserva el script existente.
- Añadidas pruebas automatizadas con CLIs simulados para permisos, despacho, lock, rondas y watcher.
- Documentado el flujo bidireccional, autenticación local y límites reales del modo Desktop.



## [4.0.0] - 2026-12-07

### Cambios principales
- Cambio de lectura obligatoria de todos los archivos de estado a contexto bajo demanda.
- Fuente maestra de Skill compartida y copias sincronizadas para Claude Code y Codex.
- Tres modos de trabajo: QUICK, STANDARD y HIGH-RISK.
- Verificación focalizada y proporcional al alcance/riesgo.
- Estado compartido reducido a decisiones y trabajo activo, evitando registros ceremoniales.
- Handoff compacto y revisión independiente explícita.

### Instalación y calidad
- Instalador con `--dry-run` y `--update-skills`.
- Backup antes de actualizar Skills existentes.
- Preservación de `CLAUDE.md`, `AGENTS.md` y archivos de estado.
- Script para sincronizar Skill y validar divergencias.
- Pruebas de regresión para instalación, idempotencia y preservación de archivos.
- CI de GitHub para validar el paquete.
