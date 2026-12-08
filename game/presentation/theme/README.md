# Tema visual base (R4-04)

`vibeliving_theme.tres` es el `Theme` compartido de todas las interfaces de VibeLiving.
Se asigna en la propiedad **Theme** del nodo raíz `Control` de cada escena de UI. Los hijos lo heredan.

- Galería: `res://game/presentation/theme/theme_gallery.tscn` (muestra todos los controles con el tema).
- Constantes de color para código: `scripts/palette.gd` (`preload`, sin `class_name` ni autoload).
- Anillo de foco para controles con cajas propias: `scripts/focus_ring.gd` (ver «Un solo estilo de selección»).

## Controles con estilo

| Tipo | Estilos |
|---|---|
| `Button` | vidrio sobrio (como las figuras del acceso rápido del HUD): relleno muy translúcido con el tinte mezclado hacia `TEXT_MUTED` (`GLASS_CALM`), borde claro de 2 px y esquinas redondas (`BUTTON_RADIUS`, `corner_detail` `BUTTON_CORNER_DETAIL`). Todos los botones comparten esa silueta en reposo; `juicy_button.gd` la redondea hasta una cápsula mientras el botón está seleccionado (ratón o teclado) y la deja quieta con `reduce_motion`. Texto blanco en negrita con contorno oscuro fino (3 px); el foco es un borde fino claro (`FOCUS`, 2 px) redondeado igual que el botón. Las cajas a mano usan `UiTokens.glass_button(tinte, estado, radio)` (`PILL_RADIUS` para una cápsula); los secundarios del menú son vidrio morado sobrio (`menu_style.gd`) |
| `Label` | texto blanco (`TEXT`); `BoldLabel` para negrita |
| `Panel` / `PanelContainer` | panel carbón semitransparente con borde `PANEL_BORDER` de 2 px; `HudRow` para las píldoras del HUD |
| `ProgressBar` | pista oscura y relleno de acento; las variaciones colorean cada barra |
| `LineEdit` | fondo oscuro con borde `PANEL_BORDER`, borde fino de acento al enfocar, placeholder atenuado |

**Variaciones de tipo** (`theme_type_variation`): `DopamineBar`, `SleepBar`, `StressBar`, `StressCriticalBar`, `RuminationBar`, `ScreenBackground`, `HudRow`, `BoldLabel`, `HeaderLabel`, `BrandLabel`, `MutedLabel`, `TitleLabel`, `SubtitleLabel`, `CaptionLabel`, `CardPanel` y `Chip`.

## Guía de diseño (#178)

Valores en `scripts/ui_tokens.gd` (`preload`, sin `class_name`); el tema los usa y `tests/test_ui_tokens.gd` lo comprueba. La galería muestra la escala.

- **Espaciado:** solo `SPACE_1..SPACE_6` = 4 / 8 / 12 / 16 / 24 / 32 px (huecos, paddings y márgenes).
- **Radios:** `RADIUS_S` 6 (chips, insignias), `RADIUS_M` 10 (campos, ranuras), `RADIUS_L` 16 (paneles, botones, barras, píldoras del HUD).
- **Texto:** `TitleLabel` 40, `SubtitleLabel` 28, cuerpo 24 (`Label`), `CaptionLabel` 18 en `TEXT_MUTED` (mínimo legible a 1920x1080). `HeaderLabel` (56) queda para portadas.
- **Bordes:** 1 px (separadores, chips) y 2 px (paneles, foco). **Sombra:** una sola, sutil (4 px, tinta al 35 %), solo en `CardPanel`.
- **Botones:** padding 28 x 12 (como en `dev`; las pruebas de opciones de R1 lo fijan), radio 18; normal / hover / pulsado en los tres verdes; deshabilitado = el verde al 40 % con texto `TEXT_MUTED`; foco = el anillo único de 2 px.
- **Variaciones nuevas:** `TitleLabel`, `SubtitleLabel`, `CaptionLabel`, `CardPanel` (panel con padding 24 y la sombra) y `Chip` (insignia de alto único: padding 4 x 12, radio 6).
- Helpers: `UiTokens.panel_style(pad, shadow)`, `UiTokens.chip_style(bg)`, `UiTokens.margin(container, n)`. No añaden colores: todo sale de `palette.gd`.

## Paleta corta de la interfaz

**Regla:** interfaz: morado + un verde; barras y logos conservan sus colores. Nada de amarillo, naranja, azul, cian, rosa ni rojo como acento, borde, foco, chip o fondo de la interfaz; los avisos se marcan con el texto (`TEXT` o `TEXT_MUTED`), no con color. Sin contornos oscuros gruesos ni brillos; bordes de 1 a 2 px. Los valores de abajo son los aprobados y no se cambian: todas las pantallas ya los usan, así que la calma viene de las formas, no de colores nuevos.

| Uso | Hex | Constante |
|---|---|---|
| Fondo de pantallas (cuarto morado) | `#2E2340` | `BACKGROUND` |
| Panel / borde del panel | `#1B1B24` al 92 % / `#3C344D` | `PANEL` / `PANEL_BORDER` |
| Acción (el único verde): normal / hover / pulsado | `#4CC35A` / `#68D575` / `#349B41` | `BUTTON` (= `ACCENT`) / `BUTTON_HOVER` / `BUTTON_PRESSED` |
| Texto / secundario | `#FFFFFF` / `#CAC3D9` | `TEXT` / `TEXT_MUTED` |
| Foco y selección (borde de 2 px) | `#CAC3D9` | `FOCUS` (= `TEXT_MUTED`) |

Contraste mínimo comprobado en `tests/test_theme_contrast.gd` (WCAG, ≥ 4,5:1): `TEXT` y `TEXT_MUTED` sobre `BACKGROUND` y `PANEL`. Sobre el verde, el texto blanco se lee por su contorno oscuro fino. La prueba también falla si cambia alguno de estos valores.

## Paleta completa

> Tomada a ojo de los mockups del GCD (HUD, pantalla de título, «Torre de control»). `# PROVISIONAL (R5: paleta final)`

| Uso | Hex | Constante |
|---|---|---|
| Dopamina (ícono) / barra iridiscente fría | `#FF6FAE` / `#7B5CFF → #4F7BFF → #3FD0FF → #6FFFE0 → #B69CFF → #E07BFF` | `DOPAMINE` / `DOPAMINE_GRADIENT` |
| Sueño | `#2F80ED` | `SLEEP` |
| Estrés | `#F5A20A` | `STRESS` |
| Elucubración | `#A259F7` | `RUMINATION` |
| Estrés al 100 % y tinte de pantalla | `#F03A3A` | `STRESS_CRITICAL` |
| Panel del HUD (85 % de opacidad) / pista / borde de barra | `#1B1B24` / `#15151C` / `#C9C9D3` | `HUD_PANEL` / `TRACK` / `BAR_BORDER` |
| Amarillo de marca («Living», logo ACME) | `#FFC629` | `BRAND_YELLOW` |
| Degradado «Torre de control» | `#D63AF9 → #22D3EE` | `CONTROL_TOWER_START/END` |
| Tinta del logo y contorno fino del texto (no usar como borde grueso) | `#1F192A` | `OUTLINE` |

## Tipografía

- Tamaño base de 24 px (`default_font_size`); botones de 26 px y títulos (`HeaderLabel`) de 40 px. `# PROVISIONAL (R5: tamaño mínimo de texto)`
- **Una sola familia: Fredoka (OFL)**, la del menú de título (#178). El tema la toma de `menus/assets/fonts/fredoka_variable.ttf` (no se copia): `default_font` es Fredoka de peso 500 y la negrita (`Button`, `BoldLabel`, `HeaderLabel`, `BrandLabel`) es Fredoka de peso 700, la misma de `fredoka_bold.tres`. Las pantallas no ponen su propia fuente: heredan la del tema. Licencia en [`assets/LICENSES.md`](assets/LICENSES.md).
- **Tamaños compensados (#178).** Medido a 1920x1080: Fredoka 500 queda dentro del 6 % de la fuente anterior (altura de x −6 %, mayúsculas −1 %) y conserva sus tamaños. La negrita de Fredoka 700 dibuja la x un 10 % más baja y las mayúsculas y cifras un 7-8 % más bajas que la negrita anterior (fuente del motor engrosada), y es un 7 % más angosta. Por eso los textos pequeños en negrita suben ×1,1 (`scripts/font_sizes.gd`, `FontSizes.bold(tamaño)`): `BoldLabel` pasa a 26 px, el HUD (porcentaje 20, nombres 29, reloj y saldo 31, ranuras 26 y 29), el precio de la tienda (29), la insignia del tutorial (26), el hablante de los subtítulos y las etiquetas en negrita de las apps del celular (por sus funciones `_label`). Con eso recuperan su tamaño visual y casi su mismo ancho.

## Un solo estilo de selección

El foco es el anillo fino del tema (`Button/focus`): 2 px, sin relleno, sin brillo y sin crecer. Los controles que dibujan sus propias cajas usan `scripts/focus_ring.gd`, que copia ese anillo:

```gdscript
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
button.add_theme_stylebox_override(&"focus", FocusRing.ring(16))          # superficie oscura: FOCUS
button.add_theme_stylebox_override(&"focus", FocusRing.ring(12, true))    # superficie clara (Crews): tinta OUTLINE
button.add_theme_stylebox_override(&"focus", FocusRing.ring(18))  # botón de vidrio redondeado
row.add_theme_stylebox_override(&"focus", FocusRing.inside(normal_box))   # fila que recorta (clip_contents)
```

Sobre superficies claras (las tarjetas blancas de Crews, la fila amarilla de contratos) el anillo claro no se vería, así que usa la tinta (`OUTLINE`) y se separa 2 px del borde de la tarjeta. Nada de amarillo ni blanco grueso. El campo de texto (`LineEdit`) conserva su borde fino verde al escribir (aprobado el 2/12).

## Excepciones aprobadas

| Dónde | Qué usa | Por qué |
|---|---|---|
| Franja pixel de El Aserrador (`sawing/sawing_strip.tscn`) | Fuente pixel Jersey 10 (OFL) | Estilo de arte aprobado de la franja (`sawing/STRIP.md`). |
| Monitor del computador en el nivel II (`computer/scripts/computer_screen.gd`) | Fuente monoespaciada del sistema | Identidad de la herramienta «desde la terminal» (`docs/contracts/presentation_computer.md`, #141). |
| Logo «VibeLiving» (`menus/scripts/title_logo.gd`) | Fredoka 700 dibujada por código | Es la misma familia; el logo es arte, no texto de la interfaz. |
| Letreros 3D de las cinemáticas (`cinematics/scripts/ending_stage.gd`, `Label3D`) | Fuente del motor | Son utilería del mundo 3D (letreros, sellos, logos de marcas ficticias), no interfaz. |
| «?» del ícono de evento del HUD (`hud/scripts/hud_event_notice.gd`) | Fuente del motor | Es parte de un ícono dibujado; los íconos no se tocan. |

`tests/test_one_style.gd` abre la galería y cada *playground* (y cada app del celular) y falla si un texto no usa Fredoka o si un botón enfocable tiene otro foco, salvo estas excepciones.

## Tecla dibujada (12/12)

- `scripts/key_cap.gd`: la **única** tecla de VibeLiving. Donde la interfaz nombra una tecla (acceso rápido 1-4, acciones del inventario, pistas) se dibuja esta tecla low poly en vez de la letra sola: tapa de ocho lados (esquinas biseladas), lado oscuro para la profundidad, cara más clara con bisel facetado arriba, borde fino claro y el glifo en Fredoka. Se ajusta al ancho del glifo («Esc» es más ancha).
- Uso: `KeyCap.make("E")`, `KeyCap.hint(["1", "2"], "Elegir")` (teclas y texto atenuado) y `KeyCap.attach(boton, ["F"])` (teclas dentro de un `Button`, a la izquierda del texto; ensancha igual el margen derecho para que el texto quede centrado y el botón simétrico; llamar con el botón ya en el árbol).
- Movimiento de botones: `scripts/button_motion.gd` (`ButtonMotion.attach(boton)`) levanta el botón seleccionado al 105 % con un rebote suave, lo aplasta al pulsar y lo devuelve con un destello; `juicy_button.gd` hace lo mismo en los menús. Con `reduce_motion` no hay escala ni destello. Ojo: un contenedor reinicia la escala de sus hijos al reordenarlos, así que las animaciones de escala van en un nodo que no sea hijo directo de un contenedor.
- `tests/test_one_style.gd` revisa que cada tecla use Fredoka.
