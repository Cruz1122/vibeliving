# Licencias y procedencia de recursos — `game/world/`

Inventario de todas las carpetas de `game/world/` con archivos `.glb`, `.blend`, `.png`, `.ogg` o `.wav` (REL-007, AST-001, #175). `tools/validate_structure.py` falla si una carpeta con esos archivos no aparece aquí o en un `LICENSES.md` propio. Las carpetas `game/world/first_person/sounds/` tienen su propio [`LICENSES.md`](first_person/sounds/LICENSES.md).

## Cómo leer esta tabla

- **Autor del commit (Git)** es quien subió el archivo al repositorio. **No prueba la autoría** del modelo: solo dice quién lo commiteó.
- **Herramienta** es lo único que el propio archivo demuestra: el campo `asset.generator` de los `.glb`, o el formato `.blend`. Nada más se infiere.
- **Origen declarado**, **Generado con IA** y las **5 comprobaciones de AST-001** (consistencia, optimización, calidad/colisiones, topología y derechos de uso) las debe llenar quien creó el modelo (R3). Hasta entonces dicen `Sin declarar` o `Pendiente`.
- **Estado** `unverified`: la procedencia no se puede probar con el repositorio. Ninguna fila es `Aprobado`. Hasta que R3 declare el origen, el recurso queda **bloqueado para la build pública** (ver [`docs/qa/rights_and_licenses_registry.md`](../../docs/qa/rights_and_licenses_registry.md)).

Los `.png` de `mannequins/skinned/wardrobe/` son texturas que Godot extrae de las imágenes incrustadas en los `.glb` (`gltf/embedded_image_handling=1`); su procedencia es la de la prenda a la que pertenecen. Los `.glb` de `skinned/` los genera `mannequins/skin_wardrobe.py` (y `skin_mannequin.py`) a partir de los `.glb` de `source/`, que a su vez salen de los `.blend` de R3.

## Inventario por carpeta

| Carpeta | Archivos | Autor del commit (Git) | Fecha de alta | Herramienta (evidencia en el archivo) | Origen declarado | Generado con IA | AST-001 (5 comprobaciones) | Estado |
|---|---|---|---|---|---|---|---|---|
| `game/world/characters/accessories/glasses/` | 3 blend | juandiegoR63 (3) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/men/footwear/` | 1 blend | juandiegoR63 (1) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/men/pants/` | 7 blend | juandiegoR63 (7) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/men/tops/` | 7 blend | juandiegoR63 (7) | 2026-11-18 a 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/men/tuxedo/` | 3 blend | juandiegoR63 (3) | 2026-11-18 a 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/women/footwear/` | 1 blend | juandiegoR63 (1) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/women/pants/` | 7 blend | juandiegoR63 (7) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/women/skirts/` | 2 blend | juandiegoR63 (2) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/women/tops/` | 2 blend | juandiegoR63 (2) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/clothing_low_poly/women/tuxedo/` | 3 blend | juandiegoR63 (3) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/fitted_glasses/men/` | 3 blend | juandiegoR63 (3) | 2026-11-18 a 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/fitted_glasses/women/` | 3 blend | juandiegoR63 (3) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/hair/men/` | 5 blend | juandiegoR63 (5) | 2026-11-18 a 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/hair/women/` | 5 blend | juandiegoR63 (5) | 2026-11-18 a 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/skinned/` | 2 glb | Cruz1122 (2) | 2026-12-08 | 2 `.glb` con generador `vibeliving skin_mannequin.py` | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/skinned/wardrobe/` | 49 glb, 36 png | juandiegoR63 (54), Cruz1122 (31) | 2026-11-18 a 2026-12-08 | 49 `.glb` con generador `vibeliving skin_wardrobe.py`; `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/source/` | 2 glb | juandiegoR63 (2) | 2026-12-04 | 2 `.glb` con generador `Khronos glTF Blender I/O v5.3.43` | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/source/wardrobe/` | 52 glb, 36 png | juandiegoR63 (88) | 2026-11-18 a 2026-12-04 | 52 `.glb` con generador `Khronos glTF Blender I/O v5.3.43`; `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/characters/mannequins/uniforms/` | 4 png | juandiegoR63 (4) | 2026-12-08 | `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/environment/buildings/` | 6 blend | juandiegoR63 (6) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/environment/map/` | 1 blend | juandiegoR63 (1) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/environment/playtest_assets/` | 49 glb, 16 png | juandiegoR63 (46), Juan Guzmán (19) | 2026-12-02 a 2026-12-07 | 49 `.glb` con generador `Khronos glTF Blender I/O v5.3.43`; `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/first_person/models/` | 9 blend, 9 glb, 2 png | juandiegoR63 (20) | 2026-11-18 a 2026-12-03 | `.blend` (formato Blender); 9 `.glb` con generador `Khronos glTF Blender I/O v5.3.43`; `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/decor/lamps/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/decor/plants/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/decor/posters/` | 4 blend | juandiegoR63 (4) | 2026-11-18 a 2026-12-02 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/decor/posters/textures/` | 4 png | juandiegoR63 (4) | 2026-12-02 | `.png` sin metadatos de autoría | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/furniture/bathroom/` | 1 blend | juandiegoR63 (1) | 2026-12-01 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/furniture/bedroom/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/furniture/seating/` | 5 blend | juandiegoR63 (5) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/furniture/tables/` | 5 blend | juandiegoR63 (5) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/furnishings/stores/` | 6 blend | juandiegoR63 (6) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/food/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/technology/consoles/` | 2 blend, 1 glb | juandiegoR63 (3) | 2026-11-18 a 2026-12-04 | `.blend` (formato Blender); 1 `.glb` con generador `Khronos glTF Blender I/O v5.3.43` | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/technology/laptops/` | 4 blend | juandiegoR63 (4) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/technology/monitors/` | 2 blend | juandiegoR63 (2) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/technology/phones/` | 3 blend | juandiegoR63 (3) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |
| `game/world/products/vapes/` | 3 blend | juandiegoR63 (3) | 2026-11-18 | `.blend` (formato Blender) | Sin declarar | Sin declarar | Pendiente ×5 | `unverified` |

## Registro de modelos generados con IA (#175)

Ninguna fila de este archivo declara IA, y el repositorio no contiene evidencia de que algún modelo o textura de `game/world/` la haya usado ni de que no. Todo modelo o textura creado con IA debe agregarse aquí **antes** de integrarse, con las 5 comprobaciones de AST-001.

| Archivo o carpeta | Herramienta y versión | Plan y fecha de generación | Términos vigentes (URL) | Consistencia | Optimización | Calidad y colisiones | Topología | Derechos de uso | Revisó |
|---|---|---|---|---|---|---|---|---|---|
| _(ninguno declarado)_ | | | | | | | | | |
