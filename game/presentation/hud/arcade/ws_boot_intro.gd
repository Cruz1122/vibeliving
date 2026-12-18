extends Control
## Power-on intro of the Waste Station console: a faceted low-poly recycling bin spins in and
## settles, the extruded «WASTE STATION» wordmark rises under it and a cyan-to-purple light
## sweeps across, in time with the boot chime (about 2.5 s). Then it fades to the catalog.
## Everything is 3D built from primitives in its own world; nothing is drawn in 2D.
## Any key, button or click skips it. With reduce_motion it is a short fade of the still logo.
## Internal to hud/ (owned by waste_station_screen.gd).

## The intro ended (by itself or skipped) and faded out. Emitted once.
signal finished()

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const WORD_FONT: Font = preload("res://game/presentation/menus/assets/fonts/fredoka_bold.tres")
## Same night blue as the catalog behind it, so the fade hides no seam.
const BACKGROUND := Color(0.043, 0.051, 0.086)
const CONSOLE_WHITE := Color(0.93, 0.93, 0.96)
const SWEEP_START := Color(0.133, 0.827, 0.933)  # cyan
const SWEEP_END := Color(0.639, 0.533, 0.937)    # purple, the sparkle tile
const BIN_GREEN := Color(0.298, 0.765, 0.353)
const DURATION := 2.5
const FADE_OUT := 0.3
const SKIP_FADE := 0.15
const REDUCED_FADE := 0.3

## Turns the spin, the rise and the sweep into a plain fade of the still logo.
var reduce_motion: bool = false

var _emblem: Node3D
var _word: Node3D
var _sweep: OmniLight3D
var _tween: Tween
var _done: bool = false
var _leaving: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


## Starts the intro. Call once, after adding it to the tree.
func play() -> void:
	if reduce_motion:
		_settle()
		modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(self, "modulate:a", 1.0, REDUCED_FADE)
		_tween.tween_property(self, "modulate:a", 0.0, REDUCED_FADE)
		_tween.tween_callback(_finish)
		return
	_emblem.scale = Vector3.ONE * 0.01
	_emblem.rotation = Vector3(0.0, -TAU, 0.0)
	_word.position.y -= 0.5
	_word.scale = Vector3(1.0, 0.01, 1.0)
	var word_y := _word.position.y + 0.5
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_emblem, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_emblem, "rotation:y", 0.35, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_word, "position:y", word_y, 0.6).set_delay(0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_word, "scale", Vector3.ONE, 0.45).set_delay(0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sweep, "position:x", 4.5, 0.9).set_delay(1.2).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_sweep, "light_color", SWEEP_END, 0.9).set_delay(1.2)
	_tween.tween_property(_sweep, "light_energy", 6.0, 0.3).set_delay(1.2)
	_tween.tween_property(_emblem, "rotation:y", 0.0, 0.8).set_delay(1.4).set_trans(Tween.TRANS_SINE)
	_tween.chain().tween_property(self, "modulate:a", 0.0, FADE_OUT).set_delay(maxf(DURATION - 2.2 - FADE_OUT, 0.0))
	_tween.chain().tween_callback(_finish)


## Jumps to the end with a quick fade. Safe to call more than once.
func skip() -> void:
	if _done or _leaving:
		return
	_leaving = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, SKIP_FADE)
	_tween.tween_callback(_finish)


## Ends now, without the fade (the player opened something else).
func finish_now() -> void:
	if _tween != null:
		_tween.kill()
	_finish()


func is_done() -> bool:
	return _done


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		accept_event()
		skip()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _settle() -> void:
	_emblem.scale = Vector3.ONE
	_emblem.rotation = Vector3(0.0, 0.35, 0.0)
	_sweep.position.x = 1.5
	_sweep.light_energy = 4.0


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = BACKGROUND
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var container := SubViewportContainer.new()
	container.name = "View3D"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.physics_object_picking = false
	container.add_child(viewport)
	var world := Node3D.new()
	world.name = "World"
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(world)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.42, 0.6)
	environment.ambient_light_energy = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 0.15, 6.2)
	camera.fov = 40.0
	world.add_child(camera)
	camera.look_at(Vector3(0.0, -0.1, 0.0))
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	key.light_energy = 1.1
	world.add_child(key)
	_sweep = OmniLight3D.new()
	_sweep.name = "Sweep"
	_sweep.position = Vector3(-4.5, -0.6, 1.6)
	_sweep.omni_range = 4.0
	_sweep.light_color = SWEEP_START
	_sweep.light_energy = 0.0
	world.add_child(_sweep)

	_emblem = _build_bin()
	_emblem.position = Vector3(0.0, 0.55, 0.0)
	world.add_child(_emblem)
	_word = _build_word()
	_word.position = Vector3(0.0, -1.05, 0.0)
	world.add_child(_word)


## A faceted six-sided bin with a lid and a three-arrow loop on its front.
func _build_bin() -> Node3D:
	var emblem := Node3D.new()
	emblem.name = "Emblem"
	var body := CylinderMesh.new()
	body.top_radius = 0.62
	body.bottom_radius = 0.5
	body.height = 1.1
	body.radial_segments = 6
	body.rings = 1
	var shell := _mesh("Body", _faceted(body), CONSOLE_WHITE, Vector3.ZERO)
	shell.rotation.y = PI / 6.0  # A flat face, not an edge, looks at the camera.
	emblem.add_child(shell)
	var lid := CylinderMesh.new()
	lid.top_radius = 0.6
	lid.bottom_radius = 0.7
	lid.height = 0.16
	lid.radial_segments = 6
	lid.rings = 1
	var cover := _mesh("Lid", _faceted(lid), BIN_GREEN, Vector3(0.0, 0.63, 0.0))
	cover.rotation.y = PI / 6.0
	emblem.add_child(cover)
	var handle := BoxMesh.new()
	handle.size = Vector3(0.36, 0.08, 0.14)
	emblem.add_child(_mesh("Handle", handle, BIN_GREEN, Vector3(0.0, 0.75, 0.0)))
	var loop := Node3D.new()
	loop.name = "Loop"
	loop.position = Vector3(0.0, 0.02, 0.5)
	emblem.add_child(loop)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.23
	ring.rings = 6
	ring.ring_segments = 4
	var hoop := _mesh("Ring", _faceted(ring), BIN_GREEN, Vector3.ZERO)
	hoop.rotation.x = PI / 2.0
	_glow(hoop)
	loop.add_child(hoop)
	# Three arrowheads chase each other clockwise around the ring: the recycling loop.
	for index in 3:
		var angle := PI / 2.0 - TAU * index / 3.0 - 0.45
		var at := Vector3(cos(angle), sin(angle), 0.04) * Vector3(0.2, 0.2, 1.0)
		var tangent := Vector2(sin(angle), -cos(angle))
		var arrow := PrismMesh.new()
		arrow.size = Vector3(0.17, 0.15, 0.07)
		var tip := _mesh("Arrow%d" % index, arrow, BIN_GREEN, at)
		tip.rotation.z = atan2(-tangent.x, tangent.y)
		_glow(tip)
		loop.add_child(tip)
	return emblem


func _glow(instance: MeshInstance3D) -> void:
	var material := instance.get_surface_override_material(0) as StandardMaterial3D
	material.emission_enabled = true
	material.emission = BIN_GREEN
	material.emission_energy_multiplier = 0.6


func _build_word() -> Node3D:
	var word := Node3D.new()
	word.name = "Wordmark"
	var text := TextMesh.new()
	text.text = "WASTE STATION"
	text.font = WORD_FONT
	text.font_size = 72
	text.pixel_size = 0.009
	text.depth = 0.12
	text.curve_step = 1.5
	word.add_child(_mesh("Word", text, CONSOLE_WHITE, Vector3.ZERO))
	return word


## Flat-shaded copy of a primitive: one normal per triangle, so the facets read as low poly.
static func _faceted(source: PrimitiveMesh) -> ArrayMesh:
	var arrays := source.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out_vertices := PackedVector3Array()
	var out_normals := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot(normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]) < 0.0:
			normal = -normal
		for vertex in [a, b, c]:
			out_vertices.append(vertex)
			out_normals.append(normal)
	var flat := []
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX] = out_vertices
	flat[Mesh.ARRAY_NORMAL] = out_normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, flat)
	return mesh


func _mesh(mesh_name: String, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic_specular = 0.6
	instance.set_surface_override_material(0, material)
	return instance
