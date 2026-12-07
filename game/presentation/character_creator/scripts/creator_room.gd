extends Node3D
## The protagonist's room behind the «Crea tu personaje» preview: the same low-poly
## home as the intro's last set (cinematics/scripts/intro_stage.gd, _build_home):
## wooden floor, purple walls, the window on the neighborhood at night, the desk with
## the laptop, lamp and plant, the «Ser mi propio jefe» note, the box from the
## office, the floor lamp and the bed. The character stands in the middle (origin,
## facing +z). R3's furniture arrives by injection (build(models), ids in MODEL_IDS);
## missing pieces are primitives. Warm lamp light.

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
## Furniture the room can show from R3's models (all optional).
const MODEL_IDS: PackedStringArray = ["computer_desk", "laptop", "desk_lamp", "small_plant", "floor_lamp"]
## R3 exported these at ten times their size (as ending_stage.gd's TENTH_SCALE).
const TENTH_SCALE: PackedStringArray = ["laptop"]
const WALL := Color(0.4, 0.34, 0.52)
const WOOD := Color(0.5, 0.36, 0.26)
const LAMP := Color(1.0, 0.851, 0.541)
const CARDBOARD := Color(0.72, 0.53, 0.33)
const GRAPHITE := Color(0.259, 0.29, 0.31)
## Where the walls are: back wall at z = BACK, left wall at x = LEFT.
const BACK := -1.9
const LEFT := -2.1
const DESK_AT := Vector3(0.8, 0, -1.55)


## Builds (or rebuilds) the room with the injected furniture `models` (id -> PackedScene).
func build(models: Dictionary = {}) -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	# Floor with its planks, walls and ceiling.
	_box(Vector3(9, 0.2, 9), Vector3(0, -0.1, 0), WOOD)
	for i in 10:
		_box(Vector3(0.02, 0.012, 9), Vector3(LEFT + 0.5 + i * 0.6, 0.006, 0), WOOD.darkened(0.16))
	_box(Vector3(9, 3.0, 0.2), Vector3(0, 1.5, BACK - 0.1), WALL)
	_box(Vector3(0.2, 3.0, 9), Vector3(LEFT - 0.1, 1.5, 0), WALL.darkened(0.1))
	_box(Vector3(9, 0.2, 9), Vector3(0, 3.0, 0), WALL.darkened(0.4))
	_box(Vector3(9, 0.1, 0.03), Vector3(0, 0.05, BACK + 0.015), WALL.darkened(0.3))
	_box(Vector3(0.03, 0.1, 9), Vector3(LEFT + 0.015, 0.05, 0), WALL.darkened(0.35))
	# Window with the neighborhood at night.
	var win := Vector3(-0.75, 1.65, BACK)
	_box(Vector3(1.5, 1.2, 0.08), win + Vector3(0, 0, 0.04), Color(0.9, 0.88, 0.85))
	_glow(Vector3(1.36, 1.06, 0.02), win + Vector3(0, 0, 0.09), Color(0.12, 0.15, 0.4), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 4:
		var h := 0.25 + rng.randf() * 0.4
		var x := win.x - 0.5 + k * 0.33
		_box(Vector3(0.3, h, 0.01), Vector3(x, win.y - 0.53 + h * 0.5, BACK + 0.105), Color(0.06, 0.06, 0.14))
		if k % 2 == 1:
			_glow(Vector3(0.04, 0.05, 0.005), Vector3(x, win.y - 0.45 + h * 0.6, BACK + 0.112), LAMP, 2.0)
	_box(Vector3(0.04, 1.06, 0.03), win + Vector3(0, 0, 0.11), Color(0.9, 0.88, 0.85))
	# Desk with the laptop, lamp and plant; the note on the wall above.
	var top := 0.76
	var desk := _spawn(models, "computer_desk", DESK_AT)
	if desk != null:
		top = _bounds(desk).end.y
	else:
		_box(Vector3(1.25, 0.05, 0.67), DESK_AT + Vector3(0, 0.735, 0), Color(0.6, 0.45, 0.32))
		for dx: float in [-0.58, 0.58]:
			_box(Vector3(0.05, 0.71, 0.6), DESK_AT + Vector3(dx, 0.355, 0), Color(0.3, 0.25, 0.22))
	if _spawn(models, "laptop", DESK_AT + Vector3(0, top, 0)) == null:
		_box(Vector3(0.34, 0.02, 0.24), DESK_AT + Vector3(0, top + 0.01, 0.05), GRAPHITE)
		_box(Vector3(0.34, 0.22, 0.015), DESK_AT + Vector3(0, top + 0.12, -0.07), GRAPHITE, Vector3(-12, 0, 0))
		_glow(Vector3(0.3, 0.18, 0.004), DESK_AT + Vector3(0, top + 0.12, -0.06), Color(0.55, 0.6, 1.0), 0.8, Vector3(-12, 0, 0))
	if _spawn(models, "desk_lamp", DESK_AT + Vector3(0.48, top, -0.12), -30.0) == null:
		_cyl(0.07, 0.08, 0.02, DESK_AT + Vector3(0.48, top + 0.01, -0.12), GRAPHITE)
		_cyl(0.012, 0.012, 0.36, DESK_AT + Vector3(0.48, top + 0.18, -0.12), GRAPHITE)
		_cyl(0.04, 0.09, 0.1, DESK_AT + Vector3(0.48, top + 0.38, -0.06), Color(0.95, 0.9, 0.8))
	if _spawn(models, "small_plant", DESK_AT + Vector3(-0.47, top, -0.12)) == null:
		_cyl(0.08, 0.06, 0.12, DESK_AT + Vector3(-0.47, top + 0.06, -0.12), Color(0.75, 0.45, 0.3))
		_cyl(0.11, 0.05, 0.16, DESK_AT + Vector3(-0.47, top + 0.2, -0.12), Color(0.3, 0.55, 0.3))
	_box(Vector3(0.16, 0.16, 0.005), Vector3(DESK_AT.x + 0.3, 1.38, BACK + 0.005), Palette.BRAND_YELLOW, Vector3(0, 0, -5))
	var note := Label3D.new()
	note.text = "Ser mi\npropio jefe"
	note.font_size = 64
	note.pixel_size = 0.00045
	note.modulate = Palette.OUTLINE
	note.outline_size = 0
	note.position = Vector3(DESK_AT.x + 0.3, 1.38, BACK + 0.011)
	note.rotation_degrees = Vector3(0, 0, -5)
	add_child(note)
	# The box from the office on the floor.
	var box_at := Vector3(-1.35, 0, -0.9)
	_box(Vector3(0.5, 0.34, 0.38), box_at + Vector3(0, 0.17, 0), CARDBOARD, Vector3(0, 20, 0))
	_box(Vector3(0.2, 0.26, 0.03), box_at + Vector3(0.05, 0.42, 0.0), Color(0.36, 0.24, 0.16), Vector3(-10, 20, 0))
	_box(Vector3(0.26, 0.05, 0.2), box_at + Vector3(-0.08, 0.36, 0.05), Color(0.2, 0.42, 0.7), Vector3(0, 30, 0))
	# Floor lamp in the corner and the bed along the left wall.
	var corner := Vector3(LEFT + 0.35, 0, BACK + 0.35)
	if _spawn(models, "floor_lamp", corner) == null:
		_cyl(0.03, 0.03, 1.6, corner + Vector3(0, 0.8, 0), GRAPHITE)
		_cyl(0.12, 0.2, 0.25, corner + Vector3(0, 1.65, 0), Color(0.95, 0.9, 0.8))
	var bed := Vector3(LEFT + 0.75, 0, 1.0)
	_box(Vector3(1.4, 0.3, 2.1), bed + Vector3(0, 0.15, 0), Color(0.35, 0.28, 0.24))
	_box(Vector3(1.36, 0.18, 2.0), bed + Vector3(0, 0.39, 0), Color(0.88, 0.88, 0.92))
	_box(Vector3(1.38, 0.08, 1.3), bed + Vector3(0, 0.5, 0.35), Color(0.32, 0.45, 0.7))
	_box(Vector3(0.6, 0.12, 0.35), bed + Vector3(0, 0.54, -0.75), Color(0.95, 0.95, 0.98))
	# Warm light: the floor lamp, the desk lamp and a soft fill from the room.
	_light(corner + Vector3(0.2, 1.5, 0.2), LAMP, 1.6, 4.5)
	_light(DESK_AT + Vector3(0.4, top + 0.5, 0.15), LAMP, 1.4, 3.0)
	_light(Vector3(1.6, 2.4, 1.8), Color(1.0, 0.86, 0.7), 1.0, 6.0)


func _spawn(models: Dictionary, id: String, pos: Vector3, rot_y: float = 0.0, ground: bool = true) -> Node3D:
	var scene := models.get(id) as PackedScene
	if scene == null:
		return null
	var holder := Node3D.new()
	holder.name = id.to_pascal_case()
	holder.position = pos
	holder.rotation_degrees.y = rot_y
	add_child(holder)
	var model := scene.instantiate() as Node3D
	if TENTH_SCALE.has(id):
		model.scale = Vector3.ONE * 0.1
	holder.add_child(model)
	if ground:
		model.position.y -= _bounds(model).position.y - pos.y
	return holder


## Box of the meshes under `node`, in the room's space.
func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mesh
		while n != null and n != self:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var box := xf * mesh.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _box(size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _put(mesh, pos, rot_deg, _mat(color))


func _cyl(top: float, bottom: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	return _put(mesh, pos, Vector3.ZERO, _mat(color))


func _glow(size: Vector3, pos: Vector3, color: Color, energy: float, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := _mat(color)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return _put(mesh, pos, rot_deg, mat)


func _put(mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_deg
	node.material_override = mat
	add_child(node)
	return node


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat


func _light(pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	return light
