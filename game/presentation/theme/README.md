# Tema visual base (R4-04)

`vibeliving_theme.tres` es el `Theme` compartido de todas las interfaces de VibeLiving.
Se asigna en la propiedad **Theme** del nodo raíz `Control` de cada escena de UI. Los hijos lo heredan.

- Galería: `res://game/presentation/theme/theme_gallery.tscn` (muestra todos los controles con el tema).
- Constantes de color para código: `scripts/palette.gd` (`preload`, sin `class_name` ni autoload).

## Controles con estilo

| Tipo | Estilos |
|---|---|
| `Button` | verde sobrio sin contorno ni sombra, texto blanco roto en negrita; el foco es un borde fino claro (`FOCUS`, 2 px) |
| `Label` | texto blanco roto (`TEXT`); `BoldLabel` para negrita |
| `Panel` / `PanelContainer` | panel carbón semitransparente con borde `PANEL_BORDER` de 2 px; `HudRow` para las píldoras del HUD |
| `ProgressBar` | pista oscura y relleno de acento; las variaciones colorean cada barra |
| `LineEdit` | fondo oscuro con borde `PANEL_BORDER`, borde fino claro (`FOCUS`) al enfocar, placeholder atenuado |

**Variaciones de tipo** (`theme_type_variation`): `DopamineBar`, `SleepBar`, `StressBar`, `StressCriticalBar`, `RuminationBar`, `ScreenBackground`, `HudRow`, `BoldLabel`, `HeaderLabel`, `BrandLabel` y `MutedLabel`.

## Paleta corta de la interfaz

**Regla:** interfaz: morado + un verde; barras y logos conservan sus colores. Nada de amarillo, naranja, azul, cian, rosa ni rojo como acento, borde, foco, chip o fondo de la interfaz; los avisos se marcan con el texto (`TEXT` o `TEXT_MUTED`), no con color. Sin contornos oscuros gruesos ni brillos; bordes de 1 a 2 px.

| Uso | Hex | Constante |
|---|---|---|
| Fondo de pantallas (cuarto morado) | `#2E2340` | `BACKGROUND` |
| Panel / borde del panel | `#1B1B24` al 92 % / `#5A4F70` | `PANEL` / `PANEL_BORDER` |
| Acción (el único verde): normal / hover / pulsado | `#38694A` / `#3C7451` / `#2E5B3E` | `BUTTON` (= `ACCENT`) / `BUTTON_HOVER` / `BUTTON_PRESSED` |
| Texto / secundario | `#ECE8F4` / `#CAC3D9` | `TEXT` / `TEXT_MUTED` |
| Foco y selección (borde de 2 px) | `#CAC3D9` | `FOCUS` (= `TEXT_MUTED`) |

Contraste mínimo comprobado en `tests/test_theme_contrast.gd` (WCAG, ≥ 4,5:1): `TEXT` y `TEXT_MUTED` sobre `BACKGROUND` y `PANEL`, y `TEXT` sobre los tres verdes (5,3 / 4,6 / 6,5:1).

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
| Tinta del logo (no usar como borde grueso de interfaz) | `#1F192A` | `OUTLINE` |

## Tipografía

- Tamaño base de 24 px (`default_font_size`); botones de 26 px y títulos (`HeaderLabel`) de 40 px. `# PROVISIONAL (R5: tamaño mínimo de texto)`
- **Fuente:** por ahora se usa la fuente por defecto del motor Godot (incluida en el motor, bajo la licencia del motor). Elegir una fuente propia con licencia abierta (OFL) queda como decisión pendiente; ver [`assets/LICENSES.md`](assets/LICENSES.md).
