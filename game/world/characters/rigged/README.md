# Personajes modulares con esqueleto para Godot

`rigged_male.glb` (4,3 MB) y `rigged_female.glb` (2,9 MB) son el personaje modular de R3 **con su esqueleto**, listo para Godot: un solo archivo por sexo con **todas** las prendas. Los usan las cinemáticas (introducción, cuento del aserrador, secuencia final) a través de `game/app/session/cinematic_models.gd` (ids `rig_male` y `rig_female`). Pesan menos de 10 MiB, así que no van por LFS (ADR 0004).

## Origen

`ready_to_animate/animated_modular_{male,female}.blend` (V3, PR #103), que se borraron del repositorio el 1/12: se sacan de la confirmación `11e587a^` (`git show 11e587a^:<ruta>`). Los zapatos salen de `clothing_low_poly/<men|women>/footwear/sneakers.blend` y `tuxedo/dress_shoes.blend`.

## Volver a exportar (Blender 5.3, por consola)

```
blender -b animated_modular_male.blend --python game/world/characters/rigged/export_rigged_character.py -- game/world/characters/rigged/rigged_male.glb
blender -b animated_modular_female.blend --python game/world/characters/rigged/export_rigged_character.py -- game/world/characters/rigged/rigged_female.glb
```

Un segundo argumento opcional fija el lado mayor de las texturas (1024 por defecto; 0 deja el original). El `.blend` nunca se guarda. Después de exportar, copia los dos `.glb` a `game/presentation/_models/characters/` (los sustitutos del playground y las pruebas).

## Contenido

- Esqueleto `Rig_Humano/Skeleton3D` de 20 huesos (pelvis, spine, chest, neck, head, clavicle/upper_arm/forearm/hand .L/.R, thigh/shin/foot .L/.R), mirando a +Z, pies en y = 0.
- Animaciones `Caminar` (1,04 s, bucle), `Reposo` y `Sentarse` (1,5 s; sentado de 0,75 s a 1,5 s), a 24 fps.
- Una malla por valor de cada selector, llamada `<selector>_<valor>`:

| Malla | Hombre | Mujer | Selector del `.blend` |
|---|---|---|---|
| `top_N` | 1–8 | 1–2 | Superior |
| `bottom_N` | 1–8 | 1–8 pantalones, 9–10 faldas | Inferior |
| `hair_N` | 1–4 | 1–2 | Peinado (los que trae la V3) |
| `glasses_N` | 1–3 | 1–3 | Lentes |
| `shoes_N` | 1 tenis, 2 zapatos de vestir | igual | (nuevo: el rig no traía zapatos) |

- La piel partida según las máscaras del cuerpo: `skin`, `skin_shirt`, `skin_shirt_sleeve`, `skin_pants`, `skin_pants_skirt`, `…_shoes`. **Una parte se ve si ninguna de sus máscaras está activa**: `shirt` = top > 0; `sleeve` = hombre top 3–7, mujer top 2; `pants` = bottom 1–8; `skirt` = bottom > 8; `shoes` = shoes > 0.
- El tono de piel (driver de 5 tonos) no se puede exportar: el material trae el tono 3 y Godot pone uno de los 5 tonos lineales del `.blend` (`SKIN_TONES` en `ending_stage.gd`, pasados a sRGB).

## Cómo vestirlo en Godot

Mostrar solo una malla de cada selector (`top_4`, `bottom_1`, …), ocultar las demás, y mostrar las partes `skin*` cuyas máscaras no estén activas. Lo hace `_dress()` en `game/presentation/cinematics/scripts/ending_stage.gd` a partir de un atuendo `{"sex", "top", "bottom", "hair", "glasses", "shoes", "skin"}`.
