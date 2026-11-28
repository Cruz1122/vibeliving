# CLAUDE.md — R4 (UI/UX y minijuegos) · `game/presentation/`

@AGENTS.md

La guía completa, común a todos los agentes, está en [`AGENTS.md`](AGENTS.md) (importada arriba). **No dupliques reglas aquí**: si cambia una regla, edita `AGENTS.md`. Este archivo solo agrega lo específico de Claude Code.

## Solo para Claude Code

- **MCP de Godot** (`/mcp` → `godot`): `get_godot_version`, `run_project` (con `scene` para abrir una escena concreta), `get_debug_output` y `stop_project` sirven para ejecutar escenas con ventana y leer la consola. Si el MCP no está conectado, usa los comandos de Godot de `AGENTS.md`.
- Las capturas de verificación y los scripts temporales van al directorio scratchpad de la sesión, nunca dentro del repo.
