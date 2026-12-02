# Modelos sustitutos de R3 (solo playgrounds y demos)

Copias en `.glb` de los modelos de R3 (`@juanDiegoR63`), convertidas desde sus `.blend` para que las escenas animadas de R4 (secuencia final y sala de El Aserrador) se vean como el juego real. **No son la fuente**: la fuente son los `.blend` de `game/world/` (PR #103 y #234).

## Reglas

- Las vistas de `presentation/` **no cargan esta carpeta por su cuenta**. Reciben los modelos por inyección: un método público que acepta `PackedScene` por id de modelo y, si falta alguno, usa una figura de primitivas. Solo los playgrounds y las pruebas de R4 cargan desde aquí.
- En el juego, **R1 inyecta los modelos reales de R3** desde `game/world/` con el mismo método. El validador prohíbe que `presentation` cargue `res://game/world/`.
- Cuando R3 actualice un modelo, se vuelve a convertir con los scripts de `r4-kit` (Blender 5.3, por consola). No se edita a mano.

## Origen

| Carpeta | Origen | Notas |
|---|---|---|
| `characters/` | `ready_to_animate/animated_modular_{male,female}.blend` (V3, PR #103) | Esqueleto `Rig_Humano` de 20 huesos (pelvis, spine, chest, neck, head, clavicle/upper_arm/forearm/hand .L/.R, thigh/shin/foot .L/.R). Animaciones **Caminar** (1-24), **Reposo** (1-24) y **Sentarse** (1-18 transición, 18-36 sentado). Prendas elegidas con los selectores del rig; el tono de piel va fijado en el material. Los maniquíes nuevos de la PR #234 aún no tienen esqueleto |
| `environment/`, `furniture/`, `decor/`, `stores/`, `products/` | `.blend` de la carpeta `world` de R3 (la versión más nueva, la de la PR #234) | Exportados tal cual, sin cámaras ni luces |
| `products/waste_station.glb` | `world/products/technology/consoles/waste_station.blend` (R3), con `export_prop.py` de `r4-kit/modelos` (Blender 5.3, 2/12) | Consola taco de carcasa blanca: 107 mallas, 5.624 triángulos. Escala real pero alta: 2,44 × 5,35 × 2,18, con el origen 0,6 por encima de la base. La pantalla de la WasteStation (#188) la ajusta a su soporte sola |

## Reparto de personajes

| Archivo | Papel | Ropa |
|---|---|---|
| `protagonist.glb` | Protagonista | Buzo con capucha, jean azul, pelo rizado, lentes |
| `anchor.glb` | Presentador del noticiero | Chaqueta, pantalón formal gris |
| `exec_m1.glb`, `exec_m2.glb`, `exec_f1.glb`, `exec_f2.glb` | Accionistas de la sala de juntas | Esmoquin, camisa formal, blusa con falda o jean |
| `employee_m1.glb`, `employee_m2.glb`, `employee_f1.glb`, `employee_f2.glb` | Empleados del daily y de la oficina | Camiseta, suéter, cargo, chino, falda |
| `customer_f.glb` | Clienta del D2 | Blusa, chino |

## Escala y origen (medidos en Godot)

- Personajes de 1,76 a 1,87 m, con los pies en y = 0, mirando a +Z.
- Muebles, edificios, teléfonos y vapers están a escala real.
- **Portátiles, monitores, `potato_chips` y `speedmin` están modelados a escala ×10**: usar `scale = 0.1`.
- Varios muebles tienen el origen en el centro de su caja, no en el suelo (`computer_desk`, `office_chair`, `oval_conference_table`, `coffee_table`, `display_table`, `cash_register`, `display_case`): súbelos la mitad de su alto.

Solo se convirtió lo que usan la secuencia final, la sala de El Aserrador y las ranuras del HUD (12 MB). Quedan fuera el mapa, las casas, el baño, las camas, los sofás, los pósteres (sus texturas pesan 2-4 MB cada una) y los niveles altos de portátil, teléfono y vapeador. `saltman_vs_husk_poster` no se usa porque parodia a personas reales.
