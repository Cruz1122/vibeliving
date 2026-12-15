# Cuestionario de procedencia de modelos y texturas (T-603)

Para R3 (modelos) y R5 (registro). Se genera a partir de [`game/world/LICENSES.md`](../../game/world/LICENSES.md) y [`game/presentation/_models/LICENSES.md`](../../game/presentation/_models/LICENSES.md): una fila por carpeta, 44 carpetas, 418 archivos `.glb`, `.blend` o `.png`. Todas están `unverified`.

## Qué falta y quién lo llena

1. **R3** marca cada casilla y escribe la respuesta en la fila de la carpeta, en su `LICENSES.md`:
   - **Origen**: modelado a mano en Blender, pack de terceros (nombre, URL, licencia) u otro.
   - **Autor**: persona que modeló o texturizó, no quien hizo el commit.
   - **IA**: si algún modelo o textura de la carpeta usó IA. Si sí, añadir una fila en el registro de IA (#175) de `game/world/LICENSES.md`.
   - **AST-001** (solo si hubo IA): consistencia, optimización, calidad y colisiones, topología, derechos de uso.
2. **R5** pasa la fila del registro a `Aprobado` o `Requiere reemplazo` ([`rights_and_licenses_registry.md`](rights_and_licenses_registry.md)) y marca la lista final.

El repositorio **no** prueba la autoría de ninguna carpeta: el autor del commit solo dice quién subió el archivo. Hasta que R3 responda, la carpeta sigue `unverified` y bloqueada para la build pública. Las cuatro texturas `poster_*_v3.png` de `furnishings/decor/posters/textures/` piden atención especial (registro, fila de mobiliario): confirmar que no reutilizan logos ni ilustraciones con derechos de autor.

## Diferencias entre el registro y el árbol (2026-12-14)

| Fila del registro | Antes | Ahora |
|---|---|---|
| Sección 3, introducción | «En `dev` no existen modelos `.blend`/`.glb`; PR `#103` abierta» | PR `#103` fusionada el 2026-12-03; modelos en el árbol e inventariados |
| Personajes, entorno, mobiliario, productos | «sin `game/world/LICENSES.md`» | inventariados en `game/world/LICENSES.md` como `unverified` |
| Logo (`A01` / `AST-003`) | «aún no existe archivo final» | `vibeliving_logo.png` existe y sale de `title_logo.gd`; sigue `Pendiente de verificación` |
| Jersey 10 y sprites de El Aserrador | «en rama, pendiente de merge» | ya están en el árbol |
| Código fuente | «no existe `LICENSE`» | `LICENSE` «All rights reserved» (T-604); faltan los nombres legales de los titulares |
| Audio, canciones de Stopify | sin cambio | sin cambio: las filas coinciden con `game/presentation/audio/assets/LICENSES.md` (música sintetizada por script propio) |

## Cuestionario por carpeta

| Carpeta | Archivos | Autor del commit | Origen | Autor | IA | Consistencia | Optimización | Calidad y colisiones | Topología | Derechos |
|---|---|---|---|---|---|---|---|---|---|---|
| `game/presentation/_models/decor/` | 7 glb, 3 png | Juan Guzmán | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/presentation/_models/environment/` | 4 glb | Juan Guzmán | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/presentation/_models/furniture/` | 7 glb, 1 png | Juan Guzmán | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/presentation/_models/products/` | 9 glb, 5 png | Juan Guzmán | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/presentation/_models/stores/` | 5 glb, 2 png | Juan Guzmán | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/accessories/glasses/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/men/footwear/` | 1 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/men/pants/` | 7 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/men/tops/` | 7 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/men/tuxedo/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/women/footwear/` | 1 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/women/pants/` | 7 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/women/skirts/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/women/tops/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/clothing_low_poly/women/tuxedo/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/fitted_glasses/men/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/fitted_glasses/women/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/hair/men/` | 5 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/hair/women/` | 5 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/skinned/` | 2 glb | Cruz1122 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/skinned/wardrobe/` | 49 glb, 36 png | Cruz1122, juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/source/` | 2 glb | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/source/wardrobe/` | 52 glb, 36 png | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/characters/mannequins/uniforms/` | 4 png | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/environment/buildings/` | 6 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/environment/map/` | 1 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/environment/playtest_assets/` | 49 glb, 16 png | Juan Guzmán, juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/first_person/models/` | 9 blend, 9 glb, 2 png | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/decor/lamps/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/decor/plants/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/decor/posters/` | 4 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/decor/posters/textures/` | 4 png | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/furniture/bathroom/` | 1 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/furniture/bedroom/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/furniture/seating/` | 5 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/furniture/tables/` | 5 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/furnishings/stores/` | 6 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/food/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/technology/consoles/` | 2 blend, 1 glb | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/technology/laptops/` | 4 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/technology/monitors/` | 2 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/technology/phones/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| `game/world/products/vapes/` | 3 blend | juandiegoR63 | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
