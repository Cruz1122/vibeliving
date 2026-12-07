extends Control
## One quick access slot (new design of the user, 7/12): a figure of its own (diamond,
## hexagon, circle, triangle or pentagon, see hud_quick_shape.gd) holds the drawn icon or
## the spinning 3D model; the name sits below the figure; the key number and, for
## consumables, the units left are small badges on the edge of the figure.
## The selected slot grows its figure to SELECTED_SCALE (120 %) from its center with a
## short tween, and its outline turns to the thin light line (TEXT_MUTED, 2 px). The
## slot itself keeps its size: room for the growth is reserved around the figure, so the
## other slots never move and nothing overlaps. Badges follow the grown edge without
## scaling, so their text stays crisp. Internal to hud_quick_access.tscn.
## Team decision of 1/12: a slot with a model shows it spinning slowly in its own small
## SubViewport (own 3D world, camera and light). Without a model it keeps the drawn icon,
## and no SubViewport exists, so only occupied slots render.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
## Slot cell: figure side, room above it for the growth and the name row below.
const SIZE := Vector2(148, 188)
const SHAPE_SIDE: float = 120.0
const SHAPE_TOP: float = 12.0
const NAME_TOP: float = 154.0
const NAME_HEIGHT: float = 32.0
const SELECTED_SCALE: float = 1.2
const GROW_TIME: float = 0.16
const BORDER: int = UiTokens.BORDER
const BADGE_BORDER: int = UiTokens.BORDER_THIN
const BADGE_PAD_H: int = UiTokens.SPACE_2
## Badges sit where a ray from the content center meets the outline.
const NUMBER_DIRECTION := Vector2(-1.0, -1.0)
const COUNT_DIRECTION := Vector2(1.0, 1.0)
const EMPTY_ALPHA: float = 0.45
## Fallbacks used until the HUD applies its style.
const DEFAULT_RESOLUTION: int = 96
const DEFAULT_SPIN: float = 0.6
## Framing of the preview, the same for any model whatever its scale or origin: its
## bounds are centered on the spin pivot and scaled to a bounding sphere of radius 1;
## the orthographic camera frames that sphere with a margin, so it never clips while
## spinning. The camera looks down a little.
const FIT_RADIUS: float = 1.0
const FRAME_MARGIN: float = 1.1
const CAMERA_TILT: float = deg_to_rad(-18.0)
const CAMERA_DISTANCE: float = 4.0
## Models show their +Z face first (R3 convention: screens and labels face +Z). A model
## lying flat (its height under this share of its longest side, and its smallest side)
## is stood up so its top face, where the print is, looks at the camera.
const FLAT_RATIO: float = 0.6
## Light: a front face gets about 1x its albedo (key + ambient), so the colors of the
## model read as they are, neither burnt nor darkened. Soft highlights keep glossy
## screens from turning white; the background color only feeds the reflections of
## metals (the viewport stays transparent).
const KEY_ROTATION := Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0.0)
const KEY_ENERGY: float = 0.7
const KEY_SPECULAR: float = 0.35
## A rim light from behind outlines dark models (the black phone and vaper) against the
## dark slot; it never reaches the faces turned to the camera, so their color stays.
const RIM_ROTATION := Vector3(deg_to_rad(-25.0), deg_to_rad(150.0), 0.0)
const RIM_ENERGY: float = 1.1
const RIM_SPECULAR: float = 0.2
const AMBIENT := Color(1.0, 1.0, 1.0)
const AMBIENT_ENERGY: float = 0.42
const REFLECTION := Color(0.72, 0.72, 0.76)

@export var slot_id: StringName = &""
@export var display_name: String = ""
@export var icon_kind: HudIcon.Kind = HudIcon.Kind.PHONE
## Figure of the slot (sketch of 7/12: keys 1-5 are diamond, hexagon, circle, triangle,
## pentagon).
@export var shape: QuickShape.Kind = QuickShape.Kind.DIAMOND
## Consumables show how many units are left.
@export var consumable: bool = false

var _number: int = 0
var _count: int = 0
var _selected: bool = false
var _grow: float = 1.0
var _grow_tween: Tween = null
var _style: HudStyle
var _model: Resource = null
var _viewport: SubViewport = null
var _spin: Node3D = null
var _camera: Camera3D = null
var _fit: Node3D = null
var _model_bounds: AABB = AABB()

@onready var _shape: QuickShape = $Shape
@onready var _number_label: Label = $Number
@onready var _count_label: Label = $Count
@onready var _icon: Control = $Shape/Icon
@onready var _preview: TextureRect = $Shape/Preview
@onready var _name_label: Label = $Name


func _ready() -> void:
	_icon.kind = icon_kind
	_shape.kind = shape
	_name_label.text = display_name
	_shape.fill_color = Palette.HUD_PANEL
	_shape.border_width = BORDER
	_number_label.add_theme_stylebox_override(&"normal", _make_badge())
	_count_label.add_theme_stylebox_override(&"normal", _make_badge())
	resized.connect(_layout)
	if _model != null:
		_build_preview(_model)
	_grow = SELECTED_SCALE if _selected else 1.0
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


## Marks the slot: its figure grows to SELECTED_SCALE from its center (a short tween,
## instant with reduce_motion or before the slot is in the tree) and its outline turns
## light. The slot keeps its size.
func set_selected(selected: bool) -> void:
	if selected == _selected:
		return
	_selected = selected
	var target: float = SELECTED_SCALE if selected else 1.0
	if _grow_tween != null:
		_grow_tween.kill()
		_grow_tween = null
	if not is_inside_tree() or not is_node_ready() or (_style != null and _style.reduce_motion):
		_grow = target
	else:
		_grow_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_grow_tween.tween_method(_set_grow, _grow, target, GROW_TIME)
	_refresh()


func is_selected() -> bool:
	return _selected


func get_number_text() -> String:
	return _number_label.text


func get_name_text() -> String:
	return _name_label.text


func get_count_text() -> String:
	return _count_label.text


## Figure of the slot (tests and R5 review).
func get_shape_kind() -> QuickShape.Kind:
	return shape


## Current scale of the figure: 1.0, SELECTED_SCALE once selected, or in between while
## it grows (tests).
func get_shape_scale() -> float:
	return _grow


## Outline color of the figure: TEXT_MUTED when selected, PANEL_BORDER otherwise (tests).
func get_outline_color() -> Color:
	return _shape.border_color


## Outline width of the figure on screen, in pixels (tests).
func get_outline_width() -> float:
	return _shape.border_width


## Fill color of the figure (tests).
func get_fill_color() -> Color:
	return _shape.fill_color


## The figure node, for tests that measure where the icon and badges go.
func get_shape_node() -> Control:
	return _shape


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


## Model shown in the slot, or null (tests).
func get_preview_model() -> Resource:
	return _model


## Bounds of the framed model in the space of its spinning pivot (tests).
func get_preview_model_bounds() -> AABB:
	return _model_bounds


## Center of the model's bounds inside its spinning pivot; ~zero when framed (tests).
func get_preview_model_center() -> Vector3:
	return _model_bounds.get_center()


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
		_fit = Node3D.new()
		_fit.name = "Fit"
		_spin.add_child(_fit)
		var light := DirectionalLight3D.new()
		light.name = "Key"
		light.rotation = KEY_ROTATION
		light.light_energy = KEY_ENERGY
		light.light_specular = KEY_SPECULAR
		_viewport.add_child(light)
		var rim := DirectionalLight3D.new()
		rim.name = "Rim"
		rim.rotation = RIM_ROTATION
		rim.light_energy = RIM_ENERGY
		rim.light_specular = RIM_SPECULAR
		_viewport.add_child(rim)
		_camera = Camera3D.new()
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.environment = _make_environment()
		var basis := Basis.from_euler(Vector3(CAMERA_TILT, 0.0, 0.0))
		_camera.transform = Transform3D(basis, basis.z * FIT_RADIUS * CAMERA_DISTANCE)
		_camera.size = FIT_RADIUS * 2.0 * FRAME_MARGIN
		_camera.near = FIT_RADIUS * (CAMERA_DISTANCE - 2.0)
		_camera.far = FIT_RADIUS * (CAMERA_DISTANCE + 2.0)
		_viewport.add_child(_camera)
		_preview.texture = _viewport.get_texture()
	for child in _fit.get_children():
		_fit.remove_child(child)
		child.queue_free()
	var node: Node3D
	if model is Mesh:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = model
		node = mesh_instance
	else:
		node = (model as PackedScene).instantiate() as Node3D
	_fit.add_child(node)
	_frame(node)
	_spin.rotation = Vector3.ZERO


## Centers [param node] on the spin pivot, stands it up if it lies flat and scales it to
## the fixed frame of the camera.
func _frame(node: Node3D) -> void:
	var bounds: AABB = _bounds(node, Transform3D.IDENTITY)
	var radius: float = bounds.size.length() * 0.5
	if radius <= 0.0:
		_fit.transform = Transform3D.IDENTITY
		_model_bounds = AABB()
		return
	var orientation := Basis.IDENTITY
	if _lies_flat(bounds.size):
		orientation = Basis(Vector3.RIGHT, PI * 0.5)  # its top (+Y) turns to the camera (+Z)
	var fit_basis: Basis = orientation.scaled(Vector3.ONE * (FIT_RADIUS / radius))
	_fit.transform = Transform3D(fit_basis, -(fit_basis * bounds.get_center()))
	_model_bounds = _bounds(_fit, Transform3D.IDENTITY)


static func _lies_flat(size: Vector3) -> bool:
	return size.y <= minf(size.x, size.z) and size.y < maxf(size.x, size.z) * FLAT_RATIO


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
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = REFLECTION
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.tonemap_exposure = 1.0
	return environment


func _free_preview() -> void:
	if _viewport != null:
		_preview.texture = null
		remove_child(_viewport)
		_viewport.queue_free()
	_viewport = null
	_spin = null
	_fit = null
	_camera = null
	_model_bounds = AABB()


func _resolution() -> int:
	return _style.quick_preview_resolution if _style != null else DEFAULT_RESOLUTION


func _refresh() -> void:
	if not is_node_ready():
		return
	_number_label.text = str(_number)
	_count_label.text = "x%d" % _count if consumable else ""
	_count_label.visible = consumable
	var shown: bool = _model != null
	_icon.visible = not shown
	_preview.visible = shown
	var alpha: float = EMPTY_ALPHA if consumable and _count == 0 else 1.0
	_icon.modulate.a = alpha
	_preview.modulate.a = alpha
	custom_minimum_size = SIZE
	_shape.border_color = Palette.TEXT_MUTED if _selected else Palette.PANEL_BORDER
	(_number_label.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color = _shape.border_color
	(_count_label.get_theme_stylebox(&"normal") as StyleBoxFlat).border_color = _shape.border_color
	_layout()


func _set_grow(value: float) -> void:
	_grow = value
	_layout()


## Places the figure centered in its cell, the icon or model inside it, the badges on its
## (grown) edge and the name row below the room reserved for the growth.
func _layout() -> void:
	if not is_node_ready():
		return
	var side: float = SHAPE_SIDE
	_shape.size = Vector2.ONE * side
	_shape.position = Vector2((size.x - side) * 0.5, SHAPE_TOP)
	_shape.pivot_offset = _shape.size * 0.5
	_shape.scale = Vector2.ONE * _grow
	_shape.queue_redraw()
	var content: Rect2 = _shape.get_content_rect()
	for node: Control in [_icon, _preview]:
		node.position = content.position
		node.size = content.size
	_name_label.position = Vector2(0.0, NAME_TOP)
	_name_label.size = Vector2(size.x, NAME_HEIGHT)
	_place_badge(_number_label, NUMBER_DIRECTION)
	_place_badge(_count_label, COUNT_DIRECTION)


## Centers [param badge] on the edge of the grown figure, unscaled.
func _place_badge(badge: Label, direction: Vector2) -> void:
	var badge_size: Vector2 = badge.get_combined_minimum_size()
	badge_size.x = maxf(badge_size.x, badge_size.y)
	badge.size = badge_size
	var pivot: Vector2 = _shape.pivot_offset
	var edge: Vector2 = pivot + (_shape.get_edge_point(direction) - pivot) * _grow
	badge.position = (_shape.position + edge - badge_size * 0.5).round()


## Badge: opaque track color so it covers the outline under it, a hairline border in the
## outline color and a pill shape.
func _make_badge() -> StyleBoxFlat:
	var badge := StyleBoxFlat.new()
	badge.bg_color = Palette.TRACK
	badge.border_color = Palette.PANEL_BORDER
	badge.set_border_width_all(BADGE_BORDER)
	badge.set_corner_radius_all(64)
	badge.content_margin_left = BADGE_PAD_H
	badge.content_margin_right = BADGE_PAD_H
	badge.content_margin_top = 1
	badge.content_margin_bottom = 1
	badge.anti_aliasing = true
	return badge
