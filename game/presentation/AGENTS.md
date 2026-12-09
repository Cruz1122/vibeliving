# AGENTS.md — R4 (UI/UX y minijuegos) · `game/presentation/`

Guía para **cualquier agente de IA** (Codex, Copilot, Cursor, Gemini, Claude Code, etc.) y para las personas que trabajan como **R4** en VibeLiving. Léela completa antes de tocar código.

> **Fuente única:** este archivo es la guía canónica. `CLAUDE.md` lo importa (`@AGENTS.md`) y solo añade notas específicas de Claude Code. Cualquier regla nueva se escribe **aquí**, no en `CLAUDE.md`.

## Rol y qué se puede tocar

- Rol: **R4 (`@GuzGuz0208`)**, Developer de UI/UX y minijuegos, además de **Scrum Master** del equipo.
- **Único directorio donde escribo código: `game/presentation/`.**
- Puedo proponer (solo vía PR con aprobaciones) archivos en `docs/contracts/` (dueño R1; requiere aprobación de R1 y de los dueños afectados).
- **Nunca edito**: `project.godot`, `.github/`, `tools/`, `tests/`, `game/app/`, `game/core/`, `game/gameplay/`, `game/world/`, `game/content/`, `docs/design/`, `docs/qa/`. Si algo de eso es necesario, abro un issue para su dueño y sigo con un stub.
- Tampoco modifico: fórmulas de barras, economía, movimiento FPS, geometría del mundo ni configuración global.

| Dueño | Áreas |
|---|---|
| R1 `@Cruz1122` | `project.godot`, `game/app/`, `game/core/`, `docs/adr/`, `docs/contracts/`, `tests/`, `tools/`, `.github/` |
| R2 `@joseDanielRestrepoOrozco` | `game/gameplay/` |
| R3 (temporal `@Cruz1122`; `@juanDiegoR63`) | `game/world/` |
| R4 `@GuzGuz0208` | `game/presentation/` |
| R5 `@altamayo02` | `game/content/`, `docs/design/`, `docs/qa/`, `docs/sources/` |

## Flujo de Git (obligatorio)

1. Rama base: **`dev`** (predeterminada). Nunca trabajar en `main` ni mergear a `main`.
2. `git switch dev && git pull`, luego `git switch -c feat/<n>-<slug>` (o `fix/`, `docs/`), donde `<n>` es el número del issue.
3. Commits pequeños y en inglés o español, con prefijo (`feat:`, `fix:`, `docs:`, `chore:`).
4. Antes de abrir la PR: `python tools/validate_structure.py` y la prueba de Godot (abajo).
5. PR hacia **`dev`** usando `.github/pull_request_template.md` completo. Si toca carpetas de otro dueño, pedir su **approve** (y dividir la PR si es posible).
6. Nadie aprueba su propia PR. Pedir revisión a otra persona. Hacer merge solo con approve y CI en verde.
7. Cada PR referencia su issue (`Closes #n`) y deja evidencia (captura/GIF) de la escena funcionando.

## Reglas de arquitectura (de `docs/architecture.md`)

- Presentación **interpreta estado recibido** y **emite intenciones**; nunca decide reglas de dominio.
- Cada escena es independiente: solo referencia sus hijos, dependencias inyectadas o señales que conecta R1.
- **Prohibido** `res://game/<otro_modulo>/` y rutas absolutas del SceneTree (`/root/...`) hacia otros módulos. `tools/validate_structure.py` lo verifica.
- Sin autoloads. Sin `GameManager`/`EventBus` genéricos.
- Cambiar una API pública exige issue + `docs/contracts/<modulo>.md` actualizado + aprobación de R1 y afectados.
- Un stub temporal dentro de `presentation/` es válido; el contrato final lo aprueban los dueños.
- Nombres de `.gd`, `.tscn`, `.tres` en minúscula y sin espacios (lo valida el script).
- No inventar valores de balance que el GCD deja abiertos (tasas, umbrales, controles del aserrado, modo de prompt). Exponerlos como parámetros y marcarlos **provisionales**.

## Qué construye R4 (referencia: GCD v1.1)

- **HUD** de cuatro barras siempre visible: Dopamina, Sueño, Estrés, Elucubración (con porcentaje). Estrés al 100 % tiñe la vista de rojo.
- **Celular** (menú dentro del mundo): Crews (mensajes/contratos/notificaciones), LinkedOut (perfil inútil, buzón siempre vacío), ScrollTok (distracción), Stopify (5 canciones).
- **Pantalla del computador**: app «Torre de control», avance, entrada de prompts, 4 niveles de herramienta (Optical Studio con Copassanger → OpenVibe → Vibex → Pointer con Clawd): cambia solo el entorno, no el contenido.
- **Menús**: título («Haz click para comenzar»), pausa, opciones mínimas.
- **Minijuego de aserrar** (pixel art, franja inferior, barra de avance, contador de maderas): su resultado se entrega por contrato a gameplay.
- Decisiones abiertas (no resolver solas): modo de prompt, controles/duración/empates/oponente del aserrado, remapeo de controles, licencia de música con IA.

## Godot 4.7.2 para quien nunca lo usó

- Todo es un **árbol de nodos**; una **escena** (`.tscn`) es un árbol guardado y reutilizable. Un script (`.gd`) se adjunta a un nodo.
- UI = nodos **`Control`** (Label, Button, ProgressBar, Panel, containers `VBoxContainer`/`HBoxContainer`/`MarginContainer`). Usar **containers y anclajes** en lugar de posiciones fijas.
- Un `CanvasLayer` dibuja la UI sobre el mundo 3D; el proyecto ya tiene `PresentationMount` (CanvasLayer) en `game/app/app_root.tscn`.
- **Theme** (`.tres`): estilos compartidos; se asigna al nodo raíz de cada escena de UI.
- **Señales**: el patrón «señales hacia arriba, llamadas hacia abajo». Una escena emite `signal intent_xxx(...)`; quien la compone (R1) la conecta. Los datos entran por métodos públicos (`set_bar(id, value)`).
- GDScript tipado: `var value: float`, `func set_bar(bar_id: StringName, value: float) -> void:`. Usar `@export` para parámetros editables y `class_name` solo cuando haga falta.
- **SubViewport**: renderiza una escena 2D a textura; sirve para pantallas diegéticas (monitor/celular dentro del mundo) y para el minijuego pixelado.
- Pixel art: `texture_filter = Nearest`, escala entera. Esto vive en la escena/imagen, no en `project.godot`.
- Archivos `.import` y `.uid` generados se **commitean**; `.godot/` no.

## Comandos útiles

```bash
# Validación estática del repositorio
python tools/validate_structure.py

# Importar el proyecto y detectar errores de editor
"$GODOT_PATH" --headless --path . --import

# Abrir una escena sola (sin la escena principal) y cerrar tras unos frames
"$GODOT_PATH" --headless --path . --quit-after 60 res://game/presentation/hud/hud_playground.tscn

# Abrir el editor
"$GODOT_PATH" --editor --path .
```

(Windows + Git Bash: `$GODOT_PATH` apunta a `Godot_v4.7.2-stable_win64_console.exe`; usar `python`, no `python3`.)

## Verificar interfaces sin poder verlas

Un agente no ve la interfaz renderizada. Antes de declarar que algo «se ve bien»:

- Cada feature tiene `tests/test_*.gd` (`extends SceneTree`) que prueba la API pública: valores, recortes, señales y estados visuales expuestos (por ejemplo `is_stress_tint_active()`). Se ejecuta con `"$GODOT_PATH" --headless --path . -s res://game/presentation/<feature>/tests/test_<x>.gd`.
- Si el agente puede leer imágenes, puede abrir la escena **con ventana** (sin `--headless`) desde un script temporal fuera del repo, esperar unos frames, guardar `root.get_texture().get_image().save_png(...)` y comparar la captura con los mockups del GCD.
- En la PR, escribir siempre el comando exacto para abrir la escena, describir lo que debería verse y dejar la captura del autor como **PENDIENTE** si nadie la tomó.

## Definition of Done para una tarjeta de R4

- [ ] Criterios de aceptación del issue cumplidos (marcados en el issue).
- [ ] Escena abre sola, sin errores ni advertencias nuevas en consola.
- [ ] `validate_structure.py` en verde; CI en verde.
- [ ] Sin referencias a otros módulos; intenciones por señal; datos por métodos/contrato.
- [ ] Parámetros provisionales marcados; licencias de recursos anotadas.
- [ ] PR a `dev` con plantilla completa, evidencia visual y revisión de otra persona.

## Cuándo detenerme y preguntar

- El cambio necesita tocar un archivo de otro dueño o un contrato público.
- El GCD deja la decisión abierta y no hay valor provisional claro.
- Un recurso (arte/audio/fuente) tiene licencia dudosa.
- Cualquier acción irreversible: borrar ramas remotas, reescribir historia, cerrar issues ajenos.

Comunicarse en español con el equipo salvo que el contexto pida inglés.
