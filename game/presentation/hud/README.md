# HUD: barras, hora, saldo y acceso rápido (R4-06, R4-28)

- **Escena pública:** `res://game/presentation/hud/hud.tscn`, que R1 monta en `PresentationMount` (#78).
- **Contrato:** [`docs/contracts/presentation_hud.md`](../../../docs/contracts/presentation_hud.md) (#9, en estado *proposed*).
- **API:** `set_bar_value(bar_id: StringName, value: float)` y `get_bar_value(bar_id)`. Hora, saldo y acceso rápido (#136): `set_balance`, `set_day`, `set_time`, `set_day_locked`, `set_quick_slot_count`, `set_selected_quick_slot`, `set_quick_access_visible`, `set_quick_access_input_enabled`. Desde el 1/12: `set_ui_scale(ui_scale)` / `get_ui_scale()` y `set_slot_preview(slot_id, model)` / `has_slot_preview(slot_id)`. Desde el 12/12: `set_bar_debuff(bar_id, active, strength = 1.0)` / `is_bar_debuffed(bar_id)` y `set_quick_slot_color(slot_id, color)` / `get_quick_slot_color(slot_id)`. Única señal: `quick_slot_select_requested(slot_id)`. Para tests: `is_stress_tint_active()`, `get_stress_edge_strength()`, `get_sleep_effect_strength()` y, desde #179, `get_sleep_extreme_strength()`, `is_stress_zone_marked()`, `get_dopamine_full_flash()` y `get_dopamine_full_count()`.
- **IDs:** `dopamine`, `sleep`, `stress`, `rumination`.
- **Playground:** `hud_playground.tscn` (con un fondo de bloques de colores que hace de «mundo» para que se noten los efectos de pantalla). Cuatro deslizadores mueven el stub `_stubs/bar_state_stub.tscn`, que alimenta el HUD igual que lo hará `AppRoot`. El panel de arriba a la derecha mueve saldo, hora y unidades, y trae la **escala de la interfaz** y el interruptor de **modelos 3D** (mallas primitivas de marcador).
- **Tests:** `"$GODOT_PATH" --headless --path . -s res://game/presentation/hud/tests/test_hud.gd`, y lo mismo con `test_hud_status.gd`, `test_hud_scale.gd`, `test_hud_quick_preview.gd`, `test_hud_quick_shapes.gd`, `test_hud_events.gd`, `test_hud_effects.gd` (#179) y `test_waste_station.gd`.

## Decisiones del equipo del 1/12 (R5 debe registrarlas)

Cambian lo que piden el GCD y el GDD 1.1.0 y mandan donde chocan:

1. **Efectos de las barras.** La dopamina crece con el valor desde valores bajos. La elucubración solo tiene efecto (movimiento, brillo y brillitos) **al 100 %**. Sueño y estrés recuperan sus efectos de antes del 1/12, que crecen con el valor (decisión del usuario del 2/12, que reemplaza el «sin efecto» del 1/12), y conservan sus primeros colores (sueño azul, estrés naranja) y sus íconos originales, sin insignias.
2. **Solo la hora.** El reloj ya no muestra el día (la figura 12 del GDD pone «Día 04 · 13:20»). El día sigue en el celular. `set_day` lo guarda sin mostrarlo, para que R1 no cambie el cableado.
3. **Saldo aparte.** El saldo deja de ir junto al reloj: va en su propia píldora arriba a la derecha, con un ícono de **billete** dibujado en código. El negativo sigue con signo menos y «lucas».
4. **Escala.** El HUD era muy invasivo: `set_ui_scale` lo escala de 0,6 a 1,25 (rango PROVISIONAL en `HudStyle`). La opción del menú la hace `menus/`.
5. **Modelos 3D en el acceso rápido.** Cada ranura puede mostrar un modelo girando despacio en vez del ícono 2D. R3 aporta los modelos.

**Pendiente para R2 y R5:** que la elucubración no pueda estar llena con estrés o sueño altos es una regla del dominio (R2). La vista no la impone: pinta lo que recibe, también las cuatro barras al 100 %.

## Hora, saldo y acceso rápido (#136)

- **Sin reloj (equipo, 6/12):** la hora se ve en el celular. `set_time` la sigue guardando (la usa el aviso de las 04:00), pero la fila del reloj está oculta.
- Arriba a la derecha, el saldo en lucas con punto de miles y el billete. El negativo lleva signo menos (−80); el color solo lo refuerza. Hasta recibir datos muestra `-- lucas`.
- Aviso del límite de las 04:00 arriba al centro, solo mientras R1 lo indique con `set_day_locked`. Si una escala grande lo hace tocar las barras o el saldo, baja por debajo de ellas.
- Cinco ranuras abajo: celular, vaper, papas, Speedmin y Human. Cada una es una **figura de vidrio** dibujada en código (rediseño del equipo, 12/12; `scripts/hud_quick_shape.gd`). La figura depende de la **distancia a la ranura elegida**: elegida = círculo («esfera»), ±1 = heptágono, ±2 = hexágono, ±3 = pentágono, ±4 = rombo; sin selección, todas hexágono neutro. Al cambiar la selección las figuras se **transforman** (0,32 s). El vidrio es translúcido y toma el **color del objeto** (`scripts/hud_item_tint.gd`: `set_quick_slot_color`, si no el material principal del modelo, si no el color del ícono). Las figuras **giran muy despacio** (una vuelta cada 75 s, vecinas en sentidos opuestos; quietas con `reduce_motion`); el contenido no gira. El ícono o el modelo 3D va **dentro** de la figura, el nombre **debajo**, la tecla es una **tecla dibujada** (`theme/scripts/key_cap.gd`) y las unidades (`x3`) una insignia, sobre el borde. La elegida crece al **120 %** desde su centro (tween de 0,16 s; al instante con `reduce_motion`) y su borde se vuelve opaco con un halo; cada celda reserva el espacio del crecimiento, así que las demás no se mueven ni se tapan. El HUD **pide** la ranura y R1 la confirma. Test: `tests/test_hud_quick_shapes.gd`.
- **El Aserrador** ocupa el 26,7 % inferior de la pantalla, la misma zona que las ranuras: en reuniones se llama a `set_quick_access_visible(false)`. Con el celular u otra pantalla abierta, `set_quick_access_input_enabled(false)` le cede la rueda.
- `scripts/hud_quick_input.gd` lee la rueda y las teclas 1-4. Es **PROVISIONAL (R1)** hasta que existan acciones en `project.godot`.
- `scripts/hud_state_stub.gd` es el stub del playground (saldo, reloj, unidades); se borra cuando lleguen #109 y #115.

## Eventos inesperados y panel de empleado (#189)

- **Eventos** (CON-026, OQ-13): `show_event_started(id, detalle)` muestra un aviso arriba al centro (título, una línea y el detalle del dominio) durante `event_notice_seconds` y deja un chip «<título> · en curso» bajo la hora hasta `show_event_ended(id)`, que avisa «Se acabó: …». Ids propuestos, pendientes de R2 (#164): `ai_outage`, `employee_absence`, `requirements_change`, `connectivity`; uno desconocido avisa y se muestra como «Suceso inesperado». El HUD no decide efectos.
- **Panel de empleado** (EMP-007): E sobre un empleado → `show_employee_panel(id, estado)` abre arriba a la derecha, bajo el saldo, con tres pestañas: Estado (las cuatro barras con los colores e íconos del HUD, experiencia, estación, proyecto, salario en lucas/día y el último efecto en la calidad), Asignar tarea y Despedir (pide confirmación). Solo emite intenciones (`employee_assign_requested`, `employee_fire_requested`, `employee_panel_closed`) y espera «Enviando…» hasta la respuesta. Esc o «Cerrar» lo cierran. Abierto es el único control del HUD que toma el ratón.
- **Playground:** `hud_events_playground.tscn`, con el stub `scripts/hud_events_stub.gd` (dos empleados, dos proyectos, los cuatro eventos, que terminan solos).

## WasteStation (#188)

- `waste_station_screen.tscn`: la actividad de ocio de la consola colocada, a pantalla completa y en 3D low poly. Primero la consola en su soporte (modelo de R3 inyectado con `set_model_library`, o una consola de primitivas), luego cinco cartuchos: **Taco Express** (runner 3D de 3 carriles), **Pulso Verde** (arena isométrica 3D), **Órbita Neón** (plataformas 3D con evolución de orbe a hada, doble salto, dash y muros con hueco), **Paso de Niebla** (aventura con sombras) e **Infernal Resources** (FPS Doom-like). Esc o Salir vuelven al menú de la cabina.
- «Jugar» emite `session_start_requested` y espera `set_session_active(true)`; «Salir» o Esc emiten `session_end_requested` (si hay sesión) y `close_requested`, y R1 devuelve el control. Las reglas de dopamina y tiempo son de R2 (#160).
- **Playground:** `waste_station_playground.tscn`, con el stub `scripts/waste_station_stub.gd` y el modelo de `_models/products/waste_station.glb`.
- La tarjeta pide la carpeta `game/presentation/wastestation/`; está en `hud/` porque este encargo solo podía tocar `phone/` y `hud/`. R1 puede moverla sin cambiar la API.

## Resplandor solar

- `sun_glare.tscn` es una capa de pantalla aditiva (`layer = -1`) que no recibe ratón. La sesión la monta en `PresentationMount` y solo la muestra en `View.WORLD`.
- `update_from_profile(camera, profile, indoors, delta)` lee `sun_direction`, `sun_color` y `sun_energy` del shader del cielo (los mismos valores que dibujan el disco solar); si faltan, cae al nodo `Sun` del perfil. `update_sun(...)` acepta los valores directos para tests. `get_strength()`, `is_occluded()` e `is_indoor()` son la superficie de prueba.
- La intensidad cae con el ángulo (de 3° a 42°), se apaga con `sun_energy` bajo y con el interior (`rooms` de las oficinas). Un `intersect_ray` contra la capa 1 cada 0,12 s detecta paredes, techos y props; el rayo excluye el cuerpo del jugador.
- Se mezcla con una exponencial (10/s), así que encender, apagar u ocultarse tras una pared no salta. Shader `assets/shaders/sun_glare.gdshader`.
- Tests: `test_sun_glare.gd` (ángulo, pared, interior, energía) y `tests/integration/test_sun_glare_profile.gd` (sol real a las 08:00 y medianoche).

## Modelos 3D en las ranuras

- `set_slot_preview(&"papas", modelo)` acepta un `Mesh` o un `PackedScene` cuya raíz sea `Node3D`; `null` devuelve el ícono. El modelo se centra y se encuadra solo con cualquier escala u origen (su caja se centra y se escala a la ranura con margen). Empieza con su cara +Z hacia la cámara; si está acostado (bolsa de papas), se pone de pie con su cara de arriba hacia la cámara. La luz deja el color del modelo tal cual (tonemap lineal, cara frontal a ~1x, brillos suaves y un contraluz para los modelos oscuros).
- El playground inyecta los sustitutos de R3 de `game/presentation/_models/products/` (`phone_tier1`, `vape_tier1`, `potato_chips`, `speedmin`).
- Solo las ranuras con modelo crean un `SubViewport` pequeño (`quick_preview_resolution`, 96 px) con mundo 3D propio (`own_world_3d`), cámara ortográfica y luz propias. Se actualiza solo mientras la ranura está visible, así que ocultar el acceso rápido en reuniones también lo detiene.
- El modelo gira despacio (`quick_preview_spin_speed`, 0,6 rad/s) y se queda quieto con `reduce_motion`.
- Se conservan el número, las unidades, el nombre, la selección (crecimiento y borde claro) y el atenuado de un consumible en `x0`.
- En el playground los modelos son mallas primitivas (caja, cilindro) de marcador hasta que R3 entregue los reales.

## Aspecto y efectos

- Filas compactas (12/12): **sin nombre ni porcentaje**, la barra pegada a la izquierda y el **ícono** (`scripts/hud_bar_icon.gd`) sobre su extremo izquierdo, con el color aprobado de cada estadística. Desde el rediseño de íconos el ícono va dentro de una **figura de vidrio del acceso rápido** (`hud_quick_shape.gd`, nunca un círculo): Dopamina = heptágono con un trofeo (degradado iridiscente de la barra), Elucubración = hexágono con una cabeza de perfil y una espiral, Sueño = rombo con una luna creciente, Estrés = pentágono con un manómetro cuya esfera se llena y cuya aguja gira con el nivel. El glifo **reacciona al nivel**: se llena desde abajo al ritmo de la barra, se apaga cuando está bajo, brilla cerca del 100 % y late, se agranda y enrojece con su barra; la cabeza suelta chispas con el brillo de la elucubración al 100 %. Las insignias de debuff (flecha) y de capacidad (candado) van en un rombo pequeño. El panel de empleado conserva nombre y porcentaje (`show_labels`) y los mismos glifos sin figura.
- **Debuff** (`set_bar_debuff`): franjas oscuras y chevrones claros que corren **hacia atrás** sobre el relleno, pulso rojo-violeta en el borde y una insignia con flecha hacia abajo en el ícono. Se prueba en `hud_playground.tscn` (casillas «Debuff»). Test: `tests/test_hud_bars.gd`.
- **Dopamina:** iridiscencia fría (violeta, azul, cian, aguamarina, lavanda) que se mueve y brilla más cuanto más alta. El efecto de pantalla («lucidez mística») **crece con el valor** desde valores bajos: aurora iridiscente alrededor del borde, ondas de luz difuminadas que recorren el borde (más rápidas cuanta más dopamina) y una respiración lenta. El brillo es aditivo y no lee la pantalla; la saturación y el contraste los da el grade del perfil visual del mundo. Shader `assets/shaders/dopamine_aura.gdshader`.
- **Elucubración:** por debajo del 100 % es un relleno liso y quieto. **Al 100 %** la barra brilla (luz interior, burbujitas y un brillo lento) **durante un rato** (`rumination_full_seconds`, 5 s, PROVISIONAL) y se apaga aunque siga llena; a la vez aparecen **una sola vez** brillitos etéreos por la pantalla. Los dos vuelven solo si baja y vuelve a llegar al 100 % (decisión del usuario del 2/12).
- **Sueño y estrés** (decisión del usuario del 2/12: vuelven los efectos de antes del 1/12, que crecen con el valor; los íconos y colores de las barras no cambian):
  - **Sueño:** desde el 60 % (`sleep_effect_start`) la pantalla se oscurece en azul y los párpados caen despacio, cada vez más hasta el 100 %. Shader `assets/shaders/sleep_tint.gdshader`.
  - **Estrés:** desde el 40 % (`stress_edge_start`) entra un brillo rojo por los bordes de la pantalla que late; desde el 50 % (`stress_pulse_start`) la barra late, más fuerte y más rápido cuanto más alto; al 100 % toda la vista toma un tinte rojo y la barra se pone roja (regla del GCD). Shader `assets/shaders/stress_tint.gdshader`.
  - `danger_alert_start` (75 %) se conserva para R2/R5, pero no cambia nada en pantalla.
- **Efectos por bienestar y barras llenas (#179, 2/12):**
  - **Sueño extremo** («psicosis ficticia», desde el 90 %, `sleep_extreme_start`, PROVISIONAL R5/R2): encima del efecto de sueño, los párpados caen más lento y quedan más bajos, y la viñeta azul oscura se oscurece (`sleep_extreme_edge_boost`, `sleep_extreme_slowdown`).
  - **Dopamina llena:** cada vez que llega al 100 % la aurora y sus ondas brillan un momento (`dopamine_full_flash_seconds`, 1,2 s; `dopamine_full_flash_boost`). Vuelve solo si baja del 100 % y llega otra vez, como los brillitos de la elucubración. Sin partículas.
  - **Estrés que achica la zona de vibecoding:** una marca fina en la pista de la barra de estrés, en el 70 % (`stress_zone_penalty_start`, PROVISIONAL: la regla es de R2, #122). Está tenue por debajo y se enciende cuando la barra llega a ella. La barra no cambia de color ni de ícono.
  - **Barra de timing siempre legible:** se supone que la pantalla del computador (#134, monitor de 1600x1000 centrado, con la barra en el dock de abajo) deja la barra de timing entre el 77 % y el 90 % del alto. En la franja `timing_band_top`-`timing_band_bottom` (72 %-94 %, PROVISIONAL R4/R1) los tintes de sueño, estrés y dopamina no pasan de `timing_band_max_alpha` (0,45), el brillo de dopamina se limita y el párpado de abajo nunca entra (solo cae el de arriba). Si cambia el diseño de la pantalla del computador, se mueve la franja.
  - **Elucubración activa** y **estrés alto** ya tenían su efecto (brillo al 100 % y brillo rojo de bordes).
- Los íconos (cerebro, Zz, rayo, nube, reloj, billete y los de las ranuras) se dibujan por código y son provisionales hasta que exista el arte final.
- **Sin depender del color (UIX-010, revisado en #178 con capturas en escala de grises):** cada barra se reconoce por su ícono (forma) y su orden (desde el 12/12 ya no hay nombre ni porcentaje en el HUD; el ícono muestra el nivel con su relleno). El peligro se ve sin color: sueño alto oscurece la pantalla y baja los párpados; estrés alto enciende la marca del 70 %, hace latir la barra y los bordes, y al 100 % la barra queda llena con «100%». La polaridad (dopamina y elucubración premian al llenarse; sueño y estrés avisan peligro arriba) se lee por esos efectos: brillo, aurora y brillitos en las buenas; párpados, latido y marca en las de peligro. No se cambió nada del HUD.

## Configurar sin tocar código

Todos los parámetros viven en el recurso **`hud_style_default.tres`** (script `scripts/hud_style.gd`, tipo `HudStyle`). Ábrelo en el editor y cambia los valores en el Inspector, agrupados en *Bars*, *Scale*, *Status and notice*, *Quick access models*, *Dopamine iridescence*, *Dopamine screen effect*, *Stress*, *Sleep* y *Rumination at 100 %*. También se puede crear otro `.tres` (por ejemplo un preset de «movimiento reducido») y asignarlo a la propiedad `style` del nodo `Hud`.

- `reduce_motion`: apaga todo el movimiento (iridiscencia, ondas, aurora, latido del estrés, párpados, destello de la dopamina llena, brillo de la elucubración, brillitos y giro de los modelos) pero deja los tintes, la viñeta del sueño extremo, la marca del estrés y los brillos quietos. Se lee en cada cuadro, así que el menú de opciones puede cambiarlo en caliente.
- Todos los valores son **PROVISIONALES (R5)**, salvo el umbral del 100 % de la elucubración, que fija la decisión del 1/12.
