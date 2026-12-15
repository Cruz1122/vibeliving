extends TextureRect
## A small, slowly turning 3D view of one item, the same technique as the HUD quick slots
## (hud_quick_slot.gd, set_slot_preview): its own SubViewport with its own 3D world,
## orthographic camera and lights, a transparent background, and a framing that works
## for any scale or origin (the bounds are centered and scaled to a sphere of radius 1).
## The SubViewport exists only while a model is set. It renders once when the model (or
## its size) changes and then stays still; only a preview marked [member spinning] (the
## inventory's detail view of the selected item) turns, and it re-renders at SPIN_HZ at
## most, not every frame (A18-010).

const FIT_RADIUS: float = 1.0
const FRAME_MARGIN: float = 1.1
const CAMERA_TILT: float = deg_to_rad(-18.0)
const CAMERA_DISTANCE: float = 4.0
## Only explicitly marked flat items (the Papas bag) are stood up; furniture keeps its
## authored up direction.
const FLAT_RATIO: float = 0.6
## Lights as in the HUD: a front face gets about 1x its albedo; the rim outlines dark
## models (phone, vaper) against the dark slots.
const KEY_ROTATION := Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0.0)
const KEY_ENERGY: float = 0.7
const KEY_SPECULAR: float = 0.35
const RIM_ROTATION := Vector3(deg_to_rad(-25.0), deg_to_rad(150.0), 0.0)
const RIM_ENERGY: float = 1.1
const RIM_SPECULAR: float = 0.2
const AMBIENT_ENERGY: float = 0.42
const REFLECTION := Color(0.72, 0.72, 0.76)
## Most turn steps (and re-renders) per second of a spinning preview.
const SPIN_HZ: float = 12.0

## Side of the SubViewport in pixels.
var resolution: int = 96:
	set(value):
		resolution = value
		if _viewport != null:
			_viewport.size = Vector2i.ONE * resolution
			_request_render()
## Turn speed in rad/s. # PROVISIONAL (R5: inventory spin speed)
var spin_speed: float = 0.5
## Stops the turn (the reduce_motion option).
var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		_update_processing()
## True for the single preview that keeps turning (the selected item). The others render
## once per model and stay still.
var spinning: bool = false:
	set(value):
		spinning = value
		_update_processing()

var _model: Resource = null
var _stand_flat := false
var _viewport: SubViewport = null
var _spin: Node3D = null
var _fit: Node3D = null
var _spin_debt: float = 0.0


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## True when [param model] can be shown: a Mesh, or a PackedScene whose root is a Node3D.
static func is_valid_model(model: Resource) -> bool:
	if model is Mesh:
		return true
	if model is PackedScene:
		var state: SceneState = (model as PackedScene).get_state()
		return state.get_node_count() > 0 and ClassDB.is_parent_class(state.get_node_type(0), &"Node3D")
	return false


## Shows [param model] turning, or nothing with null (or an invalid model).
## [param stand_flat] stands a flat model upright, for products such as Papas.
func set_model(model: Resource, stand_flat: bool = false) -> void:
	if model != null and not is_valid_model(model):
		model = null
	if model == _model and stand_flat == _stand_flat:
		return
	_model = model
	_stand_flat = stand_flat
	if model == null:
		_free_viewport()
		return
	_ensure_viewport()
	for child in _fit.get_children():
		_fit.remove_child(child)
		child.queue_free()
	var node: Node3D
	if model is Mesh:
		var instance := MeshInstance3D.new()
		instance.mesh = model
		node = instance
	else:
		node = (model as PackedScene).instantiate() as Node3D
	_fit.add_child(node)
	_frame(node, _stand_flat)
	_spin.rotation = Vector3.ZERO
	_request_render()


func get_model() -> Resource:
	return _model


func has_model() -> bool:
	return _model != null


## Current turn in radians (tests).
func get_spin() -> float:
	return _spin.rotation.y if _spin != null else 0.0


func get_viewport_node() -> SubViewport:
	return _viewport


func _notification(what: int) -> void:
	# A hidden control still gets _process every frame, and READY turns it back on:
	# only run it while it can be seen.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_processing()


## Only a visible, spinning, moving preview asks for frames.
func _update_processing() -> void:
	set_process(spinning and not reduce_motion and _spin != null and is_visible_in_tree())


func _process(delta: float) -> void:
	if _spin == null:
		return
	_spin_debt += delta
	if _spin_debt < 1.0 / SPIN_HZ:
		return
	_spin.rotate_y(_spin_debt * spin_speed)
	_spin_debt = 0.0
	_request_render()


## Draws the viewport once more (it goes back to UPDATE_DISABLED by itself).
func _request_render() -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _ensure_viewport() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.name = "PreviewViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.size = Vector2i.ONE * resolution
	add_child(_viewport)
	_spin = Node3D.new()
	_spin.name = "Spin"
	_viewport.add_child(_spin)
	_fit = Node3D.new()
	_fit.name = "Fit"
	_spin.add_child(_fit)
	for data: Array in [["Key", KEY_ROTATION, KEY_ENERGY, KEY_SPECULAR], ["Rim", RIM_ROTATION, RIM_ENERGY, RIM_SPECULAR]]:
		var light := DirectionalLight3D.new()
		light.name = data[0]
		light.rotation = data[1]
		light.light_energy = data[2]
		light.light_specular = data[3]
		_viewport.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = REFLECTION
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera.environment = environment
	var basis := Basis.from_euler(Vector3(CAMERA_TILT, 0.0, 0.0))
	camera.transform = Transform3D(basis, basis.z * FIT_RADIUS * CAMERA_DISTANCE)
	camera.size = FIT_RADIUS * 2.0 * FRAME_MARGIN
	camera.near = FIT_RADIUS * (CAMERA_DISTANCE - 2.0)
	camera.far = FIT_RADIUS * (CAMERA_DISTANCE + 2.0)
	_viewport.add_child(camera)
	texture = _viewport.get_texture()
	_update_processing()


func _frame(node: Node3D, stand_flat: bool) -> void:
	var bounds: AABB = _bounds(node, Transform3D.IDENTITY)
	var radius: float = bounds.size.length() * 0.5
	if radius <= 0.0:
		_fit.transform = Transform3D.IDENTITY
		return
	var orientation := Basis.IDENTITY
	var s: Vector3 = bounds.size
	if stand_flat and s.y <= minf(s.x, s.z) and s.y < maxf(s.x, s.z) * FLAT_RATIO:
		orientation = Basis(Vector3.RIGHT, PI * 0.5)
	var fit_basis: Basis = orientation.scaled(Vector3.ONE * (FIT_RADIUS / radius))
	_fit.transform = Transform3D(fit_basis, -(fit_basis * bounds.get_center()))


func _bounds(node: Node3D, parent_xform: Transform3D) -> AABB:
	var xform: Transform3D = parent_xform * node.transform
	var merged := AABB()
	var first := true
	if node is VisualInstance3D:
		merged = xform * (node as VisualInstance3D).get_aabb()
		first = false
	for child in node.get_children():
		if child is Node3D:
			var box: AABB = _bounds(child, xform)
			if box.size != Vector3.ZERO or box.position != Vector3.ZERO:
				merged = box if first else merged.merge(box)
				first = false
	return merged


func _free_viewport() -> void:
	texture = null
	if _viewport != null:
		remove_child(_viewport)
		_viewport.queue_free()
	_viewport = null
	_spin = null
	_fit = null
	_update_processing()
