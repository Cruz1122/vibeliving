# Licencias de los recursos de `sawing/assets/`

| Recurso | Origen | Licencia |
|---|---|---|
| `fonts/jersey10_regular.ttf` (Jersey 10) | [google/fonts — ofl/jersey10](https://github.com/google/fonts/tree/main/ofl/jersey10), proyecto [scfried/soft-type-jersey](https://github.com/scfried/soft-type-jersey) | SIL Open Font License 1.1 (`fonts/OFL.txt`) |
| `bg.png`, `log_pile.png`, `log_dome.png`, `log_cut.png`, `saw.png`, `arm_left.png`, `arm_right.png`, `sawdust_pose.png`, `sawdust.png`, `loose_log.png`, `icon_log.png`, `log_half_left.png`, `log_half_right.png`, `log_crack.png`, `splinter.png` | Dibujados por código con Pillow en `../assets_src/make_sprites.py` (formas geométricas, sin recortes del mock ni de otras imágenes). Posiciones y paleta calcadas de la guía `template_480x72.png` del equipo. | Del proyecto |

| Reunión 3D del playground (`../scripts/sawing_meeting_backdrop.gd`) | Construida por código en tiempo de ejecución con primitivas de Godot (cajas, cilindros, esferas facetadas), sin modelos ni texturas externas. Misma técnica que el cuarto del menú (`menus/scripts/title_room.gd`). | Del proyecto |

Para regenerar el arte: `python game/presentation/sawing/assets_src/make_sprites.py` (requiere Pillow).

**Nota (R5-10):** el script lo escribió un asistente de IA (Claude Code) bajo dirección de R4. No se usó ningún generador de imágenes: cada PNG sale de primitivas de dibujo deterministas. Si el equipo decide que esto también cuenta como «recurso generado con IA», anotarlo aquí cuando se cierre R5-10.
