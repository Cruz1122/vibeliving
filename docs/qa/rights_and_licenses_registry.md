# Registro de derechos y licencias — VibeLiving

- **Responsable:** R5 (`@altamayo02`)
- **Issue:** `#150` (`[R5-19] Registro de derechos: música, fuentes, modelos y arte`)
- **Requisitos cubiertos:** `REL-007`, `TEC-007`, `AST-001`, `AST-002`, `ART-004`, `AUD-001`–`AUD-004`, `APP-010`, `NAR-007`, `NAR-024`, `OQ-49`
- **Desbloquea:** `#25`, `#184`, `#185`, `#186`, `#187`
- **Última auditoría sobre `dev`:** commit `5381eb0` (incluye revisión de ramas activas `origin/feat/3dmodels` [PR `#103`] y `origin/feat/24-sawing-visual`)
- **Refresco para 1.1 (T-603, 2026-12-14):** filas de modelos 3D, logo y fuentes puestas al día con el árbol de `release/1.1-hardening`. La PR `#103` ya está fusionada. Ningún estado cambió a `Aprobado`: el repositorio no prueba la autoría de los modelos. Cuestionario para R3: [`asset_provenance_questionnaire.md`](asset_provenance_questionnaire.md).
- **Inventario para la venta (2026-12-16):** [`third_party_inventory.md`](third_party_inventory.md) lista lo que distribuye la build, los créditos obligatorios (ya en la pantalla de créditos), los pendientes bloqueantes y el plan de reemplazo propuesto. Filas de SFX y ambientes de §4.3 puestas al día con la revisión de sonidos del 2026-12-08.

> **Alcance:** Este registro documenta el origen, la licencia y el estado de verificación de los recursos del proyecto para mantener una distribución gratuita limpia y auditable (entrega académica y publicación en itch.io, `REL-001`). **No constituye asesoría legal.**

---

## Política general y estados del registro

Cada recurso del inventario tiene un único estado verificable:

| Estado | Significado | ¿Puede enviarse en build pública? |
|---|---|---|
| `Aprobado` | Origen y licencia verificados (propio del equipo o licencia abierta compatible sin restricciones de redistribución gratuita). | **Sí** |
| `Pendiente de verificación` | Recurso planificado o en rama abierta cuyo origen, archivo final o términos de licencia aún no han sido confirmados por R5. | **No** (requiere verificación previa) |
| `Requiere reemplazo` | Recurso sin licencia clara, con licencia incompatible (p. ej. EULA de Unity Asset Store, `CC-BY-NC`, IA en plan restringido) o de pago. | **No** (debe reemplazarse antes de integrar o publicar) |

### Reglas obligatorias para todo el equipo

1. **Presupuesto cero (`TEC-007`):** No se permite ningún recurso, fuente, modelo, pista de audio, plugin ni suscripción de pago (0 COP).
2. **Solo contenido local (`AST-002`):** Todo recurso audiovisual se empaqueta localmente dentro del repositorio; el juego debe funcionar por completo sin conexión a internet.
3. **Ningún recurso sin licencia verificada sale en build pública (`REL-007`):** Todo archivo externo o generado con IA debe tener origen, URL/herramienta y licencia documentados en el `LICENSES.md` de su módulo y en este registro **antes** de integrarse a `dev`.
4. **Control de binarios grandes (`ADR-0004`):** Los archivos `< 10 MiB` permanecen en Git normal; todo binario `>= 10 MiB` (`10,485,760` bytes) debe registrarse con `git lfs track "<ruta-exacta>"` antes de `git add`.
5. **Parodia y copias (`REL-007`, `ART-004`, `NAR-024`):** La parodia no otorga autorización comercial por sí sola. Está prohibido copiar marcas reales o recursos de títulos de referencia (incluido *Schedule I*).

---

## 1. Fuentes tipográficas

| Recurso / Ruta | Origen / Autor | Licencia | Notas y términos | Estado |
|---|---|---|---|---|
| `game/presentation/menus/assets/fonts/fredoka_variable.ttf` (Fredoka variable `wght` 300–700, `wdth` 75–125) | [google/fonts — `ofl/fredoka`](https://github.com/google/fonts/tree/main/ofl/fredoka) · The Fredoka Project Authors | SIL Open Font License 1.1 (`game/presentation/menus/assets/fonts/OFL.txt`) | Permite empaquetar y redistribuir con software conservando `OFL.txt` y sin vender la fuente por sí sola. Registrada en `game/presentation/menus/assets/LICENSES.md`. | `Aprobado` |
| `game/presentation/menus/assets/fonts/fredoka_bold.tres` | Variación local (`FontVariation`, `wght = 700`) de `fredoka_variable.ttf` | SIL Open Font License 1.1 (heredada de la fuente base) | Referencia a `fredoka_variable.ttf`. | `Aprobado` |
| Fuente por defecto del motor en `game/presentation/theme/vibeliving_theme.tres` (y `FontVariation` `embolden = 0.7`) | Integrada en Godot Engine (sin archivo `.ttf`/`.otf` externo en `game/presentation/theme/`) | Licencias de terceros del motor ([Godot `COPYRIGHT.txt`](https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt)) | Registrada en `game/presentation/theme/assets/LICENSES.md`. | `Aprobado` |
| `game/presentation/sawing/assets/fonts/jersey10_regular.ttf` (Jersey 10) — *ya en el árbol (rama de #24 fusionada)* | [google/fonts — `ofl/jersey10`](https://github.com/google/fonts/tree/main/ofl/jersey10) · The Soft Type Project Authors ([`scfried/soft-type-jersey`](https://github.com/scfried/soft-type-jersey)) | SIL Open Font License 1.1 (`game/presentation/sawing/assets/fonts/OFL.txt`) | Conservar `OFL.txt` junto al `.ttf` al integrar a `dev`. | `Aprobado` |
| Cualquier fuente nueva para `game/presentation/theme/` u otro módulo | Por definir | Solo licencias abiertas verificadas (`SIL OFL 1.1`, `Apache 2.0` o `CC0`) | Debe incluir texto de licencia y registrarse en `LICENSES.md` y aquí antes de commitear. | `Pendiente de verificación` |

---

## 2. Arte 2D, UI, cursor y shaders

| Recurso / Ruta | Origen / Autor | Licencia | Notas y términos | Estado |
|---|---|---|---|---|
| `game/presentation/theme/cursor/cursor_arrow.png`, `game/presentation/theme/cursor/cursor_pointer.png` (48 × 48) | Generados por el equipo con script propio (Pillow), sin recursos externos (`game/presentation/theme/cursor/LICENSES.md`) | Propia del proyecto | Sin dependencias externas. | `Aprobado` |
| `game/presentation/theme/cursor/game_cursor.gd`, `game/presentation/theme/vibeliving_theme.tres`, `game/presentation/theme/scripts/palette.gd`, `game/presentation/theme/scripts/theme_gallery.gd`, `game/presentation/theme/theme_gallery.tscn`, `game/presentation/theme/tests/test_vibeliving_theme.gd`, `game/presentation/theme/README.md`, `game/presentation/theme/assets/LICENSES.md`, `game/presentation/theme/cursor/LICENSES.md` | Escritos para el proyecto (R4); el tema solo usa `StyleBoxFlat` y `GradientTexture2D` generados por código, sin imágenes externas | Propia del proyecto | Todos los archivos de `game/presentation/theme/` están cubiertos y libres de recursos de terceros. | `Aprobado` |
| `game/presentation/hud/assets/shaders/dopamine_aura.gdshader`, `pill_bar.gdshader`, `playground_backdrop.gdshader`, `sleep_tint.gdshader`, `stress_tint.gdshader` | Escritos para el proyecto (R4) | Propia del proyecto | Shaders GLSL/Godot originales sin código copiado de terceros. | `Aprobado` |
| `game/presentation/menus/assets/shaders/button_shine.gdshader`, `logo_shine.gdshader`, `menu_blur.gdshader`, `title_vignette.gdshader` | Escritos para el proyecto (R4) | Propia del proyecto | Nota: añadir `menu_blur.gdshader` a `game/presentation/menus/assets/LICENSES.md` en la próxima PR de R4 para mantener paridad local. | `Aprobado` |
| Gráficos e íconos procedurales por código: `game/presentation/menus/scripts/title_icon.gd`, `title_logo.gd`; `game/presentation/hud/scripts/hud_bar_icon.gd`; `game/presentation/phone/scripts/phone_wallpaper.gd`; `game/presentation/phone/apps/scrolltok/scripts/scrolltok_app.gd` y UI de apps (`crews`, `chateo`, `linkedout`, `stopify`) | Dibujados por código en GDScript por el equipo (R4) | Propia del proyecto | Íconos genéricos de parodia y clips placeholder originales. | `Aprobado` |
| Sprites pixel art de El Aserrador (`game/presentation/sawing/assets/`: `bg.png`, `log_pile.png`, `log_dome.png`, `log_cut.png`, `saw.png`, `arm_left.png`, `arm_right.png`, `sawdust_pose.png`, `sawdust.png`, `loose_log.png`, `icon_log.png`) — *ya en el árbol (`#24`, `#25` fusionadas)* | Generados de forma determinista con primitivas de Pillow en `game/presentation/sawing/assets_src/make_sprites.py` (guía del equipo `template_480x72.png`). Script escrito con asistencia de Claude Code bajo dirección de R4; **sin generadores de imágenes ni recortes externos**. | Propia del proyecto | R5 resuelve la nota de `sawing/assets/LICENSES.md`: código determinista de primitivas geométricas sin dataset de imágenes externas no introduce restricciones de licencia de arte generativo. Conservar `LICENSES.md` al integrar `#24`/`#25`. | `Aprobado` |
| Logo final de VibeLiving (`A01` / `AST-003`) | `game/presentation/menus/assets/vibeliving_logo.png` (1600 × 780, commit de Cruz1122 del 2026-12-08), renderizado por `game/presentation/menus/tools/render_logo_png.gd` a partir del logo dibujado por código en `title_logo.gd`; el repositorio no contiene recursos externos para él | Propia del proyecto (por confirmar) | Prueba en el repositorio: el PNG sale de código del equipo. Falta que el equipo confirme que no hay marcas registradas ni clipart externo en el diseño. Prueba de escala de grises y polaridad en [`README.md`](README.md#logo-grayscale-and-polarity-178-t-617). | `Pendiente de verificación` |
| Arte 2D planificado del GDD: íconos de consumibles (`A14` / `AST-016`), 4 estilos de dashboard (`A27` / `AST-029`), clips pixelados finales de ScrollTok (`A31` / `AST-034`), secuencias/cinemáticas (`A40`, `A41` / `AST-043`, `AST-044`) | Pendientes de producción (R4 / R5) | Por registrar antes de commitear (propia del proyecto, `CC0` o `CC-BY` con atribución) | Debe empaquetarse localmente (`AST-002`) y respetar `ART-004`. | `Pendiente de verificación` |
| Cualquier arte 2D o textura generada con IA sin términos verificados de redistribución gratuita/comercial | Herramienta externa no verificada | Sin licencia clara / incompatible | Debe documentar herramienta, plan, fecha y términos vigentes o sustituirse por arte propio o `CC0`. | `Requiere reemplazo` |

---

## 3. Modelos 3D y texturas

Los modelos de la PR `#103` (fusionada el 2026-12-03) están en el árbol: `.blend` fuente en `game/world/`, `.glb` derivados en `game/world/` y `game/presentation/_models/`. Cada carpeta con modelos o texturas está inventariada en [`game/world/LICENSES.md`](../../game/world/LICENSES.md) y [`game/presentation/_models/LICENSES.md`](../../game/presentation/_models/LICENSES.md), con la herramienta que prueba el propio archivo y el autor del commit de Git. **Ninguna carpeta declara aún origen, uso de IA ni las 5 comprobaciones de `AST-001`**, así que las 44 carpetas están `unverified` y siguen `Pendiente de verificación` en las filas de abajo. El autor del commit no prueba la autoría.

| Recurso / Ruta | Origen / Autor | Licencia | Notas y términos | Estado |
|---|---|---|---|---|
| Cuarto 3D de la pantalla de título (`game/presentation/menus/scripts/title_room.gd`) | Generado por código con primitivas 3D de Godot (sin modelos externos) | Propia del proyecto | Registrado en `game/presentation/menus/assets/LICENSES.md`. | `Aprobado` |
| Personajes modulares, prendas, peinados, lentes y texturas (`game/world/characters/`: `mannequins/`, `ready_to_animate/`, `clothing/`, `hair/`, `accessories/`, `textures/shirts/*.png`, `textures/pants/*.png`; `A15`–`A17`, `A19`–`A20`) — *PR abierta `#103` (`origin/feat/3dmodels`, R3)* | Subidos por R3 (`@juanDiegoR63`); **inventariado en [`game/world/LICENSES.md`](../../game/world/LICENSES.md) como `unverified`; sin declaración de autoría/herramientas** | Sin declarar | Bloqueado para distribución hasta que R3 documente si fueron modelados/texturizados 100 % a mano en Blender o generados con terceros/IA (en caso de IA, cumplir las 5 comprobaciones de `AST-001`). Si algún asset proviene de terceros sin licencia libre, pasa a `Requiere reemplazo`. | `Pendiente de verificación` |
| Entorno y edificios (`game/world/environment/`: `buildings/d2.blend`, `ntronix.blend`, `parking_lot.blend`, `single_story_house.blend`, `two_story_house.blend`, `three_story_luxury_building.blend`, `map/roundabout.blend`; `A02`–`A08`) — *PR abierta `#103` (`origin/feat/3dmodels`, R3)* | Subidos por R3 (`@juanDiegoR63`); **inventariado en [`game/world/LICENSES.md`](../../game/world/LICENSES.md) como `unverified`** | Sin declarar | Misma condición que arriba: registrar origen y licencia en `game/world/LICENSES.md` y limpiar archivos `.zip` y backups señalados en la revisión de `#103`. | `Pendiente de verificación` |
| Mobiliario, decoración y pósteres (`game/world/furnishings/`: `furniture/`, `stores/`, `decor/lamps/`, `decor/plants/`, `decor/posters/*.blend` y texturas `poster_crime6_v3.png`, `poster_gpu_v3.png`, `poster_preorder_v3.png`, `poster_scrolltok_v3.png`; `A09`, `A11`) — *PR abierta `#103` (`origin/feat/3dmodels`, R3)* | Subidos por R3 (`@juanDiegoR63`); **inventariado en [`game/world/LICENSES.md`](../../game/world/LICENSES.md) como `unverified`** | Sin declarar | Atención especial a las 4 texturas `poster_*_v3.png`: confirmar si son arte propio o generadas con IA; verificar que no reutilicen logos ni ilustraciones con derechos de autor (`REL-007`, `ART-004`). | `Pendiente de verificación` |
| Productos y dispositivos (`game/world/products/`: `food/potato_chips.blend`, `speedmin.blend`, `technology/consoles/waste_station*.blend`, `laptops/*.blend`, `monitors/*.blend`, `phones/*.blend`, `vapes/*.blend`; `A10`, `A12`–`A14`) — *PR abierta `#103` (`origin/feat/3dmodels`, R3)* | Subidos por R3 (`@juanDiegoR63`); **inventariado en [`game/world/LICENSES.md`](../../game/world/LICENSES.md) como `unverified`** | Sin declarar | Confirmar origen propio en Blender o licencia libre compatible en `game/world/LICENSES.md` antes del merge final / build pública. | `Pendiente de verificación` |
| Packs 3D abiertos planificados como apoyo o reemplazo (**Kenney**, **Quaternius**) | [kenney.nl](https://kenney.nl/) · [quaternius.com](https://quaternius.com/) | `CC0 1.0 Universal` (Dominio Público) | Fuentes preaprobadas por R5. Al importar un modelo concreto, registrar nombre del pack, archivo y URL en `LICENSES.md` y aquí para cambiar su estado a `Aprobado`. | `Pendiente de verificación` |
| Assets de la **Unity Asset Store** (mencionados como posibilidad en `menus/assets/LICENSES.md`) | Unity Asset Store | Standard Unity Asset Store EULA (no libre / incompatible por defecto con redistribución abierta en Godot) | **Prohibido integrar** bajo el EULA estándar. Cualquier asset proveniente de la Unity Asset Store sin licencia abierta independiente verificada (`CC0` / `MIT`) debe sustituirse. | `Requiere reemplazo` |
| Modelos 3D o texturas generados con IA (p. ej. Meshy, Tripo, Rodin, generadores de imagen) sin términos verificados ni revisión `AST-001` | Generadores de IA externos | Restringida o no verificada | Requieren: (1) registro de herramienta, plan, fecha y términos vigentes que permitan redistribución gratuita en itch.io sin pago (`TEC-007`), y (2) revisión `AST-001` (consistencia, optimización, colisiones, topología y derechos de uso). Sin ambos, **no pueden entrar**. | `Requiere reemplazo` |
| Modelos de pago o recursos copiados de juegos de referencia (p. ej. *Schedule I*) | Terceros (`TEC-007`, `ART-004`) | Propietaria / de pago | Terminantemente prohibidos en el repositorio. | `Requiere reemplazo` |

---

## 4. Música y efectos de sonido (Audio)

`dev` ya incluye sonido (SFX, ambientes, música y voces) en `game/presentation/audio/assets/`. Esta sección fija la **decisión oficial de R5** para los issues de audio de M5 (`#25`, `#185`, `#186`, `#187`).

### 4.1 Política aprobada de fuentes y licencias de audio (Decisión R5)

1. **Fuentes aprobadas sin fricción (recomendadas para `#25`, `#185`, `#186`, `#187`):**
   - **Audio original del equipo:** grabaciones propias (foley casero, voces estilizadas grabadas por el equipo) o música compuesta por el equipo en DAW/tracker. Licencia: propia del proyecto.
   - **Efectos sintetizados localmente:** generados con herramientas deterministas de síntesis como **JSFXR / sfxr**, **Bfxr**, **ChipTone** o scripts de síntesis propios (sin muestras de terceros). Libres de derechos de terceros.
   - **Bibliotecas `CC0 1.0` (Dominio Público):**
     - **Kenney Audio** (`CC0 1.0`) — https://kenney.nl/assets/category:Audio
     - **Freesound** filtrado estrictamente a licencia **`Creative Commons 0 (CC0)`** — https://freesound.org/
     - **OpenGameArt** filtrado estrictamente a **`CC0`** — https://opengameart.org/
2. **Fuentes aprobadas con atribución obligatoria:**
   - **Licencias `CC-BY 3.0` / `CC-BY 4.0`** (p. ej. Freesound `CC-BY`, OpenGameArt `CC-BY`, FreePD/Incompetech bajo `CC-BY`): permitidas **únicamente** si el autor anota la línea exacta de atribución (título, autor, URL y licencia) en el `assets/LICENSES.md` del módulo, en este registro y en la pantalla de créditos (`A35`).
3. **Licencias de audio NO permitidas (`Requiere reemplazo`):**
   - **`CC-BY-NC` (No Comercial)** y **`CC-BY-ND` (Sin Derivadas):** rechazadas para evitar conflictos con contribuciones voluntarias en itch.io (`REL-001`) y con la edición/recorte de bucles en el motor.
   - **`CC-BY-SA`:** evitar salvo aprobación explícita de R5, por el efecto *ShareAlike* sobre obras derivadas.
   - **Audio de pago o extraído de juegos/plataformas comerciales:** prohibido (`TEC-007`, `ART-004`).
4. **Formatos técnicos y almacenamiento (`AST-002`, `ADR-0004`):**
   - Empaquetar siempre localmente en `game/presentation/<feature>/assets/`.
   - Usar **`.ogg` (Vorbis)** para música y ambientes largos; **`.wav` o `.ogg`** para SFX cortos.
   - Mantener cada archivo **`< 10 MiB`**; si alguno alcanza `>= 10 MiB`, aplicar `git lfs track "<ruta-exacta>"` (`ADR-0004`).

### 4.2 Política explícita sobre audio y arte generados con IA (`REL-007`, `AST-001`, `TEC-007`)

> Un recurso generado con IA **no** es utilizable sin restricciones por defecto (`REL-007`).

Si un colaborador propone incluir música o arte generado con IA (por ejemplo, las 5 canciones preliminares de Stopify del documento de concepto o audio generado con Suno, Udio u otra plataforma):

1. **Registro obligatorio antes del commit:** se debe documentar en `assets/LICENSES.md` y en este registro:
   - herramienta y versión exacta,
   - tipo de plan usado (gratuito vs. de pago),
   - fecha de generación e identificador/enlace del recurso,
   - **términos de uso vigentes** (URL y resumen) que autoricen expresamente la **redistribución gratuita en un videojuego público en itch.io** (incluyendo posibles aportes voluntarios, `REL-001`).
2. **Planes gratuitos con restricción no-comercial o titularidad retenida:** quedan **NO aprobados** y marcados como **`Requiere reemplazo`**. (Los planes gratuitos habituales de servicios como Suno o Udio restringen el uso comercial y/o la distribución fuera de uso personal; tampoco se permite pagar suscripciones para obtener licencia comercial debido a `TEC-007`: presupuesto 0 COP.)
3. **Regla práctica para el proyecto (y para `#25`):** preferir siempre **SFX sintetizados (JSFXR/sfxr/ChipTone), grabaciones propias o bibliotecas `CC0` / `CC-BY`**. Cualquier canción o efecto generado con IA cuyos términos no autoricen de forma verificable su redistribución libre en itch.io debe reemplazarse antes de publicar.

### 4.3 Inventario de recursos de audio

| Recurso / ID GDD | Ruta esperada / Issue | Origen / Autor | Licencia / Términos | Estado |
|---|---|---|---|---|
| SFX del minijuego de aserrado: corte, fallo y resultado | `game/presentation/audio/assets/sfx/` (`#25`) | Sintetizados por script propio (`make_sounds.py`) | Propia del proyecto; registrado en `game/presentation/audio/assets/LICENSES.md` | `Implementado` |
| SFX de interfaz, vibecoding y avatar (`A37` / `AST-040`): acierto, compra, notificación, clic, uso de objetos | `game/presentation/audio/assets/sfx/` (`#185`) | Sintetizados por script propio (`make_sounds.py`), salvo los vendorizados CC0 de la fila siguiente | Propia del proyecto y CC0 1.0; registrado en `game/presentation/audio/assets/LICENSES.md` | `Implementado` |
| SFX vendorizados CC0 (`A37` / `AST-040`): `miss`, `step_1..4` (Kenney); puertas, ventanas, `sit` y `stand` (Freesound, revisión del 2026-12-08). `ui_error` y `saw_victory` pasaron a síntesis propia el 2026-12-08 | `game/presentation/audio/assets/sfx/` (`#185`) | Kenney (CC0 1.0): `error_003.ogg`, `footstep_wood_000..003.ogg`; usuarios de Freesound (CC0 1.0, comprobada en cada página el 2026-12-08). Detalle por archivo en `game/presentation/audio/assets/LICENSES.md`. | CC0 1.0 (sin atribución obligatoria; crédito de cortesía en los créditos del juego) | `Verificado` |
| Ambientes urbanos y de oficina CC0: `amb_home`, `amb_street`, `amb_office`, `amb_office_active`, `amb_keys_a/b`, `amb_fan`, `amb_corporate`, `amb_shop`, `amb_ending` (`A36` / `AST-039`) | `game/presentation/audio/assets/ambience/` (`#186`) | Free SFX Library (CC0 1.0), carpetas `barty-motion-graphics`, `redeclipse-ambience` y `lavender-cc0-sounds` (<https://github.com/Robj1925/free-sfx-library>); `amb_office` y `amb_office_active` son grabaciones CC0 de Freesound (kyles, DiArchangeli) desde el 2026-12-08. Normalizados a 0.7 de pico, mono 22 050 Hz y mezclados bajos. | CC0 1.0 (sin atribución obligatoria); registrado en `game/presentation/audio/assets/LICENSES.md` | `Verificado` |
| Vocalizaciones estilizadas de NPCs (`A38` / `AST-041`) | `game/presentation/audio/assets/voices/` (`#187`) | Sintetizadas por script propio (`make_sounds.py`) | Propia del proyecto; registrado en `game/presentation/audio/assets/LICENSES.md` | `Implementado` |
| Música de Stopify, música por establecimiento y cierre (`A39` / `AST-042`, `APP-010`) | `game/presentation/audio/assets/music/` (`#186`) | Composiciones propias del secuenciador de `make_sounds.py`; sustituyen las 5 canciones de referencia generadas con IA | Propia del proyecto; registrado en `game/presentation/audio/assets/LICENSES.md` | `Implementado` |
| Cualquier otro audio generado con IA sin términos verificados de redistribución libre | Generador externo | Términos no verificados o no comerciales | Reemplazar por `CC0`, `CC-BY` (con crédito), síntesis local o grabación original. | `Requiere reemplazo` |

---

## 5. Referencias literarias, parodias y propiedad del código

| Recurso / Referencia | Autor / Origen | Estado de derechos / Licencia | Regla obligatoria del equipo | Estado |
|---|---|---|---|---|
| Cuento colombiano **«Que pase el aserrador»** (motivo narrativo de escena S04 y minijuego El Aserrador, `NAR-007`, `#184`) | **Jesús del Corral** (confirmado mediante la edición del Ministerio de Cultura de Colombia, colección *Leer es mi cuento* n.º 46, [`2022_46_Que_pase_el_aserrador_v11.pdf`](https://mng.mincultura.gov.co/areas/artes/literatura/Documents/LeerEsMiCuento/2022_46_Que_pase_el_aserrador_v11.pdf), según `OQ-49`). | **Abierto / Pendiente de verificación:** el año de primera publicación y el estado jurídico de derechos de autor del texto original **no están verificados y permanecen abiertos** (`OQ-49`, `REL-007`). | **Regla obligatoria (`NAR-007` / `REL-007`):** narrar únicamente el motivo (alguien afirma dominar un oficio, recibe la oportunidad y aprende sobre la marcha) con **palabras 100 % originales del equipo**. **Prohibido citar, copiar o reproducir** texto del cuento original ni ilustraciones de la edición del Ministerio de Cultura. Mantener el estado de derechos como abierto hasta verificación humana antes de distribución pública. | `Pendiente de verificación` |
| Marcas y nombres ficticios de parodia (`NAR-024`, `REL-007`, `ART-004`): *D2, Ntronix, Admiria, Crews, LinkedOut, ScrollTok, Stopify, WasteStation, Speedmin, Optical Studio, Copassanger, OpenVibe, Vibex, Pointer, Clawd* | Creados por el equipo como sátira de la industria tecnológica y comercios locales | Propia del proyecto (sujeto a revisión pre-publicación) | Una parodia no otorga autorización comercial por sí sola (`REL-007`). Verificar antes de publicar en itch.io que ningún nombre, logotipo o póster copie marcas registradas ni recursos de otros videojuegos (como *Schedule I*). | `Pendiente de verificación` |
| Código fuente del repositorio (`game/`, `tools/`, `docs/`) | Equipo VibeLiving (`Cruz1122`, `juanDiegoR63`, `GuzGuz0208`, `altamayo02`, R2) | Propietaria, «All rights reserved» (archivo [`LICENSE`](../../LICENSE) en la raíz; decisión GDD-D6) | Titulares confirmados por el equipo el 2026-12-14 y nombrados en `LICENSE` y en el preset de Windows: Alejandro Martínez Orozco, Jose Daniel Restrepo Orozco, Juan Camilo Cruz Parra, Juan Diego Rendón Tabares y Juan Esteban Guzmán Henao (nombres completos de la portada del GDD 1.2.0). Antes de publicar el repositorio o distribuir binarios en itch.io (`REL-007`) falta confirmar si la universidad tiene derechos sobre la entrega académica. | `Pendiente de verificación` |

---

## 6. Lista de verificación antes de entrega y publicación

Antes de generar la build final o publicar en itch.io (`REL-001`, `REL-007`, `TEC-007`, `AST-002`):

- [ ] No queda ningún recurso en estado `Requiere reemplazo` dentro del repositorio ni en los paquetes exportados.
- [ ] Todo recurso externo o generado con IA que permanezca en el juego pasó a `Aprobado` con origen, URL/herramienta y licencia documentados en su `LICENSES.md` local y en este registro.
- [ ] `game/world/LICENSES.md` documenta todos los modelos `.blend` y texturas `.png` de PR `#103` (y cumple `AST-001` para cualquier recurso asistido por IA).
- [ ] Todos los archivos `OFL.txt` y atribuciones `CC-BY` están empaquetados y reflejados en la pantalla de créditos (`A35`).
- [ ] La escena S04 (`#184`) cuenta el motivo de «Que pase el aserrador» (Jesús del Corral) en palabras originales sin citar el texto del cuento.
- [ ] El build exportado se ejecuta sin conexión a internet (`AST-002`) y no incluye dependencias ni recursos de pago (`TEC-007`).
- [x] El repositorio tiene definida la licencia de su código fuente (`REL-007`): `LICENSE` en la raíz, «All rights reserved» (decisión GDD-D6); los recursos de terceros conservan la licencia de su `LICENSES.md`.
