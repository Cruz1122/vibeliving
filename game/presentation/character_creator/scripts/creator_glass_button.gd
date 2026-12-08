extends Button
## Glass geometric icon button for «Crea tu personaje» matching the HUD balance / quick
## access visual language (hud_quick_shape.gd + inventory_shape_ring.gd): a translucent
## rounded hexagon (morphing to a glowing circle when toggled on) with tinted rim, top
## sheen and gentle spin, with the icon staying upright inside.

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ShapeRing := preload("res://game/presentation/inventory/scripts/inventory_shape_ring.gd")
const ButtonMotion := preload("res://game/presentation/theme/scripts/button_motion.gd")

var idle_tint: Color = QuickShape.NEUTRAL:
	set(value):
		idle_tint = value
		_sync_shape()
var active_tint: Color = Palette.BUTTON:
	set(value):
		active_tint = value
		_sync_shape()
var idle_kind: int = QuickShape.Kind.HEXAGON:
	set(value):
		idle_kind = value
		_sync_shape()
var active_kind: int = QuickShape.Kind.CIRCLE:
	set(value):
		active_kind = value
		_sync_shape()
## Optional solid color dot drawn centered inside the glass figure (hair color swatches).
var has_swatch: bool = false:
	set(value):
		has_swatch = value
		if _swatch != null:
			_swatch.queue_redraw()
var swatch_color: Color = Color.WHITE:
	set(value):
		swatch_color = value
		if _swatch != null:
			_swatch.queue_redraw()
var spin_direction: float = 1.0:
	set(value):
		spin_direction = value
		if _shape != null:
			_shape.spin_direction = value
var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if _shape != null:
			_shape.reduce_motion = value
		if _motion != null:
			_motion.reduce_motion = value

var _shape: Control
var _swatch: Control
var _ring: Control
var _motion: Node


func _init() -> void:
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text = ""
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_shape = QuickShape.new()
	_shape.name = "Shape"
	_shape.show_behind_parent = true
	_shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shape.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shape.border_width = UiTokens.BORDER
	add_child(_shape)

	_swatch = Control.new()
	_swatch.name = "Swatch"
	_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swatch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_swatch.draw.connect(_draw_swatch)
	add_child(_swatch)

	_ring = ShapeRing.new()
	_ring.outline = _shape.get_outline
	add_child(_ring)

	_motion = ButtonMotion.attach(self)
	for sig: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		sig.connect(_sync_shape)
	toggled.connect(func(_on: bool) -> void: _sync_shape())


func _ready() -> void:
	_shape.spin_direction = spin_direction
	_shape.reduce_motion = reduce_motion
	_motion.reduce_motion = reduce_motion
	_sync_shape(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and _shape != null:
		_sync_shape()


## Syncs glass tint, selected glow and hexagon/circle morph with the button state.
func refresh_visual(animate: bool = true) -> void:
	_sync_shape(animate)


## Underlying HudQuickShape control (for tests).
func get_shape() -> Control:
	return _shape


## Shape-following focus ring (for tests).
func get_focus_ring() -> Control:
	return _ring


func _sync_shape(animate: bool = true) -> void:
	if _shape == null:
		return
	var chosen: bool = toggle_mode and button_pressed
	var hot: bool = not disabled and (chosen or is_hovered() or has_focus() or get_draw_mode() == DRAW_PRESSED)
	_shape.tint = active_tint if chosen else idle_tint
	_shape.selected = hot
	var target_kind: int = active_kind if chosen else idle_kind
	if _shape.kind != target_kind:
		_shape.set_kind(target_kind, animate and is_inside_tree())
	if _swatch != null:
		_swatch.queue_redraw()


func _draw_swatch() -> void:
	if not has_swatch:
		return
	var side: float = minf(size.x, size.y)
	if side < 4.0:
		return
	var c: Vector2 = size * 0.5
	var chosen: bool = toggle_mode and button_pressed
	var r: float = side * (0.27 if chosen else 0.24)
	_swatch.draw_circle(c, r + 1.5, Color(Palette.OUTLINE, 0.55), true, -1.0, true)
	_swatch.draw_circle(c, r, swatch_color, true, -1.0, true)
	if chosen:
		_swatch.draw_arc(c, r + 2.0, 0.0, TAU, 28, Palette.TEXT, 1.8, true)
