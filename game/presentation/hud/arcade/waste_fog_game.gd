extends Node3D
## Paso de Niebla: guide the woman and the child through the fog to the lamp.
## Five levels. Every level adds shadows (3 to 7), thickens the fog and raises
## the light/shadow contrast: the ambient light falls while the sun and the lamp
## burn brighter.
##
## API kept for waste_station_screen.gd: start(camera), stop(), status(),
## step(delta, direction). Shadow nodes are built once and only toggled.

const FOG := Color("253044")
const EXIT_Z := -27.0
const LEVELS := 5
const MAX_SHADOWS := 7
const SHADOW_COUNTS: Array[int] = [3, 4, 5, 6, 7]
const FOG_DENSITIES: Array[float] = [0.085, 0.105, 0.125, 0.148, 0.172]
const AMBIENT_ENERGIES: Array[float] = [0.66, 0.58, 0.5, 0.42, 0.34]
const SUN_ENERGIES: Array[float] = [0.95, 1.2, 1.45, 1.7, 2.0]
const LAMP_ENERGIES: Array[float] = [1.2, 1.7, 2.2, 2.8, 3.4]
const HIT := preload("res://game/presentation/hud/arcade/sounds/arcade_hit.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/arcade_clear.wav")
const AIR := preload("res://game/presentation/hud/arcade/sounds/fog_air.wav")

var result := ""
var _camera: Camera3D
var _fog_env := Environment.new()
var _sun: DirectionalLight3D
var _lamp: OmniLight3D
var _woman: Node3D
var _child: Node3D
var _shadows: Array[Node3D] = []
var _level := 1
var _active_shadows := 3
var _time := 0.0
var _tries := 0
var _voice := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()


func _ready() -> void:
	_fog_env.background_mode = Environment.BG_COLOR
	_fog_env.background_color = FOG
	_fog_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_fog_env.ambient_light_color = Color("b4caff")
	_fog_env.ambient_light_energy = 0.66
	_fog_env.fog_enabled = true
	_fog_env.fog_light_color = FOG
	_fog_env.fog_density = FOG_DENSITIES[0]
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-58, 32, 0)
	_sun.light_color = Color("dbe6ff")
	_sun.light_energy = SUN_ENERGIES[0]
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 34.0
	add_child(_sun)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 2.4, EXIT_Z)
	_lamp.light_color = Color("ffe6b0")
	_lamp.light_energy = LAMP_ENERGIES[0]
	_lamp.omni_range = 9.0
	add_child(_lamp)
	_box(self, Vector3(13, 0.18, 37), Vector3(0, -0.1, -13), Color("293a49"))
	_box(self, Vector3(5.1, 0.05, 34), Vector3(0, -0.02, -13), Color("53606c"))
	for i in 13:
		for side in [-1.0, 1.0]:
			var z := 2.0 - i * 2.7
			var x: float = side * (3.3 + fposmod(i * 0.83, 1.4))
			var tree := _box(self, Vector3(0.32, 4.0 + i % 3 * 0.6, 0.39), Vector3(x, 1.9, z), Color("232d3d"))
			tree.rotation.z = side * sin(float(i)) * 0.12
			_sphere(self, Vector3(1.4, 1.1, 1.3), Vector3(x, 3.96, z), Color("293847"))
			if i % 3 == 0:
				_box(self, Vector3(0.12, 0.82, 0.12), Vector3(side * 2.48, 0.41, z), Color("5e777e"))
				_box(self, Vector3(0.17, 0.12, 0.17), Vector3(side * 2.48, 0.85, z), Color("d9b290"), true)
	_box(self, Vector3(2.5, 0.12, 1.6), Vector3(0, 0.05, EXIT_Z), Color("c8ebd7"), true)
	for x in [-0.95, 0.95]:
		_box(self, Vector3(0.18, 2.3, 0.22), Vector3(x, 1.15, EXIT_Z), Color("709887"), true)
	_box(self, Vector3(2.1, 0.18, 0.22), Vector3(0, 2.3, EXIT_Z), Color("c8ebd7"), true)
	_woman = _person(1.0, Color("5c9a97"), Color("332344"))
	_child = _person(0.71, Color("e4ac62"), Color("644650"))
	for i in MAX_SHADOWS:
		var shadow := Node3D.new()
		shadow.name = "Shadow%d" % i
		add_child(shadow)
		_sphere(shadow, Vector3(0.78, 1.38, 0.64), Vector3(0, 0.85, 0), Color("1c2234"))
		_sphere(shadow, Vector3(0.53, 0.48, 0.49), Vector3(0, 1.53, 0), Color("151b2d"))
		for side in [-1.0, 1.0]:
			_sphere(shadow, Vector3(0.085, 0.068, 0.055), Vector3(side * 0.105, 1.55, 0.22), Color("acbbda"), true)
			_sphere(shadow, Vector3(0.39, 0.62, 0.58), Vector3(side * 0.27, 0.37, 0), Color(0.12, 0.15, 0.23, 0.36))
		_shadows.append(shadow)
	_apply_level()
	_voice.volume_db = -10
	_air.volume_db = -19
	var breeze := AIR.duplicate() as AudioStreamWAV
	breeze.loop_mode = AudioStreamWAV.LOOP_FORWARD
	breeze.loop_end = 52920
	_air.stream = breeze
	add_child(_voice)
	add_child(_air)
	hide()


# --- Public API -------------------------------------------------------------------

func start(camera: Camera3D) -> void:
	_camera = camera
	if is_instance_valid(_camera):
		_camera.environment = _fog_env
	_time = 0.0
	_tries = 0
	_level = 1
	_apply_level()
	_reset_positions()
	var bus := &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_voice.bus = bus
	_air.bus = bus
	_air.play()
	show()
	step(0.0, Vector2.ZERO)


func stop() -> void:
	_air.stop()
	_voice.stop()
	if is_instance_valid(_camera):
		_camera.environment = null
	hide()


func status() -> String:
	if not result.is_empty():
		return "%s · Nivel %d/%d · R para reintentar" % [result, _level, LEVELS]
	return "Nivel %d/%d · Sombras %d · Farol a %d m · Intentos %d" % [
		_level, LEVELS, _active_shadows, maxi(0, ceili(_woman.position.z - EXIT_Z)), _tries + 1]


func step(delta: float, direction: Vector2) -> void:
	if not result.is_empty():
		return
	delta = minf(delta, 0.04)
	_time += delta
	_woman.position += Vector3(direction.x, 0, direction.y) * delta * 3.8
	_woman.position.x = clampf(_woman.position.x, -2.3, 2.3)
	_woman.position.z = clampf(_woman.position.z, EXIT_Z - 0.7, 1.0)
	var child_goal := _woman.position + Vector3(0.43, 0, 0.78)
	_child.position = _child.position.move_toward(child_goal, delta * 4.1)
	_woman.rotation.y = lerp_angle(_woman.rotation.y, atan2(-direction.x, -direction.y), delta * 9.0) if direction.length_squared() > 0.01 else _woman.rotation.y
	_child.rotation.y = _woman.rotation.y
	for i in _active_shadows:
		var shadow := _shadows[i]
		shadow.position.x = sin(_time * (0.86 + i * 0.10) + i * 2.21) * 2.12
		shadow.position.z = _shadow_z(i)
		shadow.position.y = sin(_time * 2.1 + i) * 0.11
		if minf(shadow.position.distance_to(_woman.position), shadow.position.distance_to(_child.position)) < 0.58:
			_tries += 1
			_play(HIT)
			_reset_positions()
			break
	_woman.get_node("Body").position.y = absf(sin(_time * 15)) * direction.length() * 0.055
	_child.get_node("Body").position.y = absf(sin(_time * 17 + 1.5)) * direction.length() * 0.045
	if is_instance_valid(_camera):
		_camera.position = _woman.position + Vector3(0, 3.2, 4.2)
		_camera.look_at(_woman.position + Vector3(0, 0.72, -2.7))
	if _woman.position.z < EXIT_Z + 0.2 and _child.position.z < EXIT_Z + 1.25:
		_clear_level()


func get_level() -> int:
	return _level


func get_active_shadows() -> int:
	return _active_shadows


func get_fog_density() -> float:
	return _fog_env.fog_density


# --- Levels -----------------------------------------------------------------------

func _clear_level() -> void:
	_play(CLEAR)
	if _level >= LEVELS:
		result = "Salieron de la niebla"
		return
	_level += 1
	_apply_level()
	_reset_positions()


func _apply_level() -> void:
	var index := clampi(_level - 1, 0, LEVELS - 1)
	_active_shadows = SHADOW_COUNTS[index]
	for i in MAX_SHADOWS:
		_shadows[i].visible = i < _active_shadows
	_fog_env.fog_density = FOG_DENSITIES[index]
	_fog_env.ambient_light_energy = AMBIENT_ENERGIES[index]
	_sun.light_energy = SUN_ENERGIES[index]
	_lamp.light_energy = LAMP_ENERGIES[index]


func _shadow_z(index: int) -> float:
	return -5.1 - index * 3.55


func _reset_positions() -> void:
	result = ""
	_woman.position = Vector3.ZERO
	_child.position = Vector3(0.43, 0, 0.78)
	for i in MAX_SHADOWS:
		_shadows[i].position = Vector3(0, 0, _shadow_z(i))


# --- Build ------------------------------------------------------------------------

func _person(height: float, coat: Color, hair: Color) -> Node3D:
	var person := Node3D.new()
	add_child(person)
	person.scale = Vector3.ONE * height
	var body := Node3D.new()
	body.name = "Body"
	person.add_child(body)
	for side in [-1.0, 1.0]:
		_box(body, Vector3(0.14, 0.45, 0.18), Vector3(side * 0.10, 0.23, 0), Color("303641"))
		_box(body, Vector3(0.12, 0.46, 0.14), Vector3(side * 0.23, 0.69, 0), coat.darkened(0.07))
	_box(body, Vector3(0.38, 0.55, 0.26), Vector3(0, 0.7, 0), coat)
	_sphere(body, Vector3(0.31, 0.32, 0.29), Vector3(0, 1.12, 0), Color("cf9e81"))
	_sphere(body, Vector3(0.33, 0.31, 0.31), Vector3(0, 1.19, 0.041), hair)
	if height > 0.9:
		_sphere(body, Vector3(0.14, 0.21, 0.12), Vector3(0, 1.22, 0.19), hair)
	return person


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(parent, mesh, Vector3.ONE, at, color, glow)


func _sphere(parent: Node3D, size: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 9
	mesh.rings = 5
	return _shape(parent, mesh, size, at, color, glow)


func _shape(parent: Node3D, mesh: Mesh, size: Vector3, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	node.material_override = mat
	parent.add_child(node)
	return node


func _play(stream: AudioStream) -> void:
	_voice.stream = stream
	_voice.play()
