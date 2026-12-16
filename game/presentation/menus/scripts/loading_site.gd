extends SubViewportContainer
## «Obra en construcción»: the loading screen's low-poly 3D scene (the same language
## as boot_intro.gd). Two builders stand by a little house that gains one block for
## each real loading stage that finished: the block drops into place with a small
## bounce and the builders hop. The loading screen decides how many blocks are
## built ([method set_built]); this scene only shows them.
## With reduce_motion the blocks appear in place and nobody moves.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const CREAM := Color(1.0, 0.973, 0.925)
const WALL := Color(0.639, 0.533, 0.937)
const ROOF := Color(0.957, 0.537, 0.29)
const DOOR := Color(0.239, 0.231, 0.267)
const GRASS := Color(0.435, 0.839, 0.722)
const INK := Palette.OUTLINE
const BUILDER_COLORS: Array[Color] = [Palette.BRAND_YELLOW, Color(0.184, 0.502, 0.929)]
## Height a block falls from, and how long it takes to land.
const DROP_HEIGHT := 1.8
const DROP_SECONDS := 0.32
const HOP_SECONDS := 0.36

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value:
			_snap()

var _pieces: Array[Node3D] = []
var _rest: Array[Vector3] = []
## Seconds since each piece started to fall (-1: not placed yet).
var _since: PackedFloat32Array = PackedFloat32Array()
var _builders: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _hop := 0.0
var _time := 0.0
var _built := 0
## The load is done: the blocks still missing drop together instead of in turn.
var _hurry := false


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(640, 340)
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	add_child(viewport)
	var world := Node3D.new()
	world.name = "World"
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(world)
	_build(world)


## How many blocks of the house stand (0 to piece count). New ones drop in order.
func set_built(count: int, hurry: bool = false) -> void:
	_built = clampi(count, 0, _pieces.size())
	_hurry = hurry
	if reduce_motion:
		_snap()
		return
	for i in range(_built, _pieces.size()):
		_pieces[i].visible = false
		_since[i] = -1.0


func get_built() -> int:
	return _built


func get_piece_count() -> int:
	return _pieces.size()


## Pieces visible now, landed or falling (tests).
func get_visible_pieces() -> int:
	var shown := 0
	for piece in _pieces:
		if piece.visible:
			shown += 1
	return shown


## True when every built block has landed.
func is_settled() -> bool:
	for i in _built:
		if _since[i] < DROP_SECONDS:
			return false
	return true


func _process(delta: float) -> void:
	var step := minf(delta, 1.0 / 30.0)
	if reduce_motion:
		return
	_time += step
	# One block at a time: the next waits until the one before has landed.
	for i in _pieces.size():
		if i >= _built:
			_pieces[i].visible = false
			_since[i] = -1.0
			continue
		if _since[i] < 0.0:
			if i > 0 and _since[i - 1] < DROP_SECONDS and not _hurry:
				break
			_since[i] = 0.0
			_pieces[i].visible = true
		elif _since[i] < DROP_SECONDS:
			_since[i] += step
			if _since[i] >= DROP_SECONDS:
				_hop = HOP_SECONDS
		_pieces[i].position = _rest[i] + Vector3.UP * DROP_HEIGHT * _fall(_since[i] / DROP_SECONDS)
	_hop = maxf(_hop - step, 0.0)
	var hop_height := sin(PI * (1.0 - _hop / HOP_SECONDS)) * 0.22 if _hop > 0.0 else 0.0
	for k in _builders.size():
		var builder := _builders[k]
		builder.position.y = hop_height + 0.03 * absf(sin(_time * 3.2 + k * 1.7))
		_arms[k].rotation.x = -0.9 + 0.7 * sin(_time * 7.0 + k * PI)


## 1 → 0 with a small bounce at the end (a block landing).
static func _fall(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	if t < 0.75:
		var u := t / 0.75
		return 1.0 - u * u
	var b := (t - 0.75) / 0.25
	return 0.08 * sin(PI * b)


func _snap() -> void:
	for i in _pieces.size():
		_pieces[i].visible = i < _built
		_pieces[i].position = _rest[i]
		_since[i] = DROP_SECONDS if i < _built else -1.0
	_hop = 0.0
	for k in _builders.size():
		_builders[k].position.y = 0.0
		_arms[k].rotation.x = -0.6


func _build(world: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.55, 0.85)
	environment.ambient_light_energy = 0.75
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.position = Vector3(0.0, 1.9, 5.6)
	world.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.8, 0.0))
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	key.light_color = Color(1.0, 0.95, 0.88)
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10.0, 150.0, 0.0)
	rim.light_color = Color(0.64, 0.53, 0.94)
	rim.light_energy = 0.6
	world.add_child(rim)

	var ground := CylinderMesh.new()
	ground.top_radius = 2.9
	ground.bottom_radius = 3.0
	ground.height = 0.14
	ground.radial_segments = 9
	ground.rings = 1
	world.add_child(_solid("Ground", ground, GRASS, Vector3(0.0, -0.07, 0.0)))

	var house := Node3D.new()
	house.name = "House"
	house.rotation.y = deg_to_rad(-18.0)
	world.add_child(house)
	_add_piece(house, "Floor", [_box(Vector3(1.9, 0.16, 1.5), CREAM, Vector3.ZERO)], Vector3(0.0, 0.08, 0.0))
	_add_piece(house, "Walls", [_box(Vector3(1.6, 1.0, 1.25), WALL, Vector3.ZERO)], Vector3(0.0, 0.66, 0.0))
	_add_piece(house, "Front", [
		_box(Vector3(0.36, 0.62, 0.06), DOOR, Vector3(0.0, -0.19, 0.0)),
		_box(Vector3(0.3, 0.3, 0.06), CREAM, Vector3(-0.5, 0.1, 0.0)),
		_box(Vector3(0.3, 0.3, 0.06), CREAM, Vector3(0.5, 0.1, 0.0)),
	], Vector3(0.0, 0.66, 0.64))
	var roof := PrismMesh.new()
	roof.size = Vector3(1.95, 0.72, 1.5)
	_add_piece(house, "Roof", [_solid("Mesh", roof, ROOF, Vector3.ZERO)], Vector3(0.0, 1.52, 0.0))
	_add_piece(house, "Chimney", [_box(Vector3(0.22, 0.42, 0.22), CREAM, Vector3.ZERO)], Vector3(0.45, 1.72, -0.2))

	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var builder := Node3D.new()
		builder.name = "Builder%d" % k
		world.add_child(builder)
		var stand := Node3D.new()
		stand.position = Vector3(1.85 * side, 0.0, 0.55)
		stand.rotation.y = deg_to_rad(-55.0 * side)
		builder.add_child(stand)
		var body := CylinderMesh.new()
		body.top_radius = 0.2
		body.bottom_radius = 0.27
		body.height = 0.62
		body.radial_segments = 6
		body.rings = 1
		stand.add_child(_solid("Body", body, BUILDER_COLORS[k], Vector3(0.0, 0.31, 0.0)))
		var head := SphereMesh.new()
		head.radius = 0.2
		head.height = 0.4
		head.radial_segments = 8
		head.rings = 4
		stand.add_child(_solid("Head", head, CREAM, Vector3(0.0, 0.84, 0.0)))
		var helmet := SphereMesh.new()
		helmet.radius = 0.22
		helmet.height = 0.22
		helmet.is_hemisphere = true
		helmet.radial_segments = 8
		helmet.rings = 2
		stand.add_child(_solid("Helmet", helmet, Palette.BRAND_YELLOW, Vector3(0.0, 0.9, 0.0)))
		for eye in [-1.0, 1.0]:
			stand.add_child(_box(Vector3(0.045, 0.07, 0.02), INK, Vector3(0.07 * eye, 0.86, 0.19)))
		var arm := Node3D.new()
		arm.name = "Arm"
		arm.position = Vector3(0.26 * -side, 0.5, 0.0)
		stand.add_child(arm)
		arm.add_child(_box(Vector3(0.1, 0.1, 0.42), BUILDER_COLORS[k].darkened(0.15), Vector3(0.0, 0.0, 0.2)))
		arm.add_child(_box(Vector3(0.06, 0.06, 0.26), DOOR, Vector3(0.0, 0.1, 0.42)))
		arm.add_child(_box(Vector3(0.18, 0.1, 0.1), INK, Vector3(0.0, 0.22, 0.52)))
		_builders.append(builder)
		_arms.append(arm)
	_since.resize(_pieces.size())
	_snap()


func _add_piece(parent: Node3D, piece_name: String, parts: Array, rest: Vector3) -> void:
	var piece := Node3D.new()
	piece.name = piece_name
	piece.position = rest
	parent.add_child(piece)
	for part: Node3D in parts:
		piece.add_child(part)
	_pieces.append(piece)
	_rest.append(rest)


func _box(size: Vector3, color: Color, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _solid("Box", mesh, color, at)


func _solid(node_name: String, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
