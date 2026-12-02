extends PanelContainer
## One quick access slot: key number, icon or 3D model, name and, for consumables, the
## units left. The selected slot is taller, has a thick border and a marker on top, so it
## reads without color. Internal to hud_quick_access.tscn.
## Team decision of 1/12: a slot with a model shows it spinning slowly in its own small
## SubViewport (own 3D world, camera and light). Without a model it keeps the drawn icon,
## and no SubViewport exists, so only occupied slots render.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const SIZE := Vector2(140, 140)
const SELECTED_LIFT: float = 14.0
const MARKER := Vector2(34, 18)
const CORNER: int = 14
const PADDING: float = 8.0
const BORDER: int = 2
const SELECTED_BORDER: int = 5
const EMPTY_ALPHA: float = 0.45
## Fallbacks used until the HUD applies its style.
const DEFAULT_RESOLUTION: int = 96
const DEFAULT_SPIN: float = 0.6
## Camera of the preview: looks down a little, orthographic, framed on the model's
## bounding sphere so it never clips while spinning.
const CAMERA_TILT: float = deg_to_rad(-18.0)
const FRAME_MARGIN: float = 1.08
const LIGHT_ROTATION := Vector3(-0.8, 0.6, 0.0)
const AMBIENT := Color(0.62, 0.6, 0.7)

@export var slot_id: StringName = &""
@export var display_name: String = ""
@export var icon_kind: HudIcon.Kind = HudIcon.Kind.PHONE
## Consumables show how many units are left.
@export var consumable: bool = false

var _number: int = 0
var _count: int = 0
var _selected: bool = false
var _style: HudStyle
var _model: Resource = null
var _viewport: SubViewport = null
var _spin: Node3D = null
var _camera: Camera3D = null
var _model_center: Vector3 = Vector3.ZERO

@onready var _number_label: Label = $List/Top/Number
@onready var _count_label: Label = $List/Top/Count
@onready var _icon: Control = $List/Icon
@onready var _preview: TextureRect = $List/Preview
@onready var _name_label: Label = $List/Name


func _ready() -> void:
	_icon.kind = icon_kind
	_name_label.text = display_name
	if _model != null:
		_build_preview(_model)
	_refresh()


func apply_style(style: HudStyle) -> void:
	_style = style
	if _viewport != null:
		_viewport.size = Vector2i.ONE * _resolution()


func set_number(number: int) -> void:
	_number = number
	_refresh()


func set_count(count: int) -> void:
	_count = maxi(count, 0)
	_refresh()


func get_count() -> int:
	return _count


func set_selected(selected: bool) -> void:
	_selected = selected
	_refresh()


func is_selected() -> bool:
	return _selected


func is_marker_visible() -> bool:
	return _selected


func get_number_text() -> String:
	return _number_label.text


func get_name_text() -> String:
	return _name_label.text


func get_count_text() -> String:
	return _count_label.text


## True when [param model] can be shown: a Mesh, or a PackedScene whose root is a Node3D.
static func is_valid_model(model: Resource) -> bool:
	if model is Mesh:
		return true
	if model is PackedScene:
		var state: SceneState = (model as PackedScene).get_state()
		if state.get_node_count() == 0:
			return false
		return ClassDB.is_parent_class(state.get_node_type(0), &"Node3D")
	return false


## Shows [param model] (a valid model, see [method is_valid_model]) spinning in the slot,
## or the drawn icon again with null.
func set_preview(model: Resource) -> void:
	_model = model
	if not is_node_ready():
		return
	if model == null:
		_free_preview()
	else:
		_build_preview(model)
	_refresh()


func has_preview() -> bool:
	return _model != null


## Current spin of the model, in radians (tests).
func get_preview_spin() -> float:
	return _spin.rotation.y if _spin != null else 0.0


## Center of the model's bounds inside its spinning pivot; ~zero when framed (tests).
func get_preview_model_center() -> Vector3:
	return _model_center


func _process(delta: float) -> void:
	if _spin == null or (_style != null and _style.reduce_motion):
		return
	_spin.rotate_y(delta * (_style.quick_preview_spin_speed if _style != null else DEFAULT_SPIN))


func _build_preview(model: Resource) -> void:
	if _viewport == null:
		_viewport = SubViewport.new()
		_viewport.name = "PreviewViewport"
		_viewport.own_world_3d = true
		_viewport.transparent_bg = true
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		_viewport.size = Vector2i.ONE * _resolution()
		add_child(_viewport)
		_spin = Node3D.new()
		_spin.name = "Spin"
		_viewport.add_child(_spin)
		var light := DirectionalLight3D.new()
		light.rotation = LIGHT_ROTATION
		_viewport.add_child(light)
		_camera = Camera3D.new()
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.environment = _make_environment()
		_viewport.add_child(_camera)
		_preview.texture = _viewport.get_texture()
	for child in _spin.get_children():
		_spin.remove_child(child)
		child.queue_free()
	var node: Node3D
	if model is Mesh:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = model
		node = mesh_instance
	else:
		node = (model as PackedScene).instantiate() as Node3D
	_spin.add_child(node)
	_frame(node)


## Centers [param node] on the spin pivot and fits the camera to its bounding sphere.
func _frame(node: Node3D) -> void:
	var bounds: AABB = _bounds(node, Transform3D.IDENTITY)
	node.position -= bounds.get_center()
	_model_center = _bounds(node, Transform3D.IDENTITY).get_center()
	var radius: float = maxf(bounds.size.length() * 0.5, 0.01)
	_camera.size = radius * 2.0 * FRAME_MARGIN
	_camera.near = radius * 0.1
	_camera.far = radius * 10.0
	var basis := Basis.from_euler(Vector3(CAMERA_TILT, 0.0, 0.0))
	_camera.transform = Transform3D(basis, basis.z * radius * 4.0)


## Merged bounds of every visual inside [param node], in the space of its parent.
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
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT
	return environment


func _free_preview() -> void:
	if _viewport != null:
		_preview.texture = null
		remove_child(_viewport)
		_viewport.queue_free()
	_viewport = null
	_spin = null
	_camera = null
	_model_center = Vector3.ZERO


func _resolution() -> int:
	return _style.quick_preview_resolution if _style != null else DEFAULT_RESOLUTION


func _refresh() -> void:
	if not is_node_ready():
		return
	_number_label.text = str(_number)
	_count_label.text = "x%d" % _count if consumable else ""
	var shown: bool = _model != null
	_icon.visible = not shown
	_preview.visible = shown
	var alpha: float = EMPTY_ALPHA if consumable and _count == 0 else 1.0
	_icon.modulate.a = alpha
	_preview.modulate.a = alpha
	custom_minimum_size = SIZE + (Vector2(0.0, SELECTED_LIFT) if _selected else Vector2.ZERO)
	add_theme_stylebox_override(&"panel", _make_panel())
	queue_redraw()


func _make_panel() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Palette.PANEL if _selected else Palette.HUD_PANEL
	panel.border_color = Palette.BRAND_YELLOW if _selected else Palette.PANEL_BORDER
	panel.set_border_width_all(SELECTED_BORDER if _selected else BORDER)
	panel.set_corner_radius_all(CORNER)
	panel.set_content_margin_all(PADDING)
	return panel


func _draw() -> void:
	if not _selected:
		return
	# Marker pointing at the slot; it stays in the space the bar reserves on top.
	var tip := Vector2(size.x * 0.5, -4.0)
	var points := PackedVector2Array([
		tip + Vector2(-MARKER.x * 0.5, -MARKER.y), tip + Vector2(MARKER.x * 0.5, -MARKER.y), tip,
	])
	draw_colored_polygon(points, Palette.BRAND_YELLOW)
	points.append(points[0])
	draw_polyline(points, Palette.OUTLINE, 3.0, true)
