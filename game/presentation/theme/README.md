# Tema visual base (R4-04)

`vibeliving_theme.tres` es el `Theme` compartido de todas las interfaces de VibeLiving.
Se asigna en la propiedad **Theme** del nodo raíz `Control` de cada escena de UI. Los hijos lo heredan.

- Galería: `res://game/presentation/theme/theme_gallery.tscn` (muestra todos los controles con el tema).
- Constantes de color para código: `scripts/palette.gd` (`preload`, sin `class_name` ni autoload).

## Controles con estilo

| Tipo | Estilos |
|---|---|
| `Button` | verde con contorno oscuro y texto blanco en negrita; el foco se marca con un borde amarillo |
| `Label` | texto blanco; `BoldLabel` para negrita |
| `Panel` / `PanelContainer` | panel carbón semitransparente; `HudRow` para las píldoras del HUD |
| `ProgressBar` | pista oscura y relleno de acento; las variaciones colorean cada barra |
| `LineEdit` | fondo oscuro, borde de acento al enfocar, placeholder atenuado |

**Variaciones de tipo** (`theme_type_variation`): `DopamineBar`, `SleepBar`, `StressBar`, `StressCriticalBar`, `RuminationBar`, `ScreenBackground`, `HudRow`, `BoldLabel`, `HeaderLabel`, `BrandLabel` y `MutedLabel`.

## Paleta

> Tomada a ojo de los mockups del GCD (HUD, pantalla de título, «Torre de control»). `# PROVISIONAL (R5: paleta final)`

| Uso | Hex | Constante |
|---|---|---|
| Dopamina (ícono) / barra arcoíris | `#FF6FAE` / `#E040FB → #7C4DFF → #40C4FF → #69F0AE → #FFEB3B → #FF9800 → #FF526A` | `DOPAMINE` / `DOPAMINE_GRADIENT` |
| Sueño | `#2F80ED` | `SLEEP` |
| Estrés | `#F5A20A` | `STRESS` |
| Elucubración | `#A259F7` | `RUMINATION` |
| Estrés al 100 % y tinte de pantalla | `#F03A3A` | `STRESS_CRITICAL` |
| Panel del HUD (85 % de opacidad) / pista / borde de barra | `#1B1B24` / `#15151C` / `#C9C9D3` | `HUD_PANEL` / `TRACK` / `BAR_BORDER` |
| Fondo de pantallas (cuarto morado) | `#2E2340` | `BACKGROUND` |
| Botón verde («Haz click para comenzar») | `#4CC35A` | `BUTTON` |
| Amarillo de marca («Living», logo ACME) | `#FFC629` | `BRAND_YELLOW` |
| Degradado «Torre de control» | `#D63AF9 → #22D3EE` | `CONTROL_TOWER_START/END` |
| Texto / atenuado / contorno | `#FFFFFF` / `#CAC3D9` / `#1F192A` | `TEXT` / `TEXT_MUTED` / `OUTLINE` |

## Tipografía

- Tamaño base de 24 px (`default_font_size`); botones de 26 px y títulos (`HeaderLabel`) de 40 px. `# PROVISIONAL (R5: tamaño mínimo de texto)`
- **Fuente:** por ahora se usa la fuente por defecto del motor Godot (incluida en el motor, bajo la licencia del motor). Elegir una fuente propia con licencia abierta (OFL) queda como decisión pendiente; ver [`assets/LICENSES.md`](assets/LICENSES.md).
