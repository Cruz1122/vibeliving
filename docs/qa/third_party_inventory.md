# Inventario de recursos de terceros (build 1.1)

Revisión del 2026-12-16 para la venta de la versión 1.1.

Complementa el [registro de derechos y licencias](rights_and_licenses_registry.md). Allí se definen las reglas; aquí se lista lo que el juego distribuye hoy, qué crédito exige cada licencia y qué falta resolver. El detalle de cada archivo está en el `LICENSES.md` de su carpeta.

Política del documento: **no se borra ni se reemplaza nada sin aprobación del equipo.** El plan de reemplazo de la sección 4 es una propuesta.

## 1. Lo que el juego distribuye

| Tipo | Recurso | Licencia | ¿Exige crédito? | Dónde se acredita en el juego | Fuente del dato |
|---|---|---|---|---|---|
| Motor | Godot Engine 4.7.2 | MIT (Expat) | **Sí**: el aviso de copyright y el texto de la licencia | Créditos → «Atribuciones de terceros» → «Licencia de Godot Engine» (texto completo de `Engine.get_license_text()`) | `LICENSE` de Godot |
| Motor | Componentes de terceros de Godot (FreeType, ENet, Mbed TLS y otros 98) | Varias (MIT, BSD, FTL, Apache 2.0, zlib…) | FreeType, ENet y Mbed TLS piden crédito visible (guía «Complying with licenses» de Godot) | La misma tarjeta: líneas de copyright de esos tres y la lista de los demás, leídas de `Engine.get_copyright_info()` | `Engine.get_copyright_info()` |
| Fuente | Fredoka (`menus/assets/fonts/fredoka_variable.ttf`) | SIL OFL 1.1 | Sí: el aviso y la licencia deben acompañar a la fuente | Créditos + `fonts/OFL.txt` (exportado con la fuente) | `menus/assets/LICENSES.md` |
| Fuente | Jersey 10 (`sawing/assets/fonts/jersey10_regular.ttf`) | SIL OFL 1.1 | Sí, igual que Fredoka | Créditos + `fonts/OFL.txt` | `sawing/assets/LICENSES.md` |
| Fuente | Pixelify Sans (`sawing/assets/fonts/pixelify_sans_variable.ttf`) | SIL OFL 1.1 | Sí, pero **falta su `OFL.txt`** | Sin uso en el juego: solo la referencia el huérfano `pixelify_sans_bold.tres` | Ver 3.4 |
| Audio | SFX de Kenney (Impact Sounds, Interface Sounds, Digital Audio) | CC0 1.0 | No (crédito de cortesía) | Créditos → «Sonidos» | `audio/assets/LICENSES.md`, `hud/arcade/LICENSES.md` |
| Audio | Ambientes y SFX de Free SFX Library | CC0 1.0 | No (cortesía) | Créditos → «Sonidos» | `audio/assets/LICENSES.md` |
| Audio | Grabaciones de 28 usuarios de Freesound | CC0 1.0, comprobada en cada página el 2026-12-08 | No (cortesía) | Créditos → «Sonidos», con la lista de autores | `audio/assets/LICENSES.md`, `hud/arcade/LICENSES.md`, `first_person/sounds/LICENSES.md` |
| Audio | SFX, voces y música sintetizados por `make_sounds.py` y `make_sound_options.py` | Del proyecto | — | — | `audio/assets/LICENSES.md` |
| Video | 48 clips de ScrollTok (`world/first_person/scrolltok/`) | Ver 3.1 | — | `scrolltok/CREDITS.md` (no en el juego) | `scrolltok/CREDITS.md` |
| 3D | Modelos `.blend` / `.glb` de `game/world/` y `game/presentation/_models/` | Sin declarar (`unverified`) | Desconocido | — | `world/LICENSES.md`, `_models/LICENSES.md` |
| 2D | Logo, ícono, splash, cursor, sprites de El Aserrador, íconos del HUD | Del proyecto (generados por código) | — | — | `LICENSES.md` de cada carpeta |

**No hay recursos CC-BY, NC (no comercial) ni ND (sin obras derivadas) declarados.** Si se agrega uno CC-BY, su crédito es obligatorio y va en `THIRD_PARTY` de `game/presentation/menus/scripts/credits_panel.gd`.

## 2. Créditos obligatorios: estado

| Requisito | Estado |
|---|---|
| Aviso MIT de Godot con el texto de la licencia | ✅ En los créditos (texto completo, leído del motor en ejecución) |
| Crédito de FreeType, ENet y Mbed TLS | ✅ En los créditos, con sus líneas de copyright |
| Fredoka: aviso + OFL | ✅ En los créditos; `OFL.txt` junto a la fuente |
| Jersey 10: aviso + OFL | ✅ En los créditos (antes faltaba); `OFL.txt` junto a la fuente |
| CC0 (Kenney, Free SFX Library, Freesound) | ✅ Crédito de cortesía en los créditos (no lo exige la licencia) |

## 3. Pendientes que bloquean o ponen en riesgo la venta

### 3.1 Clips de ScrollTok, 46 de 48 sin derechos (bloqueante)
- **Clips de TikTok:** 44 son publicaciones de TikTok de terceros: `tiktok_01..40` y `arabic_*`. Se descargaron, se pixelaron y se les subió el tono, pero **eso no da derechos**: no hay licencia ni permiso de los autores.
- **Copias de Wikimedia:** `sahur_echo` y `rap_cappuccino` son copias de Wikimedia Commons de obras de TikTok y YouTube. Commons las marca como dominio público por ser generadas por computadora, pero el origen es dudoso.
- **Únicos clips seguros:** `meme_67_cartoon` y `meme_67_gesture`, ambos CC0 desde su origen en Commons.
- **Decisión del equipo (2026-12-16):** por ahora solo se documenta.
- **Para la build comercial:** sustituir los clips por animaciones propias (por ejemplo, low-poly o pixeladas generadas por código) o dejar solo los dos clips CC0.

### 3.2 Dos sonidos sin origen declarado
`game/world/first_person/sounds/controller_click.wav` y `speedmin_swallow.wav` llegaron en el commit `00d7627c` (#264, 2026-12-06), pero no aparecen en `first_person/sounds/LICENSES.md`.

### 3.3 Modelos 3D sin procedencia
Todas las filas de `game/world/LICENSES.md` y `_models/LICENSES.md` están en `unverified`: origen, uso de IA y las 5 comprobaciones de AST-001 siguen sin declarar. Preocupan sobre todo los pósteres y las calcomanías con marcas reconocibles.

### 3.4 Pixelify Sans sin licencia adjunta
La OFL exige distribuir la licencia con la fuente. El archivo no se usa en ninguna escena.

### 3.5 `orbita/double_jump.wav`
Es de Kenney «Digital Audio» (CC0) según un espejo de OpenGameArt, pero la página no se pudo volver a abrir el 2026-12-08. Falta confirmarlo.

## 4. Plan de reemplazo (propuesta: no se ejecuta sin aprobación)

| # | Recurso | Acción propuesta | Responsable sugerido |
|---|---|---|---|
| 1 | Clips de ScrollTok de TikTok y las 2 copias dudosas | Clips propios generados por código, o dejar solo los 2 CC0. Mientras tanto, excluirlos del export comercial. | R4 + R5 |
| 2 | `controller_click.wav`, `speedmin_swallow.wav` | Preguntar a quien los subió (#264) de dónde salieron. Si no hay respuesta, sintetizar reemplazos con `make_sound_options.py` y registrarlos. | R1 / R4 |
| 3 | Modelos 3D | Llenar `asset_provenance_questionnaire.md` con R3, carpeta por carpeta. Lo que tenga marcas reales se rehace. | R3 |
| 4 | Pixelify Sans | Opción a: añadir su `OFL.txt`. Opción b: excluir la fuente y el `.tres` huérfano del export. | R4 |
| 5 | `double_jump.wav` | Volver a verificarlo en kenney.nl. Si no se confirma, sintetizar un reemplazo. | R4 |

## 5. Cómo mantener este inventario
- Todo recurso nuevo va primero al `LICENSES.md` de su carpeta (`tools/validate_structure.py` lo exige para modelos, imágenes y audio de `game/world/`).
- Si su licencia exige crédito, también va a `THIRD_PARTY` en `credits_panel.gd`; la prueba `test_menus.gd` comprueba los créditos obligatorios.
- Hay que actualizar este documento y el registro en el mismo commit.
