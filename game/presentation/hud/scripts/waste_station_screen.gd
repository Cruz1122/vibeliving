extends Control
## WasteStation (#188, GDD tabla 17 "WasteStation · Consola adquirida · Actividad
## recreativa", A12): the full-screen leisure activity that opens when the player uses
## the placed console. The showroom lets the player select a cartridge. The score is only for fun: the
## dopamine and the faster clock of a session are R2's rules (#160). The screen only
## asks: "Jugar" emits session_start_requested and waits for set_session_active(true);
## "Salir" or Esc emits session_end_requested (when a session is on) and then
## close_requested, and R1 hides the screen and gives the control back.
## The console model arrives by injection (set_model_library); without it a primitive
## stand-in is shown. Public API: docs/contracts/presentation_hud.md.

## The player pressed "Jugar".
signal session_start_requested()
## The player leaves while a session is on (before close_requested).
signal session_end_requested()
## The player leaves the activity (Salir or Esc).
signal close_requested()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MODEL_ID: StringName = &"waste_station"
const CONSOLE_WHITE := Color(0.93, 0.93, 0.96)
const TORTILLA := Color(0.95, 0.74, 0.32)
const ROAD := Color(0.24, 0.2, 0.32)
const LINE := Color(1.0, 0.776, 0.161)
const ROOM := Color(0.2, 0.145, 0.31)
const OBSTACLE_COLORS: Array[Color] = [Color(0.86, 0.24, 0.2), Color(0.298, 0.765, 0.353), Color(0.635, 0.349, 0.969)]
const RUNNER_X: float = -1.6
const OBSTACLE_COUNT: int = 3
const Arena := preload("res://game/presentation/hud/arcade/waste_arena_iso.gd")
const OrbitGame := preload("res://game/presentation/hud/arcade/waste_orbit_game.gd")
const FogGame := preload("res://game/presentation/hud/arcade/waste_fog_game.gd")
const GAME_NAMES := ["Taco Runner", "Pulso Verde", "Órbita Neón", "Paso de Niebla"]
const GAME_HINTS := ["Salta con Espacio, clic o Enter.",
	"WASD o flechas · El pulso ataca solo · Espacio: impulso · R: reiniciar",
	"WASD o flechas · Espacio: saltar · Fragmentos y portal · R: reiniciar",
	"WASD o flechas · 5 niveles de niebla y sombras · R: reiniciar"]

## Speed of the obstacles, in units per second. # PROVISIONAL (R5: WasteStation game)
@export var game_speed: float = 4.2
## Jump impulse and gravity of the runner. # PROVISIONAL (R5: WasteStation game)
@export var jump_speed: float = 6.4
@export var gravity: float = 18.0
## Turns off the console spin and the camera bob (the game still runs: it is the activity).
@export var reduce_motion: bool = false

var _session_active: bool = false
var _start_pending: bool = false
var _score: int = 0
var _best: int = 0
var _bumps: int = 0
var _time: float = 0.0
var _hud_timer: float = 0.0
var _runner_y: float = 0.0
var _runner_speed: float = 0.0
var _hit_flash: float = 0.0
var _rng := RandomNumberGenerator.new()
var _models: Dictionary = {}

var _viewport: SubViewport
var _camera: Camera3D
var _showroom: Node3D
var _console_holder: Node3D
var _game: Node3D
var _runner: Node3D
var _obstacles: Array[Node3D] = []
var _passed: Array[bool] = []
var _stripes: Array[Node3D] = []
var _title: Label
var _status: Label
var _score_label: Label
var _hint: Label
var _play: Button
var _exit: Button
var _cartridges: OptionButton
var _cartridge := 0
var _arena := Arena.new()
var _orbit_game := OrbitGame.new()
var _fog_game := FogGame.new()
var _tv_catalog: Control


func enable_tv_catalog() -> void:
	if is_instance_valid(_tv_catalog):
		return
	_tv_catalog = preload("res://game/presentation/hud/arcade/tv_catalog.gd").new()
	add_child(_tv_catalog)
	_tv_catalog.selected.connect(_play_tv_game)
	_refresh()


func _play_tv_game(index: int) -> void:
	_cartridges.select(index)
	_on_play_pressed()


func _ready() -> void:
	_rng.seed = 188
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # a full-screen activity: it takes the input
	focus_mode = Control.FOCUS_ALL
	_build_view()
	_viewport.add_child(_fog_game)
	_viewport.add_child(_orbit_game)
	_viewport.add_child(_arena)
	_arena.hide()
	_build_ui()
	_place_console()
	_reset_game()
	_refresh()


# --- Public API -------------------------------------------------------------------

## Injects 3D models by id (`&"waste_station"`: PackedScene of the console, from R3).
## A missing or null model shows the primitive stand-in. Can be called before _ready.
func set_model_library(models: Dictionary) -> void:
	_models = models.duplicate()
	if is_node_ready():
		_place_console()


func has_console_model() -> bool:
	return _models.get(MODEL_ID) is PackedScene


## The domain's answer: a session is on (true) or off (false). Ends the "Cargando…" wait.
func set_session_active(active: bool) -> void:
	var starting := active and not _session_active
	if starting:
		_cartridge = _cartridges.selected if is_instance_valid(_cartridges) else 0
		_reset_game()
	if not active and _session_active:
		_arena.stop()
		_orbit_game.stop()
		_fog_game.stop()
	_session_active = active
	_start_pending = false
	if is_node_ready():
		_refresh()
		if starting:
			_start_cartridge()


func is_session_active() -> bool:
	return _session_active


func is_start_pending() -> bool:
	return _start_pending


## Obstacles jumped in this session (display only).
func get_score() -> int:
	return _score


func get_bumps() -> int:
	return _bumps


func get_runner_height() -> float:
	return _runner_y


## Makes the runner jump (only while a session is on and the runner is on the road).
func jump() -> void:
	if not _session_active:
		return
	if _cartridge == 1:
		_arena.jump()
		return
	if _cartridge == 2:
		_orbit_game.jump()
		return
	if _cartridge != 0 or _runner_y > 0.001:
		return
	_runner_speed = jump_speed


## Advances the game by [param delta] seconds. Called every frame; tests call it too.
func step(delta: float) -> void:
	_time += delta
	if not reduce_motion and _console_holder != null:
		_console_holder.rotation.y = _time * 0.5
	if not _session_active:
		return
	if _cartridge != 0:
		var direction := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")
		direction += Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
		if _cartridge == 3:
			_fog_game.step(delta, direction.limit_length())
		elif _cartridge == 2:
			_orbit_game.step(delta, direction.limit_length())
		else:
			_arena.step(delta, direction.limit_length())
		_hud_timer += delta
		if _hud_timer >= 0.15:
			_hud_timer = 0.0
			_update_score()   # the 3D status line does not reformat every frame
		return
	_runner_speed -= gravity * delta
	_runner_y = maxf(_runner_y + _runner_speed * delta, 0.0)
	if _runner_y <= 0.0:
		_runner_speed = 0.0
	_runner.position.y = _runner_y
	_runner.rotation.z = -_runner_speed * 0.04
	_runner.get_child(0).rotation.y = _time * 6.0   # the taco spins as it runs
	for k in _obstacles.size():
		var obstacle: Node3D = _obstacles[k]
		obstacle.position.x -= game_speed * delta
		var dx: float = absf(obstacle.position.x - RUNNER_X)
		if not _passed[k] and dx < 0.45 and _runner_y < 0.5:
			_passed[k] = true
			_bumps += 1
			_hit_flash = 0.4
			_best = maxi(_best, _score)
			_score = 0
		elif not _passed[k] and obstacle.position.x < RUNNER_X - 0.45:
			_passed[k] = true
			_score += 1
			_best = maxi(_best, _score)
		if obstacle.position.x < -5.0:
			_respawn(k, _farthest_x() + _rng.randf_range(3.0, 5.5))
	for stripe in _stripes:
		stripe.position.x -= game_speed * delta
		if stripe.position.x < -6.0:
			stripe.position.x += 14.0
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_runner.scale = Vector3.ONE * (1.0 + 0.25 * _hit_flash)
	_update_score()


# --- Input and buttons ------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	step(delta)
	if not reduce_motion and _camera != null and (not _session_active or _cartridge == 0):
		_camera.position.y = _camera_height() + sin(_time * 0.8) * 0.03


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _session_active:
		jump()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if is_instance_valid(_tv_catalog) and not _session_active and _tv_catalog.navigate(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_on_exit_pressed()
	elif _session_active and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R and _cartridge != 0:
		get_viewport().set_input_as_handled()
		_start_cartridge()
	elif _session_active and (event.is_action_pressed(&"ui_accept") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_SPACE)):
		get_viewport().set_input_as_handled()
		jump()


func _on_play_pressed() -> void:
	if _session_active or _start_pending:
		return
	_start_pending = true
	_refresh()
	session_start_requested.emit()


func _on_exit_pressed() -> void:
	if _session_active:
		session_end_requested.emit()
		if is_instance_valid(_tv_catalog):
			return
	elif _start_pending:
		_start_pending = false
		_refresh()
	close_requested.emit()


func _refresh() -> void:
	if is_instance_valid(_tv_catalog):
		_tv_catalog.visible = not _session_active
		get_node("Overlay").visible = _session_active
	_showroom.visible = not _session_active
	_game.visible = _session_active and _cartridge == 0
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 50.0
	_camera.position = Vector3(0, _camera_height(), 5.2 if _session_active else 4.2)
	_camera.look_at(Vector3(0, 0.7 if _session_active else 0.9, 0))
	_title.visible = not _session_active
	_play.visible = not _session_active
	_cartridges.visible = not _session_active
	_cartridges.disabled = _start_pending
	_play.disabled = _start_pending
	_play.text = "Cargando…" if _start_pending else "Jugar"
	_hint.text = GAME_HINTS[_cartridge if _session_active else _cartridges.selected]
	_score_label.visible = _session_active
	_status.text = GAME_NAMES[_cartridge] if _session_active else ""
	_status.visible = _session_active
	_update_score()
	if is_visible_in_tree():
		_focus_later.call_deferred()


func _update_score() -> void:
	if _score_label != null:
		match _cartridge:
			0: _score_label.text = "Racha: %d · Mejor: %d" % [_score, _best]
			2: _score_label.text = _orbit_game.status()
			3: _score_label.text = _fog_game.status()
			_: _score_label.text = _arena.status()


func _start_cartridge() -> void:
	_hud_timer = 0.0
	if _cartridge == 3:
		_fog_game.start(_camera)
	elif _cartridge == 2:
		_orbit_game.start(_camera)
	elif _cartridge == 1:
		_arena.start(_camera)
	_update_score()


func _focus_later() -> void:
	if _play.is_visible_in_tree() and not _play.disabled:
		_play.grab_focus()
	elif is_visible_in_tree():
		grab_focus()


func _camera_height() -> float:
	return 1.6 if _session_active else 1.5


# --- 3D ------------------------------------------------------------------------------

func _build_view() -> void:
	var container := SubViewportContainer.new()
	container.name = "View3D"
	container.stretch = true
	container.stretch_shrink = 2   # chunky low-poly look, cheap to render
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.name = "WasteViewport"
	_viewport.own_world_3d = true
	container.add_child(_viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.06, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.33, 0.7)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.light_energy = 1.0
	_viewport.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_viewport.add_child(_camera)
	_build_showroom()
	_build_game()


func _build_showroom() -> void:
	_showroom = Node3D.new()
	_showroom.name = "Showroom"
	_viewport.add_child(_showroom)
	_box(Vector3(14, 0.1, 8), Vector3(0, -0.05, -1), ROOM.darkened(0.2), _showroom)
	_box(Vector3(14, 6, 0.1), Vector3(0, 3, -3), ROOM, _showroom)
	# TV on the wall with its screen glowing, and a low stand under the console.
	var tv := _box(Vector3(2.8, 1.6, 0.12), Vector3(0, 2.4, -2.9), Color(0.08, 0.08, 0.1), _showroom)
	var screen := _box(Vector3(2.6, 1.4, 0.02), Vector3(0, 0, 0.07), Color(0.25, 0.8, 0.95), tv)
	var mat := screen.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.6, 0.9)
	mat.emission_energy_multiplier = 0.8
	_box(Vector3(2.2, 0.45, 1.0), Vector3(0, 0.22, 0), Color(0.478, 0.29, 0.227), _showroom)
	_console_holder = Node3D.new()
	_console_holder.name = "Console"
	_console_holder.position = Vector3(0, 0.45, 0)
	_showroom.add_child(_console_holder)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.2, 2.2, 1.5)
	lamp.light_color = Color(1.0, 0.85, 0.55)
	lamp.light_energy = 1.4
	lamp.omni_range = 6.0
	_showroom.add_child(lamp)


## Puts the injected console (fitted to 1.4 units high, standing on the stand) or the
## primitive stand-in on the stand.
func _place_console() -> void:
	for child in _console_holder.get_children():
		_console_holder.remove_child(child)
		child.queue_free()
	var model: Node3D
	if has_console_model():
		var instance: Node = (_models[MODEL_ID] as PackedScene).instantiate()
		if instance is Node3D:
			model = instance
		else:
			instance.free()
	if model == null:
		model = _stand_in_console()
	model.name = "Model"
	var fit := Node3D.new()
	fit.name = "Fit"
	_console_holder.add_child(fit)
	fit.add_child(model)
	var box: AABB = _bounds(model)
	if box.size.length() > 0.0:
		var factor: float = 1.4 / maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.6)
		fit.scale = Vector3.ONE * factor
		fit.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * factor


## White taco-shaped console made of primitives (until R1 injects R3's model).
func _stand_in_console() -> Node3D:
	var console := Node3D.new()
	var shell := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 0.5
	mesh.radial_segments = 10
	shell.mesh = mesh
	shell.rotation.x = PI * 0.5
	shell.position = Vector3(0, 0.7, 0)
	shell.material_override = _material(CONSOLE_WHITE)
	console.add_child(shell)
	_box(Vector3(1.5, 0.12, 0.6), Vector3(0, 0.06, 0), CONSOLE_WHITE.darkened(0.1), console)
	_box(Vector3(0.3, 0.06, 0.02), Vector3(0, 0.75, 0.26), Palette.BRAND_YELLOW, console)
	return console


func _build_game() -> void:
	_game = Node3D.new()
	_game.name = "Game"
	_viewport.add_child(_game)
	_box(Vector3(16, 0.2, 2.2), Vector3(0, -0.1, 0), ROAD, _game)
	_box(Vector3(16, 0.2, 10), Vector3(0, -0.32, 3.0), Color(0.17, 0.13, 0.27), _game)   # ground up to the camera
	_box(Vector3(16, 6, 0.1), Vector3(0, 2.5, -2.5), Color(0.165, 0.227, 0.478), _game)
	for k in 7:
		var stripe := _box(Vector3(0.9, 0.02, 0.12), Vector3(-6.0 + k * 2.0, 0.01, 0.6), LINE, _game)
		_stripes.append(stripe)
	_runner = Node3D.new()
	_runner.name = "Runner"
	_runner.position = Vector3(RUNNER_X, 0, 0)
	_game.add_child(_runner)
	var taco := Node3D.new()
	_runner.add_child(taco)
	var shell := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.32
	mesh.bottom_radius = 0.32
	mesh.height = 0.3
	mesh.radial_segments = 8
	shell.mesh = mesh
	shell.rotation.x = PI * 0.5
	shell.position = Vector3(0, 0.34, 0)
	shell.material_override = _material(TORTILLA)
	taco.add_child(shell)
	for k in 3:
		var filling := _box(Vector3(0.12, 0.12, 0.2), Vector3(-0.15 + k * 0.15, 0.62, 0), [Color(0.298, 0.765, 0.353), Color(0.86, 0.24, 0.2), LINE][k], taco)
		filling.rotation.y = k * 0.6
	for k in OBSTACLE_COUNT:
		var obstacle := Node3D.new()
		obstacle.name = "Obstacle%d" % k
		_game.add_child(obstacle)
		var color: Color = OBSTACLE_COLORS[k % OBSTACLE_COLORS.size()]
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.28
		sphere.height = 0.5
		sphere.radial_segments = 8
		sphere.rings = 4
		body.mesh = sphere
		body.position = Vector3(0, 0.25, 0)
		body.material_override = _material(color)
		obstacle.add_child(body)
		for side in [-1.0, 1.0]:
			_box(Vector3(0.5, 0.04, 0.04), Vector3(0, 0.15, side * 0.12), Color(0.1, 0.1, 0.12), obstacle)
		_obstacles.append(obstacle)
		_passed.append(false)


func _reset_game() -> void:
	_score = 0
	_bumps = 0
	_runner_y = 0.0
	_runner_speed = 0.0
	_hit_flash = 0.0
	var x: float = 4.0
	for k in _obstacles.size():
		_respawn(k, x)
		x += _rng.randf_range(3.0, 5.5)


func _respawn(index: int, x: float) -> void:
	_obstacles[index].position = Vector3(x, 0, 0)
	_passed[index] = false


func _farthest_x() -> float:
	var x: float = 0.0
	for obstacle in _obstacles:
		x = maxf(x, obstacle.position.x)
	return x


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inverse: Transform3D = node.global_transform.affine_inverse() if node.is_inside_tree() else Transform3D.IDENTITY
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var local: Transform3D = (inverse * mesh_node.global_transform) if node.is_inside_tree() else _relative_transform(node, mesh_node)
		var b: AABB = local * mesh_node.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _relative_transform(ancestor: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			t = (current as Node3D).transform * t
		current = current.get_parent()
	return t


func _box(box_size: Vector3, pos: Vector3, color: Color, parent: Node) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	node.mesh = mesh
	node.position = pos
	node.material_override = _material(color)
	parent.add_child(node)
	return node


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat


# --- 2D overlay --------------------------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.name = "Overlay"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 40)
	add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	_title = _label("WasteStation", 64, Color.WHITE, true)
	_title.name = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_status = _label("", 26, Palette.TEXT_MUTED, true)   # shared palette of 2/12: no yellow
	_status.name = "Status"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_status)
	_exit = _button("Exit", "Salir", Palette.BUTTON, Palette.TEXT)
	_exit.tooltip_text = "Salir (Esc)"
	_exit.pressed.connect(_on_exit_pressed)
	top.add_child(_exit)
	_score_label = _label("", 28, Color.WHITE, true)
	_score_label.name = "Score"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_score_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var bottom := VBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override(&"separation", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bottom)
	_hint = _label("", 28, Color.WHITE, false)
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_hint)
	_cartridges = OptionButton.new()
	_cartridges.name = "Cartridges"
	_cartridges.custom_minimum_size = Vector2(360, 54)
	_cartridges.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_cartridges.add_theme_font_size_override(&"font_size", 25)
	for title: String in GAME_NAMES:
		_cartridges.add_item(title)
	_cartridges.item_selected.connect(func(index: int) -> void: _hint.text = GAME_HINTS[index])
	bottom.add_child(_cartridges)
	_play = _button("Play", "Jugar", Palette.BUTTON, Palette.TEXT)
	_play.custom_minimum_size = Vector2(320, 76)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play_pressed)
	bottom.add_child(_play)


func _label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	label.add_theme_constant_override(&"outline_size", 4)   # thin, only for legibility over the game
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(node_name: String, text: String, bg: Color, fg: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(160, 60)
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = bg.lightened(0.12) if state == &"hover" else (bg.darkened(0.15) if state == &"pressed" else bg)
		if state == &"disabled":
			box.bg_color.a *= 0.6
		box.set_corner_radius_all(18)
		box.set_border_width_all(0)
		box.border_color = bg
		box.content_margin_left = 18
		box.content_margin_right = 18
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()   # thin light focus, no yellow (shared palette of 2/12)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = Palette.TEXT_MUTED
	focus.set_corner_radius_all(18)
	button.add_theme_stylebox_override(&"focus", focus)
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
		button.add_theme_color_override(color_name, fg)
	button.add_theme_font_size_override(&"font_size", 28)
	return button
