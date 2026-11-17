# Tema visual base (R4-04)

`vibeliving_theme.tres` es el `Theme` compartido de todas las interfaces de VibeLiving.
Se asigna en la propiedad **Theme** del nodo raíz `Control` de cada escena de UI. Los hijos lo heredan.

- Galería: `res://game/presentation/theme/theme_gallery.tscn` (muestra todos los controles con el tema).
- Constantes de color para código: `scripts/palette.gd` (`preload`, sin `class_name` ni autoload).

## Controles con estilo

| Tipo | Estilos |
|---|---|
| `Button` | normal, hover, pressed, disabled y focus (borde claro para la navegación con teclado) |
| `Label` | texto claro con contorno oscuro de 4 px, legible sobre el mundo 3D |
| `Panel` / `PanelContainer` | panel índigo con borde y esquinas redondeadas |
| `ProgressBar` | pista oscura y relleno de acento; las variaciones colorean cada barra |
| `LineEdit` | fondo oscuro, borde de acento al enfocar, placeholder atenuado |

**Variaciones de tipo** (`theme_type_variation`): `DopamineBar`, `SleepBar`, `StressBar`, `StressCriticalBar`, `RuminationBar`, `ScreenBackground`, `HeaderLabel` y `MutedLabel`.

## Paleta

> `# PROVISIONAL (R5: paleta final)`: valores elegidos por R4 para que sea saturada y tenga contraste. R5 los valida.

| Uso | Hex | Constante |
|---|---|---|
| Dopamina | `#FF4FA3` | `DOPAMINE` |
| Sueño | `#4F8BFF` | `SLEEP` |
| Estrés | `#FF9A1F` | `STRESS` |
| Elucubración | `#A66BFF` | `RUMINATION` |
| Estrés al 100 % y tinte de pantalla | `#FF2D2D` | `STRESS_CRITICAL` |
| Fondo de pantallas | `#1B1530` | `BACKGROUND` |
| Panel / borde | `#2A2147` / `#4A3D7A` | `PANEL` / `PANEL_BORDER` |
| Pista de barra | `#120E22` | `TRACK` |
| Texto / texto atenuado | `#F5F2FF` / `#B7AED6` | `TEXT` / `TEXT_MUTED` |
| Acento (botones, foco) | `#35D6C0` | `ACCENT` |

El estrés normal es naranja para que el rojo quede reservado al estado crítico (100 %) y al tinte de pantalla.

## Tipografía

- Tamaño base de 24 px (`default_font_size`); botones de 26 px y títulos (`HeaderLabel`) de 40 px. `# PROVISIONAL (R5: tamaño mínimo de texto)`
- **Fuente:** por ahora se usa la fuente por defecto del motor Godot (incluida en el motor, bajo la licencia del motor). Elegir una fuente propia con licencia abierta (OFL) queda como decisión pendiente; ver [`assets/LICENSES.md`](assets/LICENSES.md).
