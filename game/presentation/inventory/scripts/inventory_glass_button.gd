extends Button
## Inventory action button in the glass look of the HUD quick access: a translucent
## figure tinted with [member tint], a darker core, a light sheen on the upper half and a
## light rim, the text in white with the dark outline of the HUD balance. Each action
## gets its own figure ([member figure]) so they read apart at a glance. Hover, press
## and focus make the glass and the rim stronger; disabled fades it to neutral.
## The figure is drawn by a child behind the text (show_behind_parent), so the Button
## keeps its own text and keycaps; the focus ring follows the figure. Internal to inventory.tscn.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ShapeRing = preload("res://game/presentation/inventory/scripts/inventory_shape_ring.gd")
const ButtonMotion = preload("res://game/presentation/theme/scripts/button_motion.gd")

enum Figure {
	## Long hexagon with pointed ends.
	CHEVRON,
	## Octagon: a rectangle with straight cut corners.
	OCTAGON,
	## Rounded pill.
	CAPSULE,
}

const HEIGHT: float = 48.0
const PAD_H: int = 28
const OUTLINE_SIZE: int = 6
const FILL_ALPHA: float = 0.24
const FILL_ALPHA_HOT: float = 0.38
const RIM_ALPHA: float = 0.75
const RIM_ALPHA_HOT: float = 1.0
const DISABLED_ALPHA: float = 0.45
const SHEEN_ALPHA: float = 0.1
## Share of the height the pointed ends take (chevron); every figure is mirror
## symmetric left-right and top-bottom.
const TIP_SHARE: float = 0.42
## Share of the height cut off each corner of the octagon.
const CUT_SHARE: float = 0.3
const ARC_STEPS: int = 12
## A light band sweeps across the glass when the button is selected.
const SWEEP_TIME: float = 0.5
const SWEEP_WIDTH: float = 0.14
const SWEEP_SLANT: float = 0.35
const SWEEP_ALPHA: float = 0.32

var figure: Figure = Figure.CAPSULE:
	set(value):
		figure = value
		_glass.queue_redraw()
var tint: Color = QuickShape.NEUTRAL:
	set(value):
		tint = value
		_glass.queue_redraw()

var _glass: Control
var _motion: Node
var _sweep: float = -1.0
var _sweep_tween: Tween
## Stops the lift, the flash and the sweep.
var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if _motion != null:
			_motion.reduce_motion = value
var _ring: Control


func _init() -> void:
	custom_minimum_size.y = HEIGHT
	_glass = Control.new()
	_glass.name = "Glass"
	_glass.show_behind_parent = true
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass.draw.connect(_draw_glass)
	add_child(_glass)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = PAD_H
		box.content_margin_right = PAD_H
		add_theme_stylebox_override(state, box)
	# The focus ring follows the figure (inventory_shape_ring.gd), not the box.
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	_ring = ShapeRing.new()
	_ring.outline = get_outline
	add_child(_ring)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		add_theme_color_override(state, Palette.TEXT)
	add_theme_color_override(&"font_disabled_color", Palette.TEXT_MUTED)
	add_theme_color_override(&"font_outline_color", Palette.TRACK)
	add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	add_theme_font_size_override(&"font_size", UiTokens.BODY)
	for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		change.connect(_glass.queue_redraw)
	_motion = ButtonMotion.attach(self)
	mouse_entered.connect(_start_sweep)
	focus_entered.connect(_start_sweep)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		# disabled has no signal: the glass follows every redraw of the button.
		_glass.queue_redraw()


## The focus ring drawn along the figure (tests).
func get_focus_ring() -> Control:
	return _ring


## True while the light band crosses the glass (tests).
func is_sweeping() -> bool:
	return _sweep_tween != null and _sweep_tween.is_running()


func _start_sweep() -> void:
	if disabled or reduce_motion or not is_inside_tree() or is_sweeping():
		return
	_sweep_tween = create_tween()
	_sweep_tween.tween_method(func(v: float) -> void:
		_sweep = v
		_glass.queue_redraw(), -0.3, 1.3, SWEEP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sweep_tween.tween_callback(func() -> void:
		_sweep = -1.0
		_glass.queue_redraw())


## True while the glass shows its strong state (tests).
func is_hot() -> bool:
	return not disabled and (is_hovered() or has_focus() or button_pressed or get_draw_mode() == DRAW_PRESSED)


## Outline of the figure in local coordinates (tests and drawing).
func get_outline() -> PackedVector2Array:
	var inset: float = UiTokens.BORDER
	var rect := Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0)
	if rect.size.x <= 4.0 or rect.size.y <= 4.0:
		return PackedVector2Array()
	var h: float = rect.size.y
	var tip: float = h * TIP_SHARE
	var l: float = rect.position.x
	var r: float = rect.end.x
	var t: float = rect.position.y
	var b: float = rect.end.y
	var mid: float = t + h * 0.5
	match figure:
		Figure.CHEVRON:
			return PackedVector2Array([Vector2(l, mid), Vector2(l + tip, t), Vector2(r - tip, t),
				Vector2(r, mid), Vector2(r - tip, b), Vector2(l + tip, b)])
		Figure.OCTAGON:
			var cut: float = h * CUT_SHARE
			return PackedVector2Array([Vector2(l + cut, t), Vector2(r - cut, t), Vector2(r, t + cut),
				Vector2(r, b - cut), Vector2(r - cut, b), Vector2(l + cut, b), Vector2(l, b - cut), Vector2(l, t + cut)])
	var radius: float = h * 0.5
	var points := PackedVector2Array()
	for i in ARC_STEPS + 1:
		var angle: float = -PI * 0.5 + PI * i / ARC_STEPS
		points.append(Vector2(r - radius, mid) + Vector2(cos(angle), sin(angle)) * radius)
	for i in ARC_STEPS + 1:
		var angle: float = PI * 0.5 + PI * i / ARC_STEPS
		points.append(Vector2(l + radius, mid) + Vector2(cos(angle), sin(angle)) * radius)
	return points


func _draw_glass() -> void:
	var outline: PackedVector2Array = get_outline()
	if outline.size() < 3 or Geometry2D.triangulate_polygon(outline).is_empty():
		return
	var hot: bool = is_hot()
	var color: Color = QuickShape.NEUTRAL if disabled else tint
	var fade: float = DISABLED_ALPHA if disabled else 1.0
	_glass.draw_colored_polygon(outline, Color(color, (FILL_ALPHA_HOT if hot else FILL_ALPHA) * fade))
	# Glass depth: a darker band at the bottom and a light sheen on the upper half.
	var half := Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.5))
	var upper: Array[PackedVector2Array] = Geometry2D.intersect_polygons(outline, _rect_points(half))
	for part in upper:
		if part.size() >= 3:
			_glass.draw_colored_polygon(part, Color(1, 1, 1, SHEEN_ALPHA * fade))
	var low := Rect2(Vector2(0.0, size.y * 0.7), Vector2(size.x, size.y * 0.3))
	var lower: Array[PackedVector2Array] = Geometry2D.intersect_polygons(outline, _rect_points(low))
	for part in lower:
		if part.size() >= 3:
			_glass.draw_colored_polygon(part, Color(color.darkened(0.5), 0.14 * fade))
	if _sweep > -0.3 and _sweep < 1.3:
		var x: float = lerpf(0.0, size.x, _sweep)
		var w: float = size.x * SWEEP_WIDTH * 0.5
		var lean: float = size.y * SWEEP_SLANT
		var band := PackedVector2Array([Vector2(x - w + lean, 0.0), Vector2(x + w + lean, 0.0),
			Vector2(x + w - lean, size.y), Vector2(x - w - lean, size.y)])
		for part in Geometry2D.intersect_polygons(outline, band):
			if part.size() >= 3:
				_glass.draw_colored_polygon(part, Color(1, 1, 1, SWEEP_ALPHA))
	var rim: Color = color.lightened(0.35 if hot else 0.15)
	rim.a = (RIM_ALPHA_HOT if hot else RIM_ALPHA) * fade
	var closed := outline.duplicate()
	closed.append(outline[0])
	_glass.draw_polyline(closed, rim, UiTokens.BORDER, true)


func _rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
