extends RefCounted
## Targeted separations for imported models whose parts share a plane.
##
## The .glb files under playtest_assets/ are exported copies of R3's .blend
## sources; re-exporting needs Blender, which is not part of this toolchain.
## Until the sources are fixed, the offending parts are moved or shrunk at load:
## 0.1-2 mm is enough for the depth buffer at the play distances and invisible on
## screen. Each entry is a node name (or a prefix) and one operation.
##
## - `position`: move the whole node in model space (stacked surfaces).
## - `scale`: shrink the node around its own AABB centre (flush frames/openings),
##   so both opposite faces leave the neighbour's plane.

const SHRINK := Vector3(0.999, 0.999, 1.0)

const FIXES := {
	&"d2": [
		{"node": "Marcos", "scale": SHRINK},
		{"prefix": "Entrada principal · Perfil horizontal", "scale": SHRINK},
	],
	&"ntronix": [
		{"node": "Marcos.001", "scale": SHRINK},
		{"prefix": "Entrada principal · Perfil horizontal", "scale": SHRINK},
	],
	&"single_story_house": [
		{"node": "Marcos.001", "scale": SHRINK},
		{"prefix": "Puerta de entrada · Marco horizontal", "scale": SHRINK},
	],
	&"two_story_house": [
		{"node": "Marcos", "scale": SHRINK},
		{"prefix": "Puerta de entrada · Marco horizontal", "scale": SHRINK},
		{"prefix": "Puerta del balcón · Perfil horizontal", "scale": SHRINK},
		{"node": "Barandas del balcón", "scale": SHRINK},
	],
	&"three_story_luxury_building": [
		{"node": "Montantes bronce", "scale": SHRINK},
		{"prefix": "Entrada del edificio · Marco horizontal", "scale": SHRINK},
	],
	&"prefab_bathroom": [
		{"node": "floor_pan", "position": Vector3(0.0, -0.002, 0.0)},
	],
	&"display_case": [
		{"node": "Cubierta cristal", "position": Vector3(0.0, 0.0005, 0.0)},
	],
	&"stocked_shelf_d2": [
		{"node": "Etiquetas decorativas", "position": Vector3(0.0, 0.0, 0.0005)},
		{"prefix": "Precios impresos", "position": Vector3(0.0, 0.0, 0.0005)},
	],
	&"double_sided_gondola_shelf_d2": [
		{"node": "Etiquetas decorativas", "position": Vector3(0.0, 0.0, 0.0005)},
		{"prefix": "Precios impresos", "position": Vector3(0.0, 0.0, 0.0005)},
	],
	&"empty_shelf_d2": [
		{"prefix": "Precios impresos", "position": Vector3(0.0, 0.0, 0.0005)},
	],
	# Held phones: the separate screen mesh sat on the body's screen-off plane.
	&"phone_tier1": [{"node": "phone_screen", "position": Vector3(0.0, 0.0, 0.0003)}],
	&"phone_tier2": [{"node": "phone_screen", "position": Vector3(0.0, 0.0, 0.0003)}],
	&"phone_tier3": [{"node": "phone_screen", "position": Vector3(0.0, 0.0, 0.0003)}],
}


## Applies the fixes for [param asset] to an instantiated model. Unknown assets
## and missing nodes are ignored, so a re-export that renames a part only loses
## that one nudge instead of breaking the scene.
static func apply(model: Node3D, asset: StringName) -> void:
	if not is_instance_valid(model) or not FIXES.has(asset):
		return
	for fix: Dictionary in FIXES[asset]:
		for target: Node3D in _targets(model, fix):
			_fix(target, fix)


static func _targets(model: Node3D, fix: Dictionary) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if fix.has("prefix"):
		for node: Node in model.find_children(String(fix["prefix"]) + "*", "Node3D", true, false):
			found.append(node as Node3D)
	elif fix.has("node"):
		var node := model.find_child(String(fix["node"]), true, false) as Node3D
		if node != null:
			found.append(node)
	return found


static func _fix(node: Node3D, fix: Dictionary) -> void:
	if fix.has("position"):
		var offset: Vector3 = fix["position"]
		node.position += offset
	if fix.has("scale"):
		var shrink: Vector3 = fix["scale"]
		var center := _local_center(node)
		var old := node.transform
		node.transform = Transform3D(old.basis * Basis.from_scale(shrink),
			old.origin + old.basis * ((Vector3.ONE - shrink) * center))


## Centre of the node's meshes in its own space, so scaling a frame shrinks it
## around itself instead of around the model origin.
static func _local_center(node: Node3D) -> Vector3:
	var box := AABB()
	if node is MeshInstance3D:
		var own := node as MeshInstance3D
		if own.mesh != null:
			box = own.get_aabb()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var piece: AABB = node.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = box.merge(piece) if box.has_volume() else piece
	return box.get_center() if box.has_volume() else Vector3.ZERO
