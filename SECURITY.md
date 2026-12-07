# Seguridad

No publiques credenciales, tokens, claves privadas, `.env`, datos personales ni dumps de producción en issues, pull requests, handoffs o archivos de estado.

Para informar una vulnerabilidad en este repositorio, utiliza el canal privado de reporte de vulnerabilidades de GitHub si está habilitado. Si no está habilitado, contacta con los mantenedores por un canal privado antes de divulgar detalles explotables.

Agent-Collab es un conjunto de instrucciones y scripts locales; no constituye una garantía de seguridad ni sustituye controles de acceso, análisis específico, revisión humana o CI.

## Bridge local

- El modo `audit` es de solo lectura y `plan` no modifica archivos. `test` e `implement` requieren `--allow-write`; nunca se desactiva el sandbox ni se usa YOLO.
- No ejecutes el bridge en repositorios no confiables sin revisar primero sus archivos, scripts, instrucciones y configuraciones. El CLI contraparte recibe acceso al workspace.
- Claude Code en modo `-p` puede ejecutar hooks y conectar MCP definidos por la configuración del proyecto. El bridge limita Claude a fuentes de ajustes de usuario y deshabilita la configuración MCP del proyecto; conserva los permisos de usuario y no usa `--bare`, porque ese modo no reutiliza la sesión OAuth de suscripción.
- Codex CLI solo carga `.codex/config.toml` de proyecto cuando el proyecto es confiable, pero los MCP configurados allí pueden ejecutar comandos fuera del sandbox. El bridge no desactiva la configuración MCP de Codex: revisa `.codex/config.toml` y no marques como confiable un repositorio que no hayas auditado.
- El handoff tiene límite de 32 KiB, se copia a un temporal privado y se elimina al terminar. No incluyas secretos ni datos privados.
- El watcher solo puede despertar un CLI instalado y autenticado. No puede abrir sesiones nuevas en las aplicaciones Desktop puras.
- El bridge bloquea despachos simultáneos/anidados y limita la tarea a dos rondas.


## Design-first y preflight

- `preflight.sh` lee nombres de archivos, directorios, manifests y estado Git; no ejecuta el proyecto ni debe imprimir valores de variables de entorno. El informe puede contener la ruta local del proyecto, rama y número de cambios; por defecto `.agent-collab/PREFLIGHT.md` está ignorado por Git.
- `design-check.sh` valida estructura, secciones y estado `READY`; no demuestra que la arquitectura sea correcta. El criterio técnico requiere revisión del agente responsable y, para `HIGH-RISK`, una contraparte independiente.
- El bridge bloquea despachos `test` e `implement` de modo `STANDARD`/`HIGH-RISK` cuando el diseño está ausente o incompleto. La Skill instruye al agente principal a no editar código sin diseño, pero ningún archivo de instrucciones puede impedir por sí solo que un agente o una persona escriba código fuera del bridge.
- No marques un diseño como `READY` para saltarte el control. Actualízalo si la inspección descubre contradicciones, cambios de alcance o contratos distintos.
