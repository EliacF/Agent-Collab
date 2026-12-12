# Changelog

## [Unreleased]

### Agent-Collab v4.4 — router y continuación por checkpoint
- ECO ahora enruta y valida el modelo según el agente destinatario; una preferencia almacenada para Codex no impide una consulta a Claude, y Codex en ECO se fuerza a Luna/low.
- Añadido `scripts/ac.sh` para comandos comunes de auditoría, investigación, plan, test, implementación, revisión, continuación, mapa y estado. Cada despacho obtiene un handoff y respuesta nuevos, conserva el ID y registra el evento sin tocar `HANDOFF.md`.
- Añadido `continue --id AC-...`: nuevo despacho con los últimos fragmentos de handoff/respuesta, mismo rol y modo; deja los artefactos anteriores intactos. Se documenta que no reanuda el transcript ni sortea cuotas/turnos de las CLI.
- Instalador instala skills de tarea para Codex y slash commands agrupados `/agent-collab:*` para Claude; conserva los existentes y puede respaldar su actualización mediante `--update-skills`.
- El mapa detecta ahora el router y sus skills/comandos instalables al dibujar conexiones.
- Añadidas pruebas de enrutamiento cruzado, adaptadores nativos, registro, mapa local y continuidad por checkpoint.
- Claude revisó el diseño AC-CONSULTA-20261211T124231Z-297 y detectó un fallo real de ECO que quedó cubierto por una regresión.

### Colaboración Claude ↔ Codex por turnos
- Las Skills consultan una vez a la contraparte antes de responder sustantivamente en tareas no triviales.
- Definido el flujo Codex investiga y prueba, Claude implementa y autoevalúa; ambos evalúan fases distintas sin ciclos automáticos.
- `ask-claude.sh` incluye ID de consulta y formato de acuse para correlacionar el turno.
- Añadida prueba focal del protocolo, sincronización de Skills y recepción del acuse.
- Claude alcanzó su límite de sesión antes de implementar; Codex completó el cambio.

### Rutas multiplataforma
- Normalizadas rutas Windows con `cygpath` en Git Bash y `wslpath` en WSL antes de leer o escribir destinos.
- Aplicada la conversión a instalación, configuración, bridge, preflight, mapa, validación y comprobación de diseño.
- Añadidas regresiones con rutas Windows que contienen espacios.
- Cambiado `codex exec` a `--config approval_policy=...` para mantener las políticas sin usar el flag que codex-cli 0.142.4 rechaza.
- Verificado el flujo Codex del bridge con pruebas simuladas para lectura (`never`) y escritura (`on-request`), manteniendo sus sandboxes.
- Documentado el canal compartido Codex→Claude: Codex planifica, ordena, prueba e integra; Claude implementa solo el alcance ordenado y no toca pruebas.
- Habilitada la consulta inversa Claude→Codex desde sesiones principales, sin permitir llamadas anidadas desde el bridge.
- ECO usa `gpt-6.2-sol` con reasoning low, validado con el CLI autenticado disponible; `gpt-6-luna` no estaba en el catálogo de esa cuenta.
- Bridge detecta un shim Codex no ejecutable en WSL y recurre a `codex.exe`; desactiva agentes secundarios con `--disable multi_agent`.
- Enrutamiento obligatorio de Claude por trabajo: Haiku para investigación/redacción y Sonnet para código/tests; el fallback permanece en la familia elegida incluso si la preferencia del archivo de configuración difiere.
- El configurador genera el mapa HTML antes de llamar a Claude y conserva ese artefacto cuando el bridge falla; la revisión solo se adjunta cuando es válida.
- La Skill documenta diagnóstico de fallos de comunicación, códigos de salida, respuesta incompleta por límite de turnos y reintentos basados en causa raíz.
- Añadidas regresiones para selección de modelo por trabajo, fallback y persistencia del mapa interactivo ante fallo Claude.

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
