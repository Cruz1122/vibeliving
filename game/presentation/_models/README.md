# Modelos sustitutos de R3 (solo playgrounds y demos)

Copias en `.glb` de los modelos de R3 (`@juanDiegoR63`), convertidas desde sus `.blend` para que las escenas animadas de R4 (secuencia final y sala de El Aserrador) se vean como el juego real. **No son la fuente**: la fuente son los `.blend` de `game/world/` (PR #103 y #234).

## Reglas

- Las vistas de `presentation/` **no cargan esta carpeta por su cuenta**. Reciben los modelos por inyección: un método público que acepta `PackedScene` por id de modelo y, si falta alguno, usa una figura de primitivas. Solo los playgrounds y las pruebas de R4 cargan desde aquí.
- En el juego, **R1 inyecta los modelos reales de R3** desde `game/world/` con el mismo método. El validador prohíbe que `presentation` cargue `res://game/world/`.
- Cuando R3 actualice un modelo, se vuelve a convertir con los scripts de `r4-kit` (Blender 5.3, por consola). No se edita a mano.

## Origen

| Carpeta | Origen | Notas |
|---|---|---|
| `environment/`, `furniture/`, `decor/`, `stores/`, `products/` | `.blend` de la carpeta `world` de R3 (la versión más nueva, la de la PR #234) | Exportados tal cual, sin cámaras ni luces |
| `furniture/single_bed.glb`, `decor/token_guard_poster.glb` | Copias de `game/world/environment/playtest_assets/` (la cama y el póster de la casa inicial), para el cuarto del final de la intro | En la casa se escalan a 1,09 m y 0,60 m de ancho; la intro hace lo mismo |
| `products/waste_station.glb` | `world/products/technology/consoles/waste_station.blend` (R3), con `export_prop.py` de `r4-kit/modelos` (Blender 5.3, 2/12) | Consola taco de carcasa blanca: 107 mallas, 5.624 triángulos. Escala real pero alta: 2,44 × 5,35 × 2,18, con el origen 0,6 por encima de la base. La pantalla de la WasteStation (#188) la ajusta a su soporte sola |

## Reparto de personajes

Las demos usan el reparto de MannequinCast en game/world/characters/mannequins/.

## Escala y origen (medidos en Godot)

- Personajes de 1,76 a 1,87 m, con los pies en y = 0, mirando a +Z.
- Muebles, edificios, teléfonos y vapers están a escala real.
- **Portátiles, monitores, `potato_chips` y `speedmin` están modelados a escala ×10**: usar `scale = 0.1`.
- **`pouf` está modelado a ×5** (2,3 m de ancho en el `.blend`): usar `scale = 0.2` (47 cm).
- `three_story_luxury_building`: 11 × 10 × 10,2 m, origen en el suelo. Pisos (parte de arriba de la losa): planta baja y = 0,12; segundo piso y = 3,50; tercero y = 6,58. Fachada con ventanas hacia +Z; escalera en x de -5,1 a -2,1.
- Pósteres: 0,6 × 0,9 m, origen en el borde inferior central, la cara impresa hacia +Z.
- Varios muebles tienen el origen en el centro de su caja, no en el suelo (`computer_desk`, `office_chair`, `oval_conference_table`, `coffee_table`, `display_table`, `cash_register`, `display_case`): súbelos la mitad de su alto.

Solo se convirtió lo que usan la secuencia final, la sala de El Aserrador y las ranuras del HUD. También `two_story_house` (la Startup del GDD, donde va la daily de El Aserrador): mide 8,25 × 5,9 × 7,8 m con el origen en el centro del piso, la fachada de vidrio hacia +Z, el hueco de la escalera a la izquierda (x < −0,8) y el entrepiso a 3 m. Quedan fuera el mapa, las demás casas, el baño, las camas, los sofás y los niveles altos de portátil, teléfono y vapeador. `saltman_vs_husk_poster` no se usa porque parodia a personas reales.

## Añadidos para la sala de El Aserrador (2/12, comentario de Diego: toda la escena con modelos de R3)

| Archivo | Origen (`world/` de R3) | Conversión | Peso |
|---|---|---|---|
| `decor/sawyers_poster.glb` | `furnishings/decor/posters/sawyers_poster.blend` | `export_prop.py` precedido de `shrink_images.py` (textura de 1024x1536 reducida a 320x480 PNG) | 344 KB + 340 KB de la textura extraída |
| `decor/robot_workflow_poster.glb` | `furnishings/decor/posters/robot_workflow_poster.blend` | igual | 250 KB + 247 KB |
| `decor/restart_engineer_poster.glb` | `furnishings/decor/posters/restart_engineer_poster.blend` | igual | 239 KB + 236 KB |
| `furniture/pouf.glb` | `furnishings/furniture/seating/pouf.blend` | `export_prop.py` (color horneado a 512x512) | 22 KB + 13 KB |
| `furniture/two_tier_tv_stand.glb` | `furnishings/furniture/tables/two_tier_tv_stand.blend` | `export_prop.py` | 16 KB |

`shrink_images.py` (script auxiliar, pendiente de añadir a `r4-kit/modelos/`) reduce cada imagen a 480 px por lado y la reempaqueta como PNG antes de exportar: `blender -b poster.blend --python shrink_images.py --python export_prop.py -- salida.glb 480`. Con JPEG, Godot 4.7 no cargó la textura embebida (el póster salía blanco).
