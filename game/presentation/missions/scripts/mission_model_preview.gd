class_name MissionModelPreview
extends SubViewportContainer
## Small transparent 3D preview used beside the mission copy. It reuses the
## framing and lighting rules of the HUD quick-slot preview (same low-poly
## models, own world, orthographic camera, transparent background) without
## touching the HUD itself. The model is drawn once whenever it changes and then stays
## still, so the preview costs no 3D pass per frame (A22-008).

const FIT_RADIUS: float = 1.0
const FRAME_MARGIN: float = 1.1
const CAMERA_TILT: float = deg_to_rad(-18.0)
const CAMERA_DISTANCE: float = 4.0
const FLAT_RATIO: float = 0.6
const KEY_ROTATION := Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0.0)
const KEY_ENERGY: float = 0.7
const KEY_SPECULAR: float = 0.35
const RIM_ROTATION := Vector3(deg_to_rad(-25.0), deg_to_rad(150.0), 0.0)
const RIM_ENERGY: float = 1.1
const RIM_SPECULAR: float = 0.2
const AMBIENT := Color(1.0, 1.0, 1.0)
const AMBIENT_ENERGY: float = 0.42
const REFLECTION := Color(0.72, 0.72, 0.76)
const PREVIEW_SIZE: int = 128

var _viewport: SubViewport = null
var _spin: Node3D = null
var _fit: Node3D = null
var _camera: Camera3D = null
var _model: Resource = null
var _pending: Resource = null
var _reduce_motion := false
var _model_bounds := AABB()


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(112, 112)
	# stretch resizes the viewport with the container, which clears it: draw it again.
	resized.connect(_request_render)


func _ready() -> void:
	if _pending != null:
		var model := _pending
		_pending = null
		set_model(model)


func set_model(model: Resource) -> void:
	if not is_node_ready():
		_pending = model
		return
	if model != null and not is_valid_model(model):
		push_warning("MissionModelPreview: ignored a resource that is not a Mesh or a 3D scene.")
		model = null
	_model = model
	if _viewport == null:
		_build_viewport()
	if _fit == null:
		return
	for child in _fit.get_children():
		_fit.remove_child(child)
		child.queue_free()
	if model == null:
		_model_bounds = AABB()
		_request_render()
		return
	var node: Node3D
	if model is Mesh:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = model
		node = mesh_instance
	else:
		node = (model as PackedScene).instantiate() as Node3D
	if node == null:
		return
	_fit.add_child(node)
	_frame(node)
	_spin.rotation = Vector3.ZERO
	_request_render()


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled


func is_reduce_motion() -> bool:
	return _reduce_motion


func _notification(what: int) -> void:
	# SubViewportContainer switches its viewport back to UPDATE_ALWAYS whenever it is shown
	# or enters the tree; take that over again and draw one frame.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		_request_render()


## Draws the viewport once more (it goes back to UPDATE_DISABLED by itself).
func _request_render() -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func get_viewport_node() -> SubViewport:
	return _viewport


func get_spin() -> Node3D:
	return _spin


func get_model() -> Resource:
	return _model


func get_model_bounds() -> AABB:
	return _model_bounds


static func is_valid_model(model: Resource) -> bool:
	if model is Mesh:
		return true
	if model is PackedScene:
		var state: SceneState = (model as PackedScene).get_state()
		if state.get_node_count() == 0:
			return false
		return ClassDB.is_parent_class(state.get_node_type(0), &"Node3D")
	return false


func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "PreviewViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_viewport.size = Vector2i.ONE * PREVIEW_SIZE
	add_child(_viewport)
	_spin = Node3D.new()
	_spin.name = "Spin"
	_viewport.add_child(_spin)
	_fit = Node3D.new()
	_fit.name = "Fit"
	_spin.add_child(_fit)
	var key := DirectionalLight3D.new()
	key.name = "Key"
	key.rotation = KEY_ROTATION
	key.light_energy = KEY_ENERGY
	key.light_specular = KEY_SPECULAR
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.rotation = RIM_ROTATION
	rim.light_energy = RIM_ENERGY
	rim.light_specular = RIM_SPECULAR
	_viewport.add_child(rim)
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = _make_environment()
	var basis := Basis.from_euler(Vector3(CAMERA_TILT, 0.0, 0.0))
	_camera.transform = Transform3D(basis, basis.z * FIT_RADIUS * CAMERA_DISTANCE)
	_camera.size = FIT_RADIUS * 2.0 * FRAME_MARGIN
	_camera.near = FIT_RADIUS * (CAMERA_DISTANCE - 2.0)
	_camera.far = FIT_RADIUS * (CAMERA_DISTANCE + 2.0)
	_viewport.add_child(_camera)


func _frame(node: Node3D) -> void:
	var bounds := _bounds(node, Transform3D.IDENTITY)
	var radius: float = bounds.size.length() * 0.5
	if radius <= 0.0:
		_fit.transform = Transform3D.IDENTITY
		_model_bounds = AABB()
		return
	var orientation := Basis.IDENTITY
	if _lies_flat(bounds.size):
		orientation = Basis(Vector3.RIGHT, PI * 0.5)
	var fit_basis: Basis = orientation.scaled(Vector3.ONE * (FIT_RADIUS / radius))
	_fit.transform = Transform3D(fit_basis, -(fit_basis * bounds.get_center()))
	_model_bounds = _bounds(_fit, Transform3D.IDENTITY)


static func _lies_flat(size: Vector3) -> bool:
	return size.y <= minf(size.x, size.z) and size.y < maxf(size.x, size.z) * FLAT_RATIO


func _bounds(node: Node3D, parent_xform: Transform3D) -> AABB:
	var boxes: Array[AABB] = []
	_collect_bounds(node, parent_xform, boxes)
	if boxes.is_empty():
		return AABB()
	var merged: AABB = boxes[0]
	for box in boxes:
		merged = merged.merge(box)
	return merged


func _collect_bounds(node: Node3D, parent_xform: Transform3D, boxes: Array[AABB]) -> void:
	var xform: Transform3D = parent_xform * node.transform
	if node is VisualInstance3D:
		boxes.append(xform * (node as VisualInstance3D).get_aabb())
	for child in node.get_children():
		if child is Node3D:
			_collect_bounds(child, xform, boxes)


func _make_environment() -> Environment:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = REFLECTION
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.0
	return environment
