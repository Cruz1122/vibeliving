# Menús (R4-15, #19; guardado en el título, #208; opciones y aviso al salir, #177)

Pantalla de título, menú de pausa y opciones mínimas. **Solo emiten intenciones**: no cambian de escena, no pausan el árbol y no tocan el audio. Quien compone (R1, en `game/app/`) conecta las señales y decide qué hacer.

| Escena pública | Qué muestra |
|---|---|
| `title_menu.tscn` | Cuarto low-poly **en 3D y en movimiento** detrás de la interfaz (cámara que se mece y sigue un poco al ratón, lámpara que respira, monitor que cambia de color, ventanas de la ciudad que parpadean, polvo flotando). Encima, el logo «VibeLiving» **curvo, con relieve, ola por letra y un brillo que lo recorre**, las cuatro fichas flotando con un «pop» de entrada, el botón verde con pulso y destello, y el eslogan. Fuente Fredoka (OFL). |
| `pause_menu.tscn` | El juego de fondo se **desenfoca y tiñe de morado** (sin partículas: solo la pantalla de inicio las tiene), el panel entra con un rebote y el título «Pausa» (palabra entera, en el color del texto) ondea como el logo, con contorno fino y sin brillo. «Cargar partida» aparece solo si hay un guardado cargable. Bajo «Salir» está siempre el aviso (texto atenuado) de que el juego guarda al dormir y se pierde el día actual; al seleccionar «Título», «Salir» o «Cargar partida», se aclara. Esas tres acciones abren `confirm_panel.tscn` y enfocan «Cancelar». Botones «Reanudar», «Opciones» y «Salir» con reacción: el seleccionado (ratón o teclado) se aclara y lleva un borde fino claro, sin crecer; al pulsar se aplasta y lo cruza un destello. Al volver de un submenú el botón queda seleccionado **sin** destello. Paleta corta y bordes de 2 px (`scripts/menu_style.gd`). Incluye `options_menu.tscn`. `process_mode = ALWAYS`. |
| `options_menu.tscn` | Mismo tratamiento que la pausa (fondo desenfocado, entrada con rebote, título animado, botones con reacción) y un **hub con cuatro submenús**: **Sonido** (volumen general, música, efectos y avisos de Crews), **Controles** (sensibilidad del ratón, «Invertir eje Y» y la tabla de remapeo), **Gráficos** (presets Bajo/Medio/Alto/Épico, límite de FPS, escala de render, MSAA, sombras, distancia de sombras, tamaño de ventana, campo de visión, escala de la interfaz, pantalla completa y V-Sync) y **Accesibilidad** (subtítulos y «Reducir efectos visuales»). «Volver» ocupa la misma posición en todas las páginas. El botón y `ui_cancel` regresan primero a las categorías y luego cierran Opciones. El valor de cada deslizador «salta» al moverlo. Sin modos de dificultad (GDD 1.1.0, p. 37). **Plain revision (8/12):** los ajustes van sin contenedor propio (ni hojas, ni raíl, ni resaltado de fila al enfocar) y comparten una rejilla de contenido (títulos, pistas y columna de valor alineados); el título animado grande dice la sección abierta («Sonido», «Controles», «Gráficos», «Accesibilidad») y vuelve a «Opciones» en el hub, así que las páginas no llevan título ni insignia propios. Cada fila (deslizador u on/off) es la misma celda de vidrio tranquila con 18 px de relleno lateral y solo su título, sin línea de descripción. El panel es el mismo rectángulo redondeado en el título y dentro de la pausa. Los deslizadores son una pista fina con puntos de referencia, relleno verde sobrio y un mando con figura de la barra inferior: rombo en reposo que se vuelve círculo al pasar el ratón, enfocar o arrastrar (S2). El interruptor de cada fila on/off lleva el mismo lenguaje: rombo gris apagado que se desliza con un pequeño rebote y se vuelve círculo blanco encendido (W2); los selectores de Gráficos son celdas de vidrio con una sola celda verde elegida. Gráficos se reparte en dos columnas («Calidad» y «Ajustes»); Controles deja «Restablecer controles» fijo bajo la tabla mientras esta se desplaza. |
| `loading_screen.tscn` | Pantalla de carga al salir del título: fondo morado, logo, estado de la fase y barra de progreso. Tapa la construcción síncrona del mundo para que no se vea un cuadro negro. `CanvasLayer` en la capa 50. |
| `menus_playground.tscn` | Prueba aislada: título → juego simulado → Esc para pausar; muestra las intenciones de opciones anteriores. Las de gráficos las conecta `session_flow.gd` directamente al `OptionsMenu` incluido. El selector «Guardado» cambia el estado que recibe el título. La tabla de remapeo la alimenta `scripts/input_bindings_stub.gd` (stub **provisional** que lee el `InputMap`); en el juego real la llena R1 desde `session_flow.gd`. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/menus/menus_playground.tscn`

## API pública

### `title_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `start_requested()` | **Solo mientras R1 no haya pasado un estado de guardado.** Botón, clic en cualquier parte, `ui_accept` o `ui_confirm`. Una sola vez por sesión del título (un doble clic no inicia dos veces). |
| Señal | `new_game_requested()` | «Nueva partida», ya confirmada si reemplaza un guardado. Una sola vez por sesión del título. |
| Señal | `continue_requested()` | «Cargar partida». Una sola vez por sesión del título (doble clic y Enter repetido incluidos). |
| Señal | `exit_transition_finished()` | Al terminar la transición de salida: el menú se acerca a la cámara y se desvanece. R1 puede ocultar o liberar el título. |
| Señal | `quit_requested()` | «Salir» del título: R1 cierra el juego. |
| Señal | `credits_requested()` | «Créditos» (AST-033, solo con un estado de guardado, junto a «Opciones» y «Salir»). El título abre solo el panel `credits_panel.tscn` (equipo y atribuciones de terceros, con «Volver» y `ui_cancel`; `ui_up`/`ui_down` y `ui_page_up`/`ui_page_down` desplazan la lista) y no inicia, carga ni termina nada; R1 puede escucharla para refrescar los datos o reproducir un sonido. |
| Método | `set_credits(entries: Array) -> void`, `is_credits_open() -> bool` | `entries` son diccionarios `{role, handle, area}`, como `credits_entries` del guion del final (`ending_admiria_d2`); R1 los pasa al crear el título. No emite. |
| Señal | `volume_change_requested(channel, value)`, `mouse_sensitivity_change_requested(value)`, `fov_change_requested(degrees)`, `ui_scale_change_requested(scale)`, `subtitles_change_requested(enabled)`, `reduce_motion_change_requested(enabled)`, `invert_y_change_requested(enabled)`, `fullscreen_change_requested(enabled)`, `vsync_change_requested(enabled)` | Reenviadas desde las opciones incluidas. Las señales de gráficos se conectan directamente al nodo `OptionsMenu` incluido. |
| Método | `set_volume(channel, value)`, `set_mouse_sensitivity(value)`, `set_fov(degrees)`, `set_ui_scale(factor)`, `set_subtitles(enabled)`, `set_invert_y(enabled)`, `set_fullscreen(enabled)`, `set_vsync(enabled)`, `is_options_open() -> bool` | Pasan el valor a las opciones incluidas sin emitir. Los setters de gráficos viven en el `OptionsMenu` incluido. |
| Método | `set_save_status(status: StringName) -> void` | Pinta las entradas según el guardado (tabla de abajo). No emite. Estado desconocido: aviso y se ignora. Se puede llamar antes de entrar al árbol. |
| Método | `get_save_status() -> StringName`, `is_confirm_open() -> bool` | Estado mostrado (`&""` si R1 no ha pasado ninguno) y si la pregunta de confirmación está abierta. |
| Método | `reset_title()` | Vuelve a mostrar el título desde cero (por ejemplo tras «Salir» en la pausa). |
| Método / Export | `set_background_mode(mode)`, `background_mode` | `&"builtin_room"` (cuarto propio del menú, por defecto) o `&"live_game"` (sin fondo propio: se ve el juego ya cargado detrás). `# PROVISIONAL (R1/R3)` |
| Método | `set_render_quality(msaa, render_scale)` | Antialiasing y escala 3D del cuarto. R1 pasa las opciones gráficas del jugador; la resolución sigue a la ventana (`theme/scripts/native_stage.gd`). |
| Método | `set_reduce_motion(enabled: bool) -> void` | Apaga todo el movimiento del título: cámara 3D, polvo, ola y brillo del logo, fichas, pulso y destello del botón, intro y paralaje. |
| Export | `pulse_period`, `pulse_amount`, `button_shine_period`, `parallax_pixels`, `exit_duration`, `exit_zoom` | `# PROVISIONAL (R5: title animation)` |

#### Estados del guardado

El menú **no lee archivos**: solo pinta el estado que recibe. Los nombres son los de `SaveService.Status` en `docs/contracts/core_save.md`. `# PROVISIONAL (R1: ese contrato aún está en la PR #206 de #111)`

| Estado | Cargar partida | Aviso | «Nueva partida» |
|---|---|---|---|
| (ninguno recibido) | No | No | No hay entradas: se ve «Haz clic para comenzar» y se emite `start_requested()`, como antes de #208 |
| `&"NO_SAVE"` | No | No | Emite de inmediato |
| `&"READY"` | **Sí** | No | Pide confirmación (reemplaza la partida guardada) |
| `&"FINISHED"` | No | No | Pide confirmación (reemplaza la partida terminada, OQ-35) |
| `&"CORRUPT"` | No | Archivo dañado | Emite de inmediato: no hay nada que cargar y el aviso ya dice que lo reemplaza |
| `&"INCOMPATIBLE"` | No | Otra versión | Pide confirmación: el archivo está intacto |

Con cualquier estado recibido también se ven «Opciones» (abre `options_menu.tscn` encima) y «Salir» (GDD 1.1.0, p. 35, UIX-002).

En cada salida hacia el juego se emite **una** sola de `start_requested`, `new_game_requested` y `continue_requested`, así que no hay doble arranque. Textos del aviso y de la pregunta: `# PROVISIONAL (R5: copy)`.

```gdscript
# En game/app/ (R1, #209), no en presentation:
title_menu.set_save_status(SaveService.Status.find_key(save_service.get_status()))
title_menu.new_game_requested.connect(_start_new_game)
title_menu.continue_requested.connect(func() -> void:
	if save_service.load_game() != OK:  # puede fallar aunque el estado fuera READY
		title_menu.set_save_status(&"CORRUPT")
		title_menu.reset_title())  # dentro de la señal cancela la transición de salida
```

Tras los créditos: volver a llamar `set_save_status(...)` (será `FINISHED`) y `reset_title()`.

### `content_warning.tscn`

Aviso de contenido de la primera partida (REL-006): una tarjeta a pantalla completa sobre el título, con el texto de la ficción (vapeo ficticio y referencias satíricas) y un botón «Entendido». `# PROVISIONAL (R5: copy)`.

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `acknowledged()` | El jugador la salta (botón, `ui_accept`, `ui_cancel` o `ui_back`). Una sola vez. |
| Método | `set_acknowledged(done: bool) -> void` | R1 dice si ya se vio: `true` oculta la tarjeta y no emite. Por defecto la tarjeta está visible. |
| Método | `is_pending() -> bool` | La tarjeta está en pantalla esperando al jugador. |

R1 (`session_flow.gd`) guarda la marca `content_warning_acknowledged` en `user://settings.cfg` (ausente en las preferencias de la v1.0: se muestra una vez) y mantiene oculto el título mientras la tarjeta espera. La tarjeta no se muestra con el servidor de pantalla `headless`, en ejecuciones con script (`-s`: pruebas, benchmarks, capturas) ni con `--skip-content-warning`, y se oculta al salir de la vista del título para no consumir Esc ni Enter en otras vistas.

### `loading_screen.tscn`

R1 decide cuándo empieza, en qué fase va y cuándo termina. El progreso son fases de arranque, no bytes leídos.

| Tipo | Firma | Cuándo |
|---|---|---|
| Método | `start_loading(status: String, fade_seconds := -1.0)` | Muestra la pantalla en 0 % y la funde sobre `fade_seconds` (negativo: `fade_in_seconds`). R1 le pasa `exit_duration` del título para fundirla con su salida. |
| Método | `set_progress(progress: float, status := "")` | Anota la fase (0-100, sin retroceder) y el texto. La barra que se ve sube sola; no salta a la fase. Solo mientras carga. |
| Método | `set_stage(index: int, count: int, status: String)` | Empieza la etapa real `index` de `count`: muestra «Etapa i de n» y el texto, y la barra puede subir hasta la parte ya hecha. |
| Método | `set_style(style: StringName)`, `get_style()`, `get_site()` | Fuerza un aspecto (`&"spark"` o `&"fill"`; `&""` vuelve al azar) y devuelve el que se ve. Para pruebas y capturas. |
| Método | `finish_loading(status := "Listo")` | Permite que la barra llegue a 100 en un máximo de 0,25 s. El texto final, la pausa (`hold_seconds`) y el fundido empiezan cuando el valor mostrado llega de verdad a 100. Sin efecto si no está cargando. |
| Método | `set_reduce_motion(enabled: bool)` | La barra salta al valor (como máximo 99 hasta `finish_loading`) y los fundidos duran como mucho 0,25 s. |
| Método | `is_loading()`, `get_progress()`, `get_shown_progress()`, `get_status_text()` | Estado para pruebas. `get_progress` es la fase; `get_shown_progress` es la barra. |
| Export | `fade_in_seconds`, `fade_out_seconds`, `hold_seconds`, `climb_seconds` | `# PROVISIONAL (R5: menu animation)`. `climb_seconds` controla el recorrido visible de 0 a 99 antes de `finish_loading`. |

Sobre la barra se ve el logo de VibeLiving con uno de dos aspectos, elegido al azar en cada carga sin repetir el anterior:

- «La chispa salta» (`loading_spark_site.gd` y `loading_spark_logo.gd`, low poly 3D, reutiliza el logo de `boot_intro.gd`). La ficha de la chispa salta de letra en letra y enciende cada una; si la carga va por delante, cubre hasta tres letras por salto.
- «El logo se llena» (`loading_fill_site.gd`, 2D con las piezas del título: `title_icon.gd` y `title_logo.gd`). La palabra se llena de color como un líquido (`logo_fill.gdshader`) y las fichas saltan una a una.

Los dos encienden 10 letras según el progreso real (`get_built_blocks()`), nunca por delante de él. Al terminar encienden las que falten y dan un salto final; la pantalla espera a ese salto antes de irse. Con movimiento reducido las letras se encienden de golpe y no hay saltos.

La barra recorre de 0 a 99 aunque las fases lleguen antes. Se queda en 99 hasta `finish_loading`, que la lleva a 100 en un máximo de 0,25 s. Al marcar 100 suelta el ratón, muestra el estado final y se va.

El paso de animación se limita a 1/30 s: el fotograma largo de la construcción del mundo no consume el fundido de salida de golpe.

### `pause_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `resume_requested()` | «Reanudar», `pause`, `ui_cancel` o `ui_back` (con las opciones cerradas). |
| Señal | `title_requested()` | «Título», después de confirmar que se descarta el progreso del día actual. |
| Señal | `load_game_requested()` | «Cargar partida», solo cuando R1 indica que existe una partida cargable y después de confirmar que se descarta el progreso del día actual. R1 recarga la escena y continúa desde el guardado por la misma ruta que «Continuar» del título, que reconstruye muebles, estaciones y jugador. |
| Señal | `quit_requested()` | «Salir», después de confirmar que se descarta el progreso del día actual. R1 decide si vuelve al título. El aviso (`QUIT_WARNING`, `# PROVISIONAL (R5: copy)`) está en pantalla desde que se abre la pausa y se resalta al seleccionar cualquiera de las tres acciones destructivas. |
| Señal | `volume_change_requested(channel, value)`, `mouse_sensitivity_change_requested(value)`, `fov_change_requested(degrees)`, `subtitles_change_requested(enabled)`, `reduce_motion_change_requested(enabled)`, `invert_y_change_requested(enabled)`, `fullscreen_change_requested(enabled)`, `vsync_change_requested(enabled)` | Reenviadas desde las opciones incluidas. Las señales de gráficos se conectan directamente al nodo `OptionsMenu` incluido. |
| Método | `set_volume(channel, value)`, `set_mouse_sensitivity(value)`, `set_fov(degrees)`, `set_ui_scale(factor)`, `set_subtitles(enabled)`, `set_invert_y(enabled)`, `set_fullscreen(enabled)`, `set_vsync(enabled)`, `set_reduce_motion(enabled)` | Muestran el estado sin emitir. `set_reduce_motion` además apaga las animaciones de la pausa, las opciones y la confirmación. Los setters de gráficos viven en el `OptionsMenu` incluido. |
| Método | `show_main()`, `show_options()`, `is_options_open() -> bool`, `set_can_load_game(enabled: bool)` | Navegación interna. R1 muestra «Cargar partida» solo si el guardado está listo para cargarse. |

### `options_menu.tscn`

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `volume_change_requested(channel: StringName, value: float)` | Al mover un deslizador. `value` normalizado 0.0-1.0. |
| Señal | `mouse_sensitivity_change_requested(value: float)` | Al mover la sensibilidad. Multiplicador: `1.0` es la del controlador (#44); R1 hace `DEFAULT_MOUSE_SENSITIVITY * value`. |
| Señal | `fov_change_requested(degrees: float)` | Al mover el campo de visión, en grados. |
| Señal | `ui_scale_change_requested(scale: float)` | Al mover «Escala del HUD» (solo escala el HUD, el rastreador de misiones y los subtítulos). Factor: `1.0` = 100 %. R1 lo pasa al HUD con `hud.set_ui_scale(scale)`. |
| Señal | `subtitles_change_requested(enabled: bool)` | Al pulsar «Subtítulos». |
| Señal | `reduce_motion_change_requested(enabled: bool)` | Al encender (true) o apagar (false) «Reducir efectos visuales». El nombre se conserva por compatibilidad: `true` = efectos de cámara y animaciones reducidos. |
| Señal | `invert_y_change_requested(enabled: bool)` | Al pulsar «Invertir eje Y». R1 lo pasa al `FpsController` con `set_invert_look_y(enabled)`. |
| Señal | `fullscreen_change_requested(enabled: bool)` | Al pulsar «Pantalla completa». R1 llama a `DisplayServer.window_set_mode(...)`. |
| Señal | `vsync_change_requested(enabled: bool)` | Al pulsar «V-Sync». R1 llama a `DisplayServer.window_set_vsync_mode(...)`. |
| Señal | `quality_preset_change_requested(preset: StringName)` | Al pulsar Bajo, Medio, Alto o Épico. El preset mueve MSAA, distancia y calidad de sombras, habilitación de sombras y escala de render; R1 guarda el preset con `PlayerPreferences.write_preset`. |
| Señal | `msaa_change_requested(level: int)` | Al elegir MSAA (`0` Desactivado, `1` 2×, `2` 4×, `3` 8×). Marca el preset como `&"custom"`. |
| Señal | `shadow_distance_change_requested(meters: float)` | Al mover «Distancia de sombras» (20-120 m). |
| Señal | `shadow_quality_change_requested(level: int)` | Al elegir la calidad de sombras (`0` Baja, `1` Media, `2` Alta). Cambia los splits y el desenfoque de la sombra direccional. |
| Señal | `render_scale_change_requested(scale: float)` | Al mover «Escala de render» entre 0.5 y 1.0. |
| Señal | `shadows_enabled_change_requested(enabled: bool)` | Al activar o desactivar las sombras globales. Esta opción también cambia el preset a `&"custom"`. |
| Señal | `fps_cap_change_requested(fps_cap: int)` | Al elegir 30, 60, 120 o 0 FPS. El valor 0 quita el límite. |
| Señal | `window_size_change_requested(size: Vector2i)` | Al elegir una resolución de ventana compatible. Se limita al área utilizable y se centra en modo ventana. En pantalla completa o maximizada aparece un aviso. |
| Señal | `preferences_commit_requested()` | Al terminar o abandonar un deslizador y al cerrar Opciones. R1 guarda los valores pendientes una vez. |
| Señal | `back_requested()` | «Volver» del hub, `ui_cancel` o `ui_back`. En un submenú, `ui_cancel` vuelve al hub primero. |
| Método | `open_page(page: StringName)`, `current_page() -> StringName`, `is_page_visible(page) -> bool` | Navegación del hub. Páginas: `&"hub"`, `&"sound"`, `&"controls"`, `&"graphics"`, `&"accessibility"`. |
| Método | `set_volume(channel: StringName, value: float) -> void` | Muestra el valor (recortado a 0-1) sin emitir. Canal desconocido o NaN: aviso y se ignora. |
| Método | `set_mouse_sensitivity(value)`, `set_fov(degrees)`, `set_ui_scale(factor)`, `set_subtitles(enabled)`, `set_invert_y(enabled)`, `set_fullscreen(enabled)`, `set_vsync(enabled)`, `set_shadow_distance(meters)`, `set_msaa(level)`, `set_shadow_quality(level)`, `set_render_scale(scale)`, `set_shadows_enabled(enabled)`, `set_fps_cap(fps_cap)`, `set_window_size(size)`, `set_window_size_hint_visible(visible)`, `set_quality_preset(preset)` | Muestran el valor sin emitir. El setter del aviso explica por qué no se aplicó el tamaño en el modo de pantalla actual. Los setters numéricos recortan sus valores al rango permitido. `set_quality_preset` mueve los controles de ese preset; uno desconocido avisa y se ignora. |
| Método | `get_mouse_sensitivity() -> float`, `get_fov() -> float`, `get_ui_scale() -> float`, `get_shadow_distance() -> float`, `get_msaa() -> int`, `get_shadow_quality() -> int`, `get_render_scale() -> float`, `get_fps_cap() -> int`, `get_window_size() -> Vector2i`, `get_quality_preset() -> StringName`, `are_shadows_enabled() -> bool`, `is_subtitles() -> bool`, `is_invert_y() -> bool`, `is_fullscreen() -> bool`, `is_vsync() -> bool` | Estado mostrado. |
| Export | `mouse_sensitivity_min/max` (0.25-2.0), `default_mouse_sensitivity` (1.0), `fov_min/max` (60-100), `default_fov` (75), `ui_scale_min/max` (0.8-1.25), `default_ui_scale` (1.0), `shadow_distance_min/max` (20-120), `default_shadow_distance` (60), `default_quality_preset` (Medio), `default_msaa` (2×), `default_shadow_quality` (Media), `default_render_scale` (0.92), `default_fps_cap` (sin límite), `default_window_size` (1920×1080), `default_shadows_enabled` (sí), `default_subtitles` (sí), `default_invert_y` (no), `default_fullscreen` (no), `default_vsync` (sí) | `# PROVISIONAL (R5: el GDD no fija rangos ni valores iniciales)` |
| Método | `get_volume(channel) -> float`, `set_reduce_motion(enabled)`, `is_reduce_motion() -> bool`, `set_animations(enabled)`, `is_animations() -> bool` | Estado mostrado. `set_animations`/`is_animations` son alias legados (true = efectos visibles); el interruptor se lee «Reducir efectos visuales» y maneja el mismo estado `reduce_motion`. |

Canales: `&"master"`, `&"music"`, `&"ambience"` («Ambiente»), `&"sfx"`, `&"crews"`. `# PROVISIONAL (R1: buses de audio de #153)`. Bajar `crews` a 0 silencia sus avisos y no toca los demás canales (UIX-015). Volumen inicial `0.8`: `# PROVISIONAL (R5: volumen por defecto)`.

## Presets de calidad y arranque

La tabla vive en `game/core/settings/player_preferences.gd` (`QUALITY_PRESETS`). En la primera ejecución, el juego elige Bajo para una GPU integrada, Alto para una GPU discreta y Medio cuando no reconoce el adaptador. Guarda el preset y el nombre del adaptador. Conserva un preset guardado por el jugador o por una versión anterior.

| Preset | MSAA | Distancia de sombras | Calidad de sombras | Sombras | Escala de render |
|---|---|---|---|---|---|
| Bajo | Desactivado | 40 m | Baja (1 split, sin desenfoque) | No | 0.67 |
| Medio (predeterminado) | 2× | 60 m | Media (2 splits, 0.8) | Sí | 0.92 |
| Alto | 4× | 80 m | Media (2 splits, 0.8) | Sí | 1.0 |
| Épico | 8× | 100 m | Alta (4 splits, 1.5) | Sí | 1.0 |

Elegir un preset guarda todos sus valores en una escritura. Cambiar un control gráfico por separado marca el preset como `&"custom"`. R1 aplica solo el ajuste movido durante el cambio. Al soltar o abandonar un deslizador, Opciones emite `preferences_commit_requested()` y R1 guarda los cambios pendientes. Cerrar Opciones también guarda los cambios pendientes.

`session_flow.gd` aplica el perfil al iniciar y al montar el mundo, porque el perfil 3D se crea después de las opciones. La escala de render usa `Viewport.scaling_3d_scale`; las sombras afectan las luces direccionales y la linterna solo recibe sombras con calidad alta. El límite de FPS usa `Engine.max_fps`. El tamaño de ventana se aplica solo si el jugador eligió uno. Se limita al área utilizable de la pantalla y se centra. En pantalla completa o maximizada, Opciones muestra un aviso. Las señales de gráficos se conectan directamente al nodo `OptionsMenu` incluido en el título y en la pausa. Esas dos pantallas no amplían su API para reenviar esas señales.

**Estilo (rail revision):** los deslizadores conservan la medida de 300×36 y el relleno verde de marca; los textos usan 22 px (título) y 24 px (valor) con columnas fijas; las filas on/off son una celda de vidrio tranquila siempre visible (el área de clic se ve en reposo) con un interruptor verde y una explicación de 16 px; los selectores son celdas redondeadas de 42 px con una sola celda verde sobria elegida y sin crecimiento al enfocar. «Volver» es vidrio morado sobrio con la misma silueta redondeada que los demás botones. **Botones (C1, 8/12):** todos comparten un rectángulo redondeado en reposo y se redondean hasta una cápsula mientras están seleccionados; con «Reducir efectos visuales: Sí» se quedan en rectángulo.

## «Escala del HUD» sin acoplar módulos

El deslizador va de 60 % a 125 % en pasos de 5 % (100 % por defecto, `# PROVISIONAL (R5: el GDD no fija rango)`) y muestra el valor en texto («80%»). Se mueve con ratón, con las flechas del teclado y con la cruceta del mando; se llega a él con Tab o con arriba/abajo (flechas o cruceta). Las opciones solo emiten `ui_scale_change_requested(scale)`; el menú no escala nada por sí mismo:

```gdscript
# En game/app/ (R1), no en presentation:
pause_menu.ui_scale_change_requested.connect(func(scale: float) -> void:
	hud.set_ui_scale(scale)          # método del HUD (otro agente)
	title_menu.set_ui_scale(scale))  # mantener las dos pantallas de opciones iguales
```

## «Reducir efectos visuales» sin acoplar módulos

Las opciones solo emiten `reduce_motion_change_requested(enabled)` (el nombre se conserva; `true` = efectos reducidos). R1 lo conecta a cada escena con movimiento, por ejemplo:

```gdscript
# En game/app/ (R1), no en presentation:
pause_menu.reduce_motion_change_requested.connect(func(on: bool) -> void:
	var style := hud.style.duplicate()  # HudStyle (#10); no modificar el .tres compartido
	style.reduce_motion = on
	hud.style = style
	title_menu.set_reduce_motion(on))
```

El playground hace lo mismo con el título para demostrar el cableado. Ningún menú conoce al HUD.

## Logo en archivo (#178, AST-003)

`assets/vibeliving_logo.png` es el logo del menú (las cuatro fichas y «VibeLiving») en PNG de 1600 px de ancho con fondo transparente, para documentos, portada y lanzamiento. **El menú no lo usa:** la pantalla de título sigue dibujando el logo por código (`title_icon.gd` y `title_logo.gd`, con ola, brillo y chispas), así que lo que se ve no cambia. Si el logo del menú cambia, regenerar el PNG (sin `--headless`, porque el renderer dummy no dibuja):

```bash
timeout 180 "$GODOT_PATH" --path . --resolution 1920x1080 -s res://game/presentation/menus/tools/render_logo_png.gd -- game/presentation/menus/assets/vibeliving_logo.png 1600
```

## Tipografía y foco

Toda la interfaz usa Fredoka desde el tema compartido (`theme/vibeliving_theme.tres`, #178): los menús ya no ponen su propia fuente (`fredoka_bold.tres` queda solo para `docs/release/tools/compose_cover.gd`). El eslogan del título conserva su variación inclinada de Fredoka. El foco es el anillo fino del tema (`scripts/menu_style.gd`).

## Cursor propio

`theme/cursor/game_cursor.gd`: flecha crema con contorno oscuro y flecha amarilla sobre lo clicable (`CURSOR_POINTING_HAND`; los botones del menú ya la usan). **R1** debe llamar `GameCursor.apply()` una vez al arrancar y `GameCursor.clear()` al salir (si no, Godot avisa de texturas sin liberar). El playground ya lo hace.

## Fondo: el juego ya cargado (pendiente de R1/R3)

La idea es que detrás del título se vea **el juego ya cargado**, en el lugar donde quedó el jugador (la oficina mejor o peor según su avance). Cuando eso exista, R1 monta el título encima del mundo y llama `set_background_mode(&"live_game")`: el título deja de dibujar su cuarto, aclara la viñeta y, al pulsar comenzar, el menú se acerca a la cámara, se desvanece y deja ver el juego, que ya está ahí. Elegir qué escena o estado del mundo se ve (apartamento, oficina, etc.) es de R1/R3, no del menú. Mientras tanto se usa el cuarto propio (`builtin_room`), que al salir también empuja la cámara hacia dentro y se desvanece.

## El cuarto 3D no es el mundo del juego

`scripts/title_room.gd` construye un cuarto propio del menú con primitivas de Godot (no usa `game/world/`, que es de R3). Si más adelante R1 quiere mostrar el apartamento real de R3 detrás del título, se puede cambiar por inyección desde `game/app/` sin tocar el resto del menú. Licencias en [`assets/LICENSES.md`](assets/LICENSES.md).

## Pruebas

```bash
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_loading_screen.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_menus.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_title_save.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_options_pause.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_options_persistence.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_menu_feedback.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_classic_menu_ui.gd
"$GODOT_PATH" --headless --path . -s res://game/presentation/menus/tests/test_graphics_quality.gd
"$GODOT_PATH" --headless --path . -s res://game/app/session/tests/test_display_and_look.gd
```

`test_classic_menu_ui.gd` cubre la disposición clásica, el foco con flechas, el ajuste en las resoluciones lógicas del juego y la API de señales. La captura aplica el escalado del juego a 1280×720 y 1920×1080 y necesita una ventana (sin `--headless`):

```bash
"$GODOT_PATH" --path . -s res://game/presentation/menus/tests/capture_menu_ui.gd \
  -- --out-dir=/tmp/vibeliving-menu-ui
```

Escribe `01-start-1080.png`, `02-entries-1080.png`, `03-options-entry-1080.png`, `04-options-screen-1080.png`, `options-sound-1080.png`, `options-controls-1080.png`, `options-graphics-1080.png`, `options-accessibility-1080.png`, `05-pause-1080.png`, `06-pause-options-1080.png`, `07-entries-720.png`, `08-pause-720.png` y `09-start-720.png`. Las páginas se capturan cuando la cascada de fichas ya terminó.

## Fuera de alcance

- Aplicar y guardar los ajustes: buses de audio, sensibilidad, campo de visión, subtítulos (R1, #153).
- Pantalla de créditos (#139). Debe usar `assets/styles/menu_panel.tres`, `title_logo.gd`, `juicy_button.gd` y el theme compartido, como los demás menús.
