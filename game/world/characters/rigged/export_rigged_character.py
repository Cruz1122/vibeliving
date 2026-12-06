"""Re-exports R3's rigged modular character (Rig_Humano V3) to ONE .glb per sex.

Usage (Blender 5.3, from the repository root):
    blender -b animated_modular_male.blend --python game/world/characters/rigged/export_rigged_character.py -- game/world/characters/rigged/rigged_male.glb
    blender -b animated_modular_female.blend --python game/world/characters/rigged/export_rigged_character.py -- game/world/characters/rigged/rigged_female.glb
Optional 2nd argument: longest texture side in pixels (default 1024; 0 keeps the original 2048).

Source: R3's ready_to_animate/animated_modular_{male,female}.blend (V3), deleted from the
repository on 1/12; take them from commit 11e587a^ (git show 11e587a^:<path>).

What it does (the .blend itself is never saved):
- Every outfit option is kept, but merged into one mesh per selector value and named
  `<selector>_<value>`: top_N (Superior), bottom_N (Inferior; 9-10 are the female skirts),
  hair_N (Peinado), glasses_N (Lentes: frame, lenses, bridge and temples together).
- The rig has no shoes: R3's footwear pieces (clothing_low_poly/<men|women>/footwear/sneakers.blend
  and tuxedo/dress_shoes.blend, unrigged) are appended as shoes_1 (sneakers) and shoes_2 (dress
  shoes), lengthened 20 % so the toes stay inside, and bound 100 % to foot.L / foot.R.
  The selector drivers (`opcion != N`) are dropped; Godot shows one of each.
- The body's MASK modifiers (skin covered by shirt / long sleeves / trousers / skirt) are
  replaced by splitting the body into parts named after the masks that hide them:
  `skin` (never hidden), `skin_shirt`, `skin_shirt_sleeve`, `skin_pants`, `skin_pants_skirt`...
  A part is visible when none of its masks is active, exactly like the modifiers:
  shirt = top > 0; sleeve = male top 3..7 / female top 2; pants = bottom 1..8; skirt = bottom > 8;
  plus `shoes` (faces of the feet below the shoe collar) = shoes > 0.
- The skin colour driver (Object Info colour, 5 tones) cannot be exported: the material keeps
  tone 3 and Godot overrides the albedo with one of the 5 tones (README).
- Actions Caminar, Reposo and Sentarse are exported as animations (24 fps); the
  `.00N` duplicates are dropped. Cameras and lights are removed.
"""
import sys
from pathlib import Path

import bmesh
import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
TEX_MAX = int(argv[1]) if len(argv) > 1 else 1024

SELECTORS = {"Superior": "top", "Inferior": "bottom", "Peinado": "hair", "Lentes": "glasses"}
MASKS = {
    "Piel cubierta por camisa": "shirt",
    "Piel cubierta por manga larga": "sleeve",
    "Piel cubierta por pantalón": "pants",
    "Piel cubierta por falda": "skirt",
}
MASK_ORDER = ["shirt", "sleeve", "pants", "skirt", "shoes"]
SHOE_TOP = 0.135  # body faces entirely under this height are inside the shoes
CHARACTERS = Path(__file__).resolve().parents[1]
TONE_3 = (0.4, 0.225, 0.125)  # linear RGB of 'Tono de piel' 3 (from the driver expressions)

rig = bpy.data.objects["Rig_Humano"]
body = next(o for o in bpy.data.objects if o.type == "MESH" and "Cambiar tono" in o.name)

for ob in list(bpy.data.objects):
    if ob.type in {"CAMERA", "LIGHT"}:
        bpy.data.objects.remove(ob, do_unlink=True)

# --- Outfit pieces: group by selector value through their visibility drivers ----------
groups = {}
for ob in bpy.data.objects:
    if ob.type != "MESH" or ob == body or not ob.animation_data:
        continue
    for drv in ob.animation_data.drivers:
        if drv.data_path != "hide_render":
            continue
        prop = drv.driver.variables[0].targets[0].data_path.strip('[]"')
        value = int(drv.driver.expression.split("!=")[1])
        groups.setdefault(f"{SELECTORS[prop]}_{value}", []).append(ob)
        break

for ob in bpy.data.objects:
    if ob.animation_data:
        for drv in list(ob.animation_data.drivers):
            ob.animation_data.drivers.remove(drv)
    ob.hide_viewport = False
    ob.hide_render = False
    ob.hide_set(False)

for name, obs in sorted(groups.items()):
    if len(obs) > 1:
        with bpy.context.temp_override(active_object=obs[0], object=obs[0],
                                       selected_objects=obs, selected_editable_objects=obs):
            bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
print("OUTFITS", sorted(groups))

# --- Shoes: R3's unrigged footwear, bound to the feet --------------------------------
folder = "men" if "masculino" in body.name else "women"
for value, rel in ((1, f"clothing_low_poly/{folder}/footwear/sneakers.blend"), (2, f"clothing_low_poly/{folder}/tuxedo/dress_shoes.blend")):
    with bpy.data.libraries.load(str(CHARACTERS / rel)) as (src, dst):
        dst.objects = [n for n in src.objects]
    shoe = next(o for o in dst.objects if o is not None and o.type == "MESH")
    for col in body.users_collection:
        col.objects.link(shoe)
    shoe.data = shoe.data.copy()
    shoe.data.transform(shoe.matrix_world)
    shoe.matrix_world.identity()
    for v in shoe.data.vertices:  # lengthen toward the toes (-y) from the heel
        v.co.y = 0.071 + (v.co.y - 0.071) * 1.2
        v.co.z *= 1.05
    shoe.parent = rig
    left = shoe.vertex_groups.new(name="foot.L")
    right = shoe.vertex_groups.new(name="foot.R")
    left.add([v.index for v in shoe.data.vertices if v.co.x >= 0.0], 1.0, "REPLACE")
    right.add([v.index for v in shoe.data.vertices if v.co.x < 0.0], 1.0, "REPLACE")
    mod = shoe.modifiers.new("Esqueleto compartido", "ARMATURE")
    mod.object = rig
    shoe.name = f"shoes_{value}"
    shoe.data.name = shoe.name
print("SHOES", [o.name for o in bpy.data.objects if o.name.startswith("shoes_")])

# --- Body: one part per combination of masks that would hide its faces ----------------
mesh = body.data
mask_of_group = {body.vertex_groups[n].index: key for n, key in MASKS.items() if n in body.vertex_groups}
vert_masks = []
for v in mesh.vertices:
    vert_masks.append(frozenset(mask_of_group[g.group] for g in v.groups if g.group in mask_of_group and g.weight > 0.0))
face_combo = []
for poly in mesh.polygons:
    combo = frozenset()
    for vi in poly.vertices:
        combo |= vert_masks[vi]
    if all((body.matrix_world @ mesh.vertices[vi].co).z < SHOE_TOP for vi in poly.vertices):
        combo |= {"shoes"}
    face_combo.append(combo)

mat = body.active_material
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
for link in list(mat.node_tree.links):
    if link.from_node.type == "OBJECT_INFO":
        mat.node_tree.links.remove(link)
bsdf.inputs["Base Color"].default_value = (*TONE_3, 1.0)
mat.name = "skin"

parts = []
for combo in sorted(set(face_combo), key=lambda c: [k in c for k in MASK_ORDER]):
    part = body.copy()
    part.data = mesh.copy()
    for col in body.users_collection:
        col.objects.link(part)
    for mod in list(part.modifiers):
        if mod.type == "MASK":
            part.modifiers.remove(mod)
    bm = bmesh.new()
    bm.from_mesh(part.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if face_combo[f.index] != combo], context="FACES")
    bm.to_mesh(part.data)
    bm.free()
    name = "skin" + "".join("_" + k for k in MASK_ORDER if k in combo)
    part.name = name
    part.data.name = name
    for key in list(part.keys()):
        del part[key]
    parts.append((name, len(part.data.polygons)))
bpy.data.objects.remove(body, do_unlink=True)
print("SKIN_PARTS", parts)

# --- Textures: downscale the 2048x1024 prints (low-poly look, smaller file) -----------
for img in bpy.data.images:
    w, h = img.size
    if TEX_MAX > 0 and max(w, h) > TEX_MAX:
        k = TEX_MAX / max(w, h)
        img.scale(int(w * k), int(h * k))

# --- Actions --------------------------------------------------------------------------
rig.animation_data.action = None
for action in list(bpy.data.actions):
    if "." in action.name:
        bpy.data.actions.remove(action)
rig.animation_data.action = bpy.data.actions["Reposo"]
for key in list(rig.keys()):
    del rig[key]
print("ACTIONS", sorted(a.name for a in bpy.data.actions))
print("MESHES", sorted(o.name for o in bpy.data.objects if o.type == "MESH"))

bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format="GLB",
    export_apply=False,
    export_skins=True,
    export_animations=True,
    export_animation_mode="ACTIONS",
    export_force_sampling=True,
    export_yup=True,
    export_extras=False,
)
print("EXPORTED", OUT)
