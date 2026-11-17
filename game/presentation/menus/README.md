# Menús (R4-15, #19)

Pantalla de título, menú de pausa y opciones mínimas. **Solo emiten intenciones**: no cambian de escena, no pausan el árbol y no tocan el audio. Quien compone (R1, en `game/app/`) conecta las señales y decide qué hacer.

| Escena pública | Qué muestra |
|---|---|
| `title_menu.tscn` | Cuarto low-poly **en 3D y en movimiento** detrás de la interfaz (cámara que se mece y sigue un poco al ratón, lámpara que respira, monitor que cambia de color, ventanas de la ciudad que parpadean, polvo flotando). Encima, el logo «VibeLiving» **curvo, con relieve, ola por letra y un brillo que lo recorre**, las cuatro fichas flotando con un «pop» de entrada, el botón verde con pulso y destello, y el eslogan. Fuente Fredoka (OFL). |
| `pause_menu.tscn` | Pantalla atenuada con «Reanudar», «Opciones» y «Salir». Incluye `options_menu.tscn` dentro. `process_mode = ALWAYS`, para que funcione con el árbol pausado. |
| `options_menu.tscn` | Volumen general, música y efectos, y el interruptor de accesibilidad «Reducir movimiento». |
| `menus_playground.tscn` | Prueba aislada: título → juego simulado → Esc para pausar; muestra cada intención emitida. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/menus/menus_playground.tscn`

## API pública

### `title_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `start_requested()` | Botón, clic en cualquier parte, `ui_accept` o `ui_confirm`. |
| Método | `set_reduce_motion(enabled: bool) -> void` | Apaga todo el movimiento del título: cámara 3D, polvo, ola y brillo del logo, fichas, pulso y destello del botón, intro y paralaje. |
| Export | `pulse_period`, `pulse_amount`, `button_shine_period`, `parallax_pixels` | `# PROVISIONAL (R5: title animation)` |

### `pause_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `resume_requested()` | «Reanudar», `pause`, `ui_cancel` o `ui_back` (con las opciones cerradas). |
| Señal | `quit_requested()` | «Salir». R1 decide si vuelve al título. |
| Señal | `volume_change_requested(channel: StringName, value: float)` | Reenviada desde las opciones. |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Reenviada desde las opciones. |
| Método | `set_volume(channel, value)`, `set_reduce_motion(enabled)` | Muestran el estado sin emitir. |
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

## El cuarto 3D no es el mundo del juego

`scripts/title_room.gd` construye un cuarto propio del menú con primitivas de Godot (no usa `game/world/`, que es de R3). Si más adelante R1 quiere mostrar el apartamento real de R3 detrás del título, se puede cambiar por inyección desde `game/app/` sin tocar el resto del menú. Licencias en [`assets/LICENSES.md`](assets/LICENSES.md).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_menus.gd
```

## Fuera de alcance

- Remapeo de controles (decisión abierta del GCD).
- Aplicar el volumen a buses de audio y guardar las opciones (R1).
