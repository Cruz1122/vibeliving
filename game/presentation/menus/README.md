# Menús (R4-15, #19)

Pantalla de título, menú de pausa y opciones mínimas. **Solo emiten intenciones**: no cambian de escena, no pausan el árbol y no tocan el audio. Quien compone (R1, en `game/app/`) conecta las señales y decide qué hacer.

| Escena pública | Qué muestra |
|---|---|
| `title_menu.tscn` | Cuarto low-poly **en 3D y en movimiento** detrás de la interfaz (cámara que se mece y sigue un poco al ratón, lámpara que respira, monitor que cambia de color, ventanas de la ciudad que parpadean, polvo flotando). Encima, el logo «VibeLiving» **curvo, con relieve, ola por letra y un brillo que lo recorre**, las cuatro fichas flotando con un «pop» de entrada, el botón verde con pulso y destello, y el eslogan. Fuente Fredoka (OFL). |
| `pause_menu.tscn` | El juego de fondo se **desenfoca y tiñe de morado**, flotan partículas, el panel entra con un rebote y el título «Pausa» tiene el mismo estilo que el logo (relieve, contorno, ola, brillo). Botones «Reanudar», «Opciones» y «Salir» con reacción (crecen y destellan al pasar el ratón o con foco, se aplastan al pulsar). Incluye `options_menu.tscn`. `process_mode = ALWAYS`. |
| `options_menu.tscn` | Mismo tratamiento que la pausa (fondo desenfocado, entrada con rebote, título animado, botones con reacción). Volumen general, música y efectos (el porcentaje «salta» al moverlo) y el interruptor «Reducir movimiento». |
| `menus_playground.tscn` | Prueba aislada: título → juego simulado → Esc para pausar; muestra cada intención emitida. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/menus/menus_playground.tscn`

## API pública

### `title_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `start_requested()` | Botón, clic en cualquier parte, `ui_accept` o `ui_confirm`. Una sola vez por sesión del título (un doble clic no inicia dos veces). |
| Señal | `exit_transition_finished()` | Al terminar la transición de salida: el menú se acerca a la cámara y se desvanece. R1 puede ocultar o liberar el título. |
| Método | `reset_title()` | Vuelve a mostrar el título desde cero (por ejemplo tras «Salir» en la pausa). |
| Método / Export | `set_background_mode(mode)`, `background_mode` | `&"builtin_room"` (cuarto propio del menú, por defecto) o `&"live_game"` (sin fondo propio: se ve el juego ya cargado detrás). `# PROVISIONAL (R1/R3)` |
| Método | `set_reduce_motion(enabled: bool) -> void` | Apaga todo el movimiento del título: cámara 3D, polvo, ola y brillo del logo, fichas, pulso y destello del botón, intro y paralaje. |
| Export | `pulse_period`, `pulse_amount`, `button_shine_period`, `parallax_pixels`, `exit_duration`, `exit_zoom` | `# PROVISIONAL (R5: title animation)` |

### `pause_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `resume_requested()` | «Reanudar», `pause`, `ui_cancel` o `ui_back` (con las opciones cerradas). |
| Señal | `quit_requested()` | «Salir». R1 decide si vuelve al título. |
| Señal | `volume_change_requested(channel: StringName, value: float)` | Reenviada desde las opciones. |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Reenviada desde las opciones. |
| Método | `set_volume(channel, value)`, `set_reduce_motion(enabled)` | Muestran el estado sin emitir. `set_reduce_motion` además apaga las animaciones de la pausa y de las opciones. |
| Método | `show_main()`, `show_options()`, `is_options_open() -> bool` | Navegación interna. |

### `options_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `volume_change_requested(channel: StringName, value: float)` | Al mover un deslizador. `value` normalizado 0.0-1.0. |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Al pulsar «Reducir movimiento». |
| Señal | `back_requested()` | «Volver», `ui_cancel` o `ui_back`. |
| Método | `set_volume(channel: StringName, value: float) -> void` | Muestra el valor (recortado a 0-1) sin emitir. Canal desconocido o NaN: aviso y se ignora. |
| Método | `get_volume(channel) -> float`, `set_reduce_motion(enabled)`, `is_reduce_motion() -> bool` | Estado mostrado. |

Canales: `&"master"`, `&"music"`, `&"sfx"`. `# PROVISIONAL (R1/R5: buses de audio; el audio está bloqueado por #16 y #25)`. Volumen inicial `0.8`: `# PROVISIONAL (R5: volumen por defecto)`.

## «Reducir movimiento» sin acoplar módulos

Las opciones solo emiten `reduce_motion_change_requested(enabled)`. R1 lo conecta a cada escena con movimiento, por ejemplo:

```gdscript
# En game/app/ (R1), no en presentation:
pause_menu.reduce_motion_change_requested.connect(func(on: bool) -> void:
	var style := hud.style.duplicate()  # HudStyle (#10); no modificar el .tres compartido
	style.reduce_motion = on
	hud.style = style
	title_menu.set_reduce_motion(on))
```

El playground hace lo mismo con el título para demostrar el cableado. Ningún menú conoce al HUD.

## Cursor propio

`theme/cursor/game_cursor.gd`: flecha crema con contorno oscuro y flecha amarilla sobre lo clicable (`CURSOR_POINTING_HAND`; los botones del menú ya la usan). **R1** debe llamar `GameCursor.apply()` una vez al arrancar y `GameCursor.clear()` al salir (si no, Godot avisa de texturas sin liberar). El playground ya lo hace.

## Fondo: el juego ya cargado (pendiente de R1/R3)

La idea es que detrás del título se vea **el juego ya cargado**, en el lugar donde quedó el jugador (la oficina mejor o peor según su avance). Cuando eso exista, R1 monta el título encima del mundo y llama `set_background_mode(&"live_game")`: el título deja de dibujar su cuarto, aclara la viñeta y, al pulsar comenzar, el menú se acerca a la cámara, se desvanece y deja ver el juego, que ya está ahí. Elegir qué escena o estado del mundo se ve (apartamento, oficina, etc.) es de R1/R3, no del menú. Mientras tanto se usa el cuarto propio (`builtin_room`), que al salir también empuja la cámara hacia dentro y se desvanece.

## El cuarto 3D no es el mundo del juego

`scripts/title_room.gd` construye un cuarto propio del menú con primitivas de Godot (no usa `game/world/`, que es de R3). Si más adelante R1 quiere mostrar el apartamento real de R3 detrás del título, se puede cambiar por inyección desde `game/app/` sin tocar el resto del menú. Licencias en [`assets/LICENSES.md`](assets/LICENSES.md).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_menus.gd
```

## Fuera de alcance

- Remapeo de controles (decisión abierta del GCD).
- Aplicar el volumen a buses de audio y guardar las opciones (R1).
