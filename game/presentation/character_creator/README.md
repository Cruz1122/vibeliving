# Crea tu personaje (`character_creator/`)

Pantalla antes de una partida nueva: el jugador elige **sexo** (Hombre / Mujer) y **peinado** del protagonista; la ropa es la de siempre de cada sexo y el tono de piel queda en el de la introducción. Una vista previa 3D low poly gira despacio con el personaje con esqueleto de R3 (`rigged_male.glb` / `rigged_female.glb`, animación `Reposo`), vestido con el **mismo** código que las cinemáticas (`../cinematics/scripts/rig_outfit.gd`).

| Archivo | Uso |
|---|---|
| `character_creator.tscn` | **Pública.** `Control` a pantalla completa con el tema compartido. |
| `character_creator_playground.tscn` | Prueba aislada con los rigs sustitutos de `_models/characters/` y un registro de las señales. |
| `scripts/character_creator.gd` | Script de la pantalla. |
| `tests/test_character_creator.gd` | Pruebas headless. |

Abrir: `"$GODOT_PATH" --path . res://game/presentation/character_creator/character_creator_playground.tscn`
Pruebas: `"$GODOT_PATH" --headless --path . -s res://game/presentation/character_creator/tests/test_character_creator.gd`

## API pública

| Tipo | Firma | Cuándo |
|---|---|---|
| Señal | `look_confirmed(look: Dictionary)` | «Empezar». `look` tiene las claves de atuendo de las cinemáticas: `sex`, `top`, `bottom`, `hair`, `glasses`, `shoes`, `skin` y, en la mujer, `top_color`. R1 lo guarda y lo pasa a `set_protagonist_look()` de la introducción y el final. |
| Señal | `back_requested()` | «Atrás» o `ui_cancel`. |
| Método | `set_model_library(models: Dictionary)` / `set_character_models(male, female)` | Inyección de los rigs (`rig_male`, `rig_female`), como en las cinemáticas. Sin ellos la vista previa es una figura de bloques. |
| Método | `get_model_ids() -> PackedStringArray` | `["rig_male", "rig_female"]`. |
| Métodos | `select_sex(sex)`, `select_hair(value)`, `step_hair(±1)`, `set_look(look)`, `confirm()`, `set_reduce_motion(enabled)` | Cambiar el sexo vuelve a la ropa y el peinado por defecto de ese sexo. `set_look` solo toma sexo y peinado. |
| Consultas | `get_look()`, `get_hair_options()`, `get_hair_name()`, `get_preview()`, `get_focus_chain()` | Para pruebas. |

## Opciones

- **Hombre** (`RigOutfit.DEFAULT_LOOKS["male"]`, el de la introducción): buzo con capucha `top 4`, jean `bottom 1`, lentes `glasses 1`, tenis `shoes 1`, piel 3. Peinados: 1 «Corto», 2 «Copete», 3 «Puntas rubias», 4 «Rizado» (por defecto).
- **Mujer**: el rig femenino no tiene buzo; la ropa que se le parece es la blusa de manga larga `top 2` teñida del morado del buzo (`top_color`), jean `bottom 1`, lentes 1, tenis 1, piel 3. Peinados: 1 «Melena», 2 «Largo» (por defecto).

Los nombres viven en `RigOutfit.HAIR_NAMES`; con un rig inyectado solo se ofrecen los peinados que el modelo trae.

## Foco y entrada

**Escenario**: la vista previa muestra al personaje de pie en su cuarto (`scripts/creator_room.gd`, el mismo hogar low poly del último plano de la introducción: piso de madera, paredes moradas, ventana al barrio de noche, escritorio con portátil, lámpara y planta, la nota «Ser mi propio jefe», la caja de la oficina, lámpara de pie y cama), con luz cálida de lámparas y cámara a tres cuartos. Los muebles de R3 llegan por inyección con los demás modelos (`get_model_ids()` incluye `CreatorRoom.MODEL_IDS`); sin ellos se usan primitivas. El subtítulo cambia con el sexo (buzo / blusa).

**Cara**: el look lleva `face` = `{brows, eyes, mouth}` (por defecto `RigOutfit.DEFAULT_FACE` = cejas «neutral», ojos «punto», boca «sonrisa»). `RigOutfit.put_face()` (llamado desde `dress()`) cuelga piezas 3D negras (#1F192A) de un `BoneAttachment3D` «Face» en el hueso `head`: se ubican por rig desde la punta de la nariz y se proyectan sobre la superficie de la cabeza; con lentes, los ojos van al centro de los cristales y las cejas sobre el marco. Para añadir piezas: un id en `FACE_PIECES` y su caso en `_face_piece()`.

Orden de foco: Hombre → Mujer → `<` → `>` → Atrás → Empezar (vecinos arriba/abajo/izquierda/derecha por filas). Al abrirse, el foco va al sexo elegido. Un solo estilo de foco: el anillo del tema (los botones no lo sobrescriben). El sexo elegido y «Empezar» usan el verde del tema; lo demás, el gris morado `PANEL_BORDER`. `turn_speed` (18 °/s) es `# PROVISIONAL (R5)`; con `reduce_motion` la vista previa no gira.

## Composición (R1)

`game/app/session/session_flow.gd` la monta en «Nueva partida», después de la transición del título y antes de la introducción, con los rigs reales de `cinematic_models.gd`. Al confirmar guarda el atuendo en `run_milestones.gd` (`protagonist_look`, opcional en partidas viejas) y llama a `set_protagonist_look()` en la introducción y el final al montarlos. «Atrás» recarga la escena principal (vuelve al título; aún no se guardó nada de la partida nueva). «Continuar» nunca la muestra.

## Diseño de la pantalla

- **Vista previa a pantalla completa:** el personaje está en su cuarto. La cámara está a tres cuartos y desplazada (`CAMERA_SHIFT`) para que quede a la derecha del panel.
- **Panel lateral de cristal** con las secciones Sexo (casillas con icono), Peinado (flechas, nombre y puntos de opción) y Ropa (solo informativa), y al pie las teclas de ayuda.
- **Ayudas de teclas:** son de mando o de teclado según haya un mando conectado, y se actualizan al conectarlo o desconectarlo.
- **Botones** «Atrás» y «Empezar», grandes, abajo a la derecha.
- **Giro manual:** se arrastra con el ratón o se usa el stick derecho. El giro automático espera `HAND_PAUSE` segundos tras girar a mano.
