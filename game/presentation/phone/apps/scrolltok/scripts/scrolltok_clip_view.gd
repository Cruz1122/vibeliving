extends SubViewportContainer
## The ScrollTok clips as small animated low-poly 3D scenes (#188, GDD 4.4 and A31:
## "videos falsos ... fuertemente pixelados; se reproduce un conjunto local de
## animaciones y no contenido real de internet"). Built from Godot primitives at
## runtime, in the style of menus/scripts/title_room.gd, and rendered at a fraction of
## the screen resolution with nearest filtering, so they look pixelated on purpose.
## Original satirical filler: no internet content, no real brands. Display only.
## Internal to the ScrollTok app (scrolltok_app.gd).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CYAN := Color(0.247, 0.816, 1.0)
const PINK := Color(1.0, 0.247, 0.51)
const WHITE := Color(0.95, 0.95, 0.98)
const DARK := Color(0.106, 0.106, 0.141)
const BUG_RED := Color(0.86, 0.24, 0.2)
const FUR := Color(0.98, 0.62, 0.3)
const WOOD := Color(0.478, 0.29, 0.227)
## Clip ids this view knows; any other id shows an empty stage.
const CLIP_IDS: Array[StringName] = [&"bug", &"div", &"cat", &"laptop", &"rocket", &"keys"]

## Screen pixels per rendered pixel. Bigger = more pixelated. # PROVISIONAL (R5: ScrollTok pixelation)
@export_range(1, 12) var pixel_size: int = 4:
	set(value):
		pixel_size = maxi(value, 1)
		if is_node_ready():
			stretch_shrink = pixel_size
## Freezes every clip on a still pose.
@export var reduce_motion: bool = false

var _viewport: SubViewport
var _stage: Node3D
var _backdrop: StandardMaterial3D
var _clip_id: StringName = &""
var _time: float = 0.0
var _playing: bool = false
var _animators: Array[Callable] = []


func _ready() -> void:
	stretch = true
	stretch_shrink = pixel_size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.name = "ClipViewport"
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_build_world()
	if _clip_id != &"":
		_build_clip()


## Shows clip [param clip_id] over a vertical gradient from [param top] to [param bottom].
func show_clip(clip_id: StringName, top: Color, bottom: Color) -> void:
	_clip_id = clip_id
	_time = 0.0
	if not is_node_ready():
		return
	_set_backdrop(top, bottom)
	_build_clip()


func get_clip_id() -> StringName:
	return _clip_id


## Number of animated parts of the current clip (tests: the clip is really built).
func get_part_count() -> int:
	return _stage.get_child_count() if _stage != null else 0


## Plays (true) or freezes (false) the clip. Frozen clips render once.
func set_playing(playing: bool) -> void:
	_playing = playing
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if playing else SubViewport.UPDATE_ONCE


func is_playing() -> bool:
	return _playing


func _process(delta: float) -> void:
	if not _playing or reduce_motion:
		return
	_time += delta
	_animate()


func _animate() -> void:
	for animator in _animators:
		animator.call(_time)


# --- World -----------------------------------------------------------------------

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DARK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.85)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.1
	_viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.name = "Camera"
	# The feed is portrait: the camera keeps the width, so every clip fits across the
	# screen, and looks a little to the right so the side column covers no subject.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 46.0
	camera.position = Vector3(0.25, 1.5, 4.8)
	_viewport.add_child(camera)
	camera.look_at(Vector3(0.25, 0.75, 0))
	# Gradient wall behind every clip (the colors of the clip card).
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(16, 28)   # covers the tall portrait frame
	wall.mesh = quad
	wall.position = Vector3(0, 0.5, -2.5)
	_backdrop = StandardMaterial3D.new()
	_backdrop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall.material_override = _backdrop
	_viewport.add_child(wall)
	_stage = Node3D.new()
	_stage.name = "Stage"
	_viewport.add_child(_stage)


func _set_backdrop(top: Color, bottom: Color) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, top)
	gradient.set_color(1, bottom)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 64
	_backdrop.albedo_texture = texture


func _build_clip() -> void:
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_animators.clear()
	match _clip_id:
		&"bug":
			_clip_bug()
		&"div":
			_clip_div()
		&"cat":
			_clip_cat()
		&"laptop":
			_clip_laptop()
		&"rocket":
			_clip_rocket()
		&"keys":
			_clip_keys()
	# A still pose a little into the loop, so frozen clips are not a blank frame.
	_time = 1.2
	_animate()
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if _playing else SubViewport.UPDATE_ONCE


# --- Clips -----------------------------------------------------------------------

## "POV: le pides a la IA que arregle un bug y crea tres": a bug walks on a laptop and
## splits into three.
func _clip_bug() -> void:
	_laptop(Vector3(0, 0, 0), 1.0)
	var bugs: Array[Node3D] = []
	for k in 3:
		var bug := _bug()
		bugs.append(bug)
	_animators.append(func(t: float) -> void:
		var cycle: float = fmod(t, 6.0)
		for k in bugs.size():
			var bug: Node3D = bugs[k]
			var born: float = k * 1.6
			var grow: float = clampf((cycle - born) / 0.35, 0.0, 1.0)
			bug.scale = Vector3.ONE * maxf(grow * 1.4, 0.001)
			var angle: float = t * 1.6 + k * TAU / 3.0
			bug.position = Vector3(cos(angle) * 0.55, 0.12, 0.25 + sin(angle) * 0.3)
			bug.rotation.y = -angle
			for leg in bug.get_children():
				if leg.name.begins_with("Leg"):
					leg.rotation.x = sin(t * 18.0 + leg.get_index()) * 0.5
	)


## "Tutorial: centrar un div (parte 47)": a box that never lands in the center.
func _clip_div() -> void:
	var frame := Node3D.new()
	_stage.add_child(frame)
	for side in [-1.0, 1.0]:
		_box(Vector3(2.6, 0.12, 0.12), Vector3(0, 0.95 + side * 0.9, 0), WHITE, frame)
		_box(Vector3(0.12, 1.92, 0.12), Vector3(side * 1.25, 0.95, 0), WHITE, frame)
	# Dashed cross at the center the box keeps missing.
	for k in 5:
		_box(Vector3(0.12, 0.04, 0.04), Vector3(-0.5 + k * 0.25, 0.95, 0), CYAN, frame)
		_box(Vector3(0.04, 0.12, 0.04), Vector3(0, 0.45 + k * 0.25, 0), CYAN, frame)
	var div := _box(Vector3(0.6, 0.45, 0.3), Vector3.ZERO, Palette.BRAND_YELLOW)
	var tag := _label("<div>", 64, Vector3.ZERO)
	_animators.append(func(t: float) -> void:
		# Two incommensurable wobbles: close to the center, never on it.
		var x: float = 0.42 * sin(t * 2.1) + 0.18 * sin(t * 3.7 + 0.6) + 0.12
		var y: float = 0.95 + 0.3 * sin(t * 1.7 + 1.1) + 0.1
		div.position = Vector3(x, y, 0.1)
		div.rotation.z = sin(t * 2.6) * 0.25
		tag.position = div.position + Vector3(0, 0, 0.2)
		tag.rotation.z = div.rotation.z
	)


## "Mi gato revisa mis pull requests": a cat with glasses in front of a monitor.
func _clip_cat() -> void:
	_box(Vector3(3.0, 0.1, 1.4), Vector3(0, 0, 0), WOOD)
	var monitor := _box(Vector3(1.3, 0.85, 0.08), Vector3(0.75, 0.75, -0.35), DARK)
	monitor.rotation.y = -0.35
	var lines: Array[MeshInstance3D] = []
	for k in 4:
		var line := _box(Vector3(0.5 + 0.15 * (k % 3), 0.07, 0.02), Vector3(0, 0, 0), [Palette.BUTTON, CYAN, Palette.BRAND_YELLOW, PINK][k], monitor)
		lines.append(line)
	var cat := Node3D.new()
	cat.position = Vector3(-0.55, 0.05, 0.25)
	_stage.add_child(cat)
	_box(Vector3(0.7, 0.55, 0.55), Vector3(0, 0.3, 0), FUR, cat)
	var head := Node3D.new()
	head.position = Vector3(0.05, 0.78, 0.05)
	cat.add_child(head)
	_box(Vector3(0.5, 0.42, 0.42), Vector3.ZERO, FUR, head)
	for side in [-1.0, 1.0]:
		var ear := _prism(Vector3(0.16, 0.2, 0.1), Vector3(side * 0.15, 0.28, 0), FUR, head)
		ear.rotation.z = -side * 0.2
		var lens := _torus(0.085, 0.02, Vector3(side * 0.11, 0.03, 0.22), DARK, head)
		lens.rotation.x = PI * 0.5
		_box(Vector3(0.05, 0.05, 0.02), Vector3(side * 0.11, 0.03, 0.215), DARK, head)
	_box(Vector3(0.06, 0.04, 0.02), Vector3(0, -0.06, 0.215), PINK, head)
	var tail := Node3D.new()
	tail.position = Vector3(-0.35, 0.25, -0.1)
	cat.add_child(tail)
	_box(Vector3(0.08, 0.55, 0.08), Vector3(0, 0.27, 0), FUR, tail)
	var verdict := _label("LGTM", 72, Vector3(0.75, 1.45, -0.3), Palette.BUTTON)
	_animators.append(func(t: float) -> void:
		head.rotation.z = sin(t * 1.4) * 0.22
		head.rotation.y = 0.35 + sin(t * 0.7) * 0.15
		tail.rotation.z = sin(t * 3.2) * 0.5
		for k in lines.size():
			var y: float = fposmod(0.3 - k * 0.2 + t * 0.25, 0.8) - 0.4
			lines[k].position = Vector3(-0.2 + 0.05 * (k % 2), y, 0.05)
		var pop: float = clampf(fmod(t, 4.0) - 2.6, 0.0, 0.3) / 0.3
		verdict.scale = Vector3.ONE * maxf(pop, 0.001)
	)


## "Un día de vibecoder: 9 h de prompts, 0 líneas": prompt bubbles fly out of a laptop,
## the line counter stays at 0.
func _clip_laptop() -> void:
	_box(Vector3(3.0, 0.1, 1.4), Vector3(0, 0, 0), WOOD)
	var lid := _laptop(Vector3(-0.2, 0.05, 0.1), 1.0)
	var mug := _cylinder(0.14, 0.3, Vector3(0.95, 0.2, 0.3), PINK)
	var steam: Array[MeshInstance3D] = []
	for k in 3:
		steam.append(_sphere(0.05, Vector3(0.95, 0.4, 0.3), Color(1, 1, 1, 0.8)))
	var bubbles: Array[Node3D] = []
	for k in 4:
		var bubble := Node3D.new()
		_stage.add_child(bubble)
		_box(Vector3(0.6, 0.22, 0.05), Vector3.ZERO, WHITE, bubble)
		for d in 3:
			_box(Vector3(0.06, 0.06, 0.02), Vector3(-0.15 + d * 0.15, 0, 0.03), DARK, bubble)
		bubbles.append(bubble)
	_label("líneas: 0", 56, Vector3(-0.2, 2.6, 0), Palette.BRAND_YELLOW)
	_animators.append(func(t: float) -> void:
		mug.rotation.y = t * 0.3
		lid.rotation.x = -1.75 + sin(t * 9.0) * 0.015
		for k in steam.size():
			var p: float = fposmod(t * 0.6 + k / 3.0, 1.0)
			steam[k].position = Vector3(0.95 + sin(t * 3.0 + k) * 0.05, 0.4 + p * 0.5, 0.3)
			steam[k].scale = Vector3.ONE * (1.0 - p)
		for k in bubbles.size():
			var p: float = fposmod(t * 0.35 + k * 0.25, 1.0)
			bubbles[k].position = Vector3(-0.2 + sin(k * 2.0 + t) * 0.5, 0.9 + p * 1.3, 0.3)
			bubbles[k].scale = Vector3.ONE * minf(p * 5.0, 1.0)
	)


## "Si tu app no tiene IA, ¿es una app?": a rocket labelled "IA" takes off again and again.
func _clip_rocket() -> void:
	_cylinder(0.7, 0.1, Vector3(0, 0, 0), Color(0.6, 0.6, 0.66))
	var rocket := Node3D.new()
	_stage.add_child(rocket)
	_cylinder(0.22, 0.8, Vector3(0, 0.55, 0), WHITE, rocket)
	_cone(0.22, 0.35, Vector3(0, 1.12, 0), Palette.STRESS_CRITICAL, rocket)
	for k in 3:
		var fin := _box(Vector3(0.05, 0.25, 0.25), Vector3.ZERO, CYAN, rocket)
		var a: float = TAU * k / 3.0
		fin.position = Vector3(cos(a) * 0.24, 0.25, sin(a) * 0.24)
		fin.rotation.y = -a
	var flame := _cone(0.16, 0.4, Vector3(0, -0.05, 0), Palette.BRAND_YELLOW, rocket)
	flame.rotation.x = PI
	_label("IA", 64, Vector3(0, 0.6, 0.24), DARK, rocket)
	var clouds: Array[MeshInstance3D] = []
	for k in 4:
		clouds.append(_sphere(0.14 + 0.03 * k, Vector3(-1.0 + k * 0.65, 0.1, -0.3), WHITE))
	_animators.append(func(t: float) -> void:
		var cycle: float = fmod(t, 4.0)
		var lift: float = maxf(cycle - 1.2, 0.0)
		rocket.position = Vector3(sin(t * 40.0) * (0.02 if cycle < 1.2 else 0.0), lift * lift * 0.6, 0)
		rocket.rotation.z = sin(t * 2.0) * 0.05
		flame.scale = Vector3(1.0, 0.6 + 0.4 * absf(sin(t * 25.0)), 1.0) * (1.0 if cycle > 0.9 else 0.4)
		for k in clouds.size():
			clouds[k].scale = Vector3.ONE * (1.0 + 0.8 * clampf(cycle - 1.2, 0.0, 1.0))
	)


## "ASMR: teclado mecánico a las 3 a. m.": keys pressed in a wave under the moon.
func _clip_keys() -> void:
	var board := _box(Vector3(2.4, 0.12, 1.1), Vector3(0, 0.2, 0.3), Color(0.25, 0.22, 0.32))
	board.rotation.x = 0.3
	var keys: Array[MeshInstance3D] = []
	for row in 3:
		for col in 6:
			var color: Color = Palette.BRAND_YELLOW if (row + col) % 4 == 0 else Color(0.93, 0.93, 1.0)
			var key := _box(Vector3(0.3, 0.12, 0.26), Vector3(-0.92 + col * 0.37, 0.12, -0.33 + row * 0.33), color, board)
			keys.append(key)
	var moon := _sphere(0.35, Vector3(1.2, 2.1, -1.5), Color(1.0, 0.94, 0.7))
	(moon.material_override as StandardMaterial3D).emission_enabled = true
	(moon.material_override as StandardMaterial3D).emission = Color(1.0, 0.9, 0.6)
	_label("3:00", 80, Vector3(-0.9, 2.0, -1.0), WHITE)
	_animators.append(func(t: float) -> void:
		for k in keys.size():
			var col: int = k % 6
			var row: int = floori(k / 6.0)
			var press: float = maxf(sin(t * 5.0 - col * 0.9 - row * 0.5), 0.0)
			keys[k].position.y = 0.12 - press * 0.07
		moon.rotation.y = t * 0.2
	)


# --- Props and primitives --------------------------------------------------------

## A laptop (base and lid). Returns the lid pivot.
func _laptop(pos: Vector3, size: float) -> Node3D:
	var laptop := Node3D.new()
	laptop.position = pos
	laptop.scale = Vector3.ONE * size
	_stage.add_child(laptop)
	_box(Vector3(1.4, 0.06, 0.9), Vector3(0, 0.03, 0), Color(0.79, 0.79, 0.83), laptop)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.06, -0.45)
	lid.rotation.x = -1.75
	laptop.add_child(lid)
	# The lid's local -Y faces the viewer once it stands up.
	_box(Vector3(1.4, 0.05, 0.9), Vector3(0, 0, 0.45), Color(0.79, 0.79, 0.83), lid)
	var screen := _box(Vector3(1.25, 0.02, 0.78), Vector3(0, -0.035, 0.45), DARK, lid)
	(screen.material_override as StandardMaterial3D).emission_enabled = true
	(screen.material_override as StandardMaterial3D).emission = Color(0.2, 0.25, 0.5)
	return lid


func _bug() -> Node3D:
	var bug := Node3D.new()
	_stage.add_child(bug)
	var body := _sphere(0.16, Vector3.ZERO, BUG_RED, bug)
	body.scale = Vector3(1.0, 0.7, 1.3)
	_sphere(0.09, Vector3(0, 0.02, 0.2), DARK, bug)
	for side in [-1.0, 1.0]:
		for k in 3:
			var leg := _box(Vector3(0.18, 0.03, 0.03), Vector3(side * 0.18, -0.06, -0.1 + k * 0.1), DARK, bug)
			leg.name = "Leg%d" % (k + (3 if side > 0 else 0))
	return bug


func _box(box_size: Vector3, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return _add_mesh(mesh, pos, color, parent)


func _sphere(radius: float, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return _add_mesh(mesh, pos, color, parent)


func _cylinder(radius: float, height: float, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	return _add_mesh(mesh, pos, color, parent)


func _cone(radius: float, height: float, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	return _add_mesh(mesh, pos, color, parent)


func _prism(prism_size: Vector3, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = prism_size
	return _add_mesh(mesh, pos, color, parent)


func _torus(radius: float, thickness: float, pos: Vector3, color: Color, parent: Node = null) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 12
	mesh.ring_segments = 4
	return _add_mesh(mesh, pos, color, parent)


func _label(text: String, font_size: int, pos: Vector3, color: Color = WHITE, parent: Node = null) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.009   # big letters, still readable once pixelated
	label.modulate = color
	label.outline_modulate = Palette.OUTLINE
	label.outline_size = 14
	label.position = pos
	(parent if parent != null else _stage).add_child(label)
	return label


func _add_mesh(mesh: Mesh, pos: Vector3, color: Color, parent: Node) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = mat
	(parent if parent != null else _stage).add_child(node)
	return node
