# Changelog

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
