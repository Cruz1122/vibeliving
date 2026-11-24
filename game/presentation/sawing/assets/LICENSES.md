# Licencias de los recursos de `sawing/assets/`

| Recurso | Origen | Licencia |
|---|---|---|
| `fonts/pixelify_sans_variable.ttf` (Pixelify Sans, variable `wght` 400-700) | [google/fonts — ofl/pixelifysans](https://github.com/google/fonts/tree/main/ofl/pixelifysans), proyecto [eifetx/Pixelify-Sans](https://github.com/eifetx/Pixelify-Sans) | SIL Open Font License 1.1 (`fonts/OFL.txt`) |
| `fonts/pixelify_sans_bold.tres` | Variación de Pixelify Sans con `wght = 700` (hecha aquí) | Igual que la fuente |
| `bg.png`, `log_pile.png`, `log_dome.png`, `log_cut.png`, `saw.png`, `arm_left.png`, `arm_right.png`, `sawdust_pose.png`, `sawdust.png`, `loose_log.png`, `icon_log.png` | Dibujados por código con Pillow en `../assets_src/make_sprites.py` (formas geométricas, sin recortes del mock ni de otras imágenes). Posiciones y paleta calcadas de la guía `template_480x72.png` del equipo. | Del proyecto |

Para regenerar el arte: `python game/presentation/sawing/assets_src/make_sprites.py` (requiere Pillow).

**Nota (R5-10):** el script lo escribió un asistente de IA (Claude Code) bajo dirección de R4. No se usó ningún generador de imágenes: cada PNG sale de primitivas de dibujo deterministas. Si el equipo decide que esto también cuenta como «recurso generado con IA», anotarlo aquí cuando se cierre R5-10.
