# Material de lanzamiento (#190)

Portada y material de promoción de VibeLiving. Regla del GDD 1.1.0: toda imagen
publicada es **captura real del motor** o va rotulada como **arte conceptual**, y
nada muestra el final.

**Eslogan:** «Estudiaste cinco años para terminar escribiendo prompts»

## Página de itch.io

El borrador de la descripción, el texto promocional y la advertencia de contenido está en
[`itch_page.md`](itch_page.md). Reglas (#202): no revela el final (no menciona Admiria,
los 14 días ni D2) y `tools/validate_structure.py` lo verifica.

## Imágenes

| Archivo | Qué es |
|---|---|
| `cover_1920x1080.png` | Portada 1920x1080: logo, eslogan y la sala de juntas. |
| `cover_1280x720.png` | La misma portada reducida a 1280x720. |

Las dos son **captura real del motor** (Godot 4.7.2, renderer Compatibility), no arte
conceptual:

- **Escena:** la sala de juntas de El Aserrador (reunión `project_meeting`, último
  piso del edificio de oficinas de R3), tal como se ve sentado en primera persona.
  Es la escena de *playground* `sawing_meeting_backdrop.tscn` con los **modelos
  sustitutos de R3** (las copias de `game/presentation/_models`) inyectados como lo
  hace `sawing_playground.gd` (`load_stand_in_models()`). Cámara quieta
  (`reduce_motion`), sin interfaz del minijuego.
- **Logo:** el nodo real del título de los menús (`title_logo.gd`, el mismo de la
  pantalla de título), al 60 % y sin animación. No está redibujado.
- **Eslogan:** `Label` con la fuente de los menús (Fredoka Bold, `fredoka_bold.tres`).
- Dos franjas oscuras (arriba y abajo) para que logo y eslogan se lean sobre la sala.

Se eligió la sala de juntas y no la *daily* (`daily`) porque deja la pared libre
sobre las cabezas para el logo; en la *daily* el logo tapa los carteles.

## Cómo regenerarlas

Hace falta un proyecto con **todas las ramas de R4 integradas** (menús, tema y
El Aserrador); se generaron desde la demo integrada (`dev` + ramas R4, commit
`79b854d`). Sin `--headless`, porque el renderer dummy no dibuja:

```sh
timeout 180 "$GODOT_PATH" --path <proyecto> --windowed --resolution 960x540 \
    -s <ruta absoluta>/docs/release/tools/compose_cover.gd -- <carpeta_salida> project_meeting
python docs/release/tools/optimize_png.py <carpeta_salida>/cover_*.png
```

- `tools/compose_cover.gd`: script de `SceneTree` que monta todo en un `SubViewport`
  de 1920x1080, espera a que la sala se asiente y guarda los dos PNG. El segundo
  argumento puede ser `daily` para la otra sala.
- `tools/optimize_png.py`: recomprime sin pérdida (Pillow). Con `--colors 256` las
  deja en ~130 KB con paleta, si hiciera falta.

## Pendiente: los cinco clips

No están todavía: se graban **del build exportado de #114**, que aún no existe.
No sirven grabaciones del editor ni de *playgrounds*. Los cinco clips prioritarios:

1. El empleado sobresaltado.
2. Los cuatro dashboards.
3. El Aserrador.
4. LinkedOut vacío.
5. El paso de un cuarto a una oficina.

Reglas para cuando se graben:

- **Ningún clip puede mostrar el final** (ni la secuencia final ni sus pantallas).
- Todos salen de un build real; se guardan en esta carpeta.
- Cualquier imagen que no sea captura (montajes, bocetos, renders hechos a mano)
  se rotula **«Arte conceptual»** en la propia imagen y en esta tabla.
- Publicar en redes queda fuera: lo aprueban los dos PO.
