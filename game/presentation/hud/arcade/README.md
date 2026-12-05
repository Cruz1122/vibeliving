# Cabinas arcade de WasteStation (#188, R4)

Cada cartucho tiene su propia identidad. El catálogo, el menú y el HUD de juego no son la misma plantilla con colores cambiados: cambian layout, tipografía, geometría de botones, marcos y decoración dibujada por código.

| Cartucho | Identidad | Tipografía | Menú | HUD |
|---|---|---|---|---|
| Taco Runner | Taquería de carretera cálida | Fredoka pesada, marquesina festoneada | Columna izquierda con póster y mural del taco | Ticket de racha arriba a la derecha y franja inferior |
| Pulso Verde | Terminal de laboratorio neón | Jersey 10, mayúsculas de marcador | Tarjeta central con esquinas y rejilla | Barra de comando superior y brackets |
| Órbita Neón | Flyer synthwave | Fredoka ligera con tracking amplio | Columna derecha, portal y planeta | Esquinas mínimas, título centrado y puntitos |
| Paso de Niebla | Página de fábula con farol | Fredoka pesada y apretada | Fila inferior, columna de texto y niebla | Barra de niebla, árboles y farol |

## Flujo

`catálogo -> menú -> créditos -> menú -> catálogo`, y desde el menú `Jugar -> sesión -> menú de la misma cabina`.

- Elegir una tarjeta **no** inicia la partida: abre el menú de esa cabina.
- `Jugar` emite `session_start_requested` y espera `set_session_active(true)` como antes. Mientras espera, Play, Créditos y Volver quedan deshabilitados: la petición ya se emitió y solo la respuesta del dominio la resuelve (`true` inicia, `false` devuelve el menú usable).
- `Créditos` muestra tres líneas satíricas cortas; `Volver al menú` regresa.
- `Volver` en el menú regresa al catálogo. En el catálogo, `Esc` o `Salir` cierran la actividad.
- Terminar una sesión (`set_session_active(false)`) vuelve al menú de la misma cabina para repetir o leer créditos.
- Sin `enable_tv_catalog()` (playgrounds o montajes antiguos) el menú de la primera cabina es la pantalla inicial; `Jugar` sigue a un clic.

## API

Se conservan `set_model_library`, `set_session_active`, `is_session_active`, `is_start_pending`, `step`, `jump`, `get_score`, `get_bumps`, `get_runner_height`, `enable_tv_catalog` y las señales `session_start_requested`, `session_end_requested`, `close_requested`.

Para inspección y pruebas se añaden:

| Método | Devuelve |
|---|---|
| `get_screen_state()` / `get_view()` | `&"catalog"`, `&"menu"`, `&"credits"` o `&"playing"` |
| `get_menu_cartridge()` | índice de la cabina abierta, o `-1` en el catálogo |
| `open_menu(index)` | abre el menú de una cabina |
| `open_credits()` | abre los créditos de la cabina abierta |
| `back()` | créditos → menú; menú → catálogo; catálogo → cierra |

Las etiquetas del HUD conservan sus nombres `Title`, `Status`, `Score`, `Hint` y `Exit`; el menú expone `Play`, `Credits`, `Back` y `CreditsBack` con textos en español (`Jugar`, `Créditos`, `Volver`, `Volver al menú`).

## Datos y dibujo

- `arcade_cabinet.gd`: paletas, recetas tipográficas, ids de marco/layout, créditos, taglines e iconos.
- `arcade_art.gd`: pintor común de las primitivas de los iconos.
- `arcade_menu.gd`: menú y créditos por cabina.
- `arcade_hud.gd`: HUD en partida por cabina.
- `tv_catalog.gd`: catálogo con los cuatro iconos ilustrados.

Los iconos son recetas de 20+ primitivas (polígonos convexos, líneas, círculos, arcos y rectángulos), no círculos de color. Las pruebas las inspeccionan sin píxeles.

## Pruebas

```bash
godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_menus.gd
godot --headless --path . -s res://game/presentation/hud/tests/test_waste_station.gd
godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_levels.gd
```

`test_arcade_menus.gd` recorre las cuatro cabinas: catálogo → menú → Jugar → sesión → menú → Créditos → Volver → catálogo, además de ratón, teclado, paletas, tipografías, marcos, layouts, iconos y compatibilidad sin catálogo.
