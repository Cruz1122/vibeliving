# Licencias de los recursos de `menus/`

| Recurso | Origen | Licencia |
|---|---|---|
| `fonts/fredoka_variable.ttf` (Fredoka, variable `wght` 300-700, `wdth` 75-125) | [google/fonts — ofl/fredoka](https://github.com/google/fonts/tree/main/ofl/fredoka) | SIL Open Font License 1.1 (`fonts/OFL.txt`) |
| `fonts/fredoka_bold.tres` | Variación de Fredoka con `wght = 700` (hecha aquí). Desde #178 la fuente es la de **todo** el tema (`theme/vibeliving_theme.tres`, pesos 500 y 700) | Igual que la fuente |
| `vibeliving_logo.png` (1600x780, fondo transparente) | Propio del proyecto, generado del logo del menú: las cuatro fichas (`scripts/title_icon.gd`) y «VibeLiving» (`scripts/title_logo.gd`) quietos, renderizados con `tools/render_logo_png.gd` (#178) | Del proyecto |
| `app_icon.ico` (16-256 px), `app_icon.png` (256 px) | Propio del proyecto: un pulpo con gafas redibujado con formas gruesas (de 16 a 48 px) y, desde 64 px, ese pulpo delante de tres fichas de `vibeliving_logo.png` en abanico; generado con `tools/packaging/make_app_icon.py` | Del proyecto |
| `boot_splash.png` (1920x1080) | Propio del proyecto: `vibeliving_logo.png` sobre el morado de los menús, generado con `tools/packaging/make_boot_splash.py` | Del proyecto |
| `shaders/title_vignette.gdshader`, `shaders/button_shine.gdshader`, `shaders/logo_shine.gdshader` | Escritos para este proyecto | Del proyecto |
| `styles/menu_panel.tres` | Escrito para este proyecto (marco de los paneles de menú) | Del proyecto |
| Cuarto 3D del título (`scripts/title_room.gd`) | Generado por código con primitivas de Godot (sin modelos externos) | Del proyecto |
| Fichas del logo (`scripts/title_icon.gd`) | Dibujadas por código; íconos genéricos de parodia | Del proyecto |

Si más adelante se cambia el cuarto por modelos externos (Kenney, Quaternius, generadores de IA, Unity Asset Store), anotar aquí el origen y la licencia **antes** de commitear. Los assets de la Unity Asset Store y los generados con IA necesitan revisión de licencia (decisión abierta de R5).
