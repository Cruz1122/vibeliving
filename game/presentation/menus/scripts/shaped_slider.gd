extends HSlider
## Options slider (S2, 8/12): a thin dark pill track with quiet reference dots, a calm
## green fill that ends under the knob, and a knob that is a quick access figure
## (hud_quick_shape.gd): a soft rhombus at rest that rounds into a circle while the
## slider is hovered, focused or dragged. The value never moves the layout.
## Everything is drawn here; the theme boxes are only kept as an empty track (its
## margins give the height) and the shared thin focus ring.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")

## Side of the knob; the native grabber has the same size so the mouse maps exactly.
const KNOB: float = 26.0
const TRACK_HEIGHT: float = 6.0
const TRACK_COLOR := Color(0.055, 0.043, 0.09, 0.9)
const KNOB_COLOR := Color(0.953, 0.937, 0.973)
## Share of TEXT_MUTED in the fill: green, but as calm as the glass buttons.
const FILL_CALM: float = 0.25
const TICKS: int = 4
const HEAT_SPEED: float = 16.0

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value:
			_heat = _target_heat()
			queue_redraw()

var _heat: float = 0.0
var _hover: bool = false
var _dragging: bool = false


func _init() -> void:
	var track := StyleBoxFlat.new()  # invisible: only its margins (height) are used
	track.draw_center = false
	track.content_margin_top = 12.0
	track.content_margin_bottom = 12.0
	add_theme_stylebox_override(&"slider", track)
	var none := StyleBoxEmpty.new()
	add_theme_stylebox_override(&"grabber_area", none)
	add_theme_stylebox_override(&"grabber_area_highlight", none)
	# Transparent stand-in of the knob's size: the native slider maps the mouse with it.
	var empty := ImageTexture.create_from_image(Image.create(int(KNOB), int(KNOB), false, Image.FORMAT_RGBA8))
	add_theme_icon_override(&"grabber", empty)
	add_theme_icon_override(&"grabber_highlight", empty)
	add_theme_icon_override(&"grabber_disabled", empty)
	add_theme_constant_override(&"center_grabber", 0)
	add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(18, 4.0))
	focus_entered.connect(_wake)
	focus_exited.connect(_wake)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	drag_started.connect(_set_dragging.bind(true))
	drag_ended.connect(func(_changed: bool) -> void: _set_dragging(false))
	value_changed.connect(func(_v: float) -> void: queue_redraw())


## 0 (resting rhombus) to 1 (circle: hovered, focused or dragged).
func get_heat() -> float:
	return _heat


## Fill colour of the part up to the knob.
func get_fill_color() -> Color:
	var green: Color = Palette.BUTTON.lerp(Palette.BUTTON_HOVER, 0.5 * _heat)
	return green.lerp(Palette.TEXT_MUTED, FILL_CALM)


## Centre of the knob in local coordinates.
func get_knob_center() -> Vector2:
	var span: float = maxf(max_value - min_value, 0.0001)
	var ratio: float = clampf((value - min_value) / span, 0.0, 1.0)
	return Vector2(KNOB * 0.5 + ratio * maxf(size.x - KNOB, 0.0), size.y * 0.5)


func _wake() -> void:
	if reduce_motion or not is_inside_tree():
		_heat = _target_heat()
		queue_redraw()
		return
	set_process(true)


func _set_hover(value: bool) -> void:
	_hover = value
	_wake()


func _set_dragging(value: bool) -> void:
	_dragging = value
	_wake()


func _target_heat() -> float:
	return 1.0 if has_focus() or _hover or _dragging else 0.0


func _notification(what: int) -> void:
	# The hover fade only needs frames while it can be seen. Hover and focus changes
	# are missed while hidden, so showing the slider again snaps to the current state.
	if what != NOTIFICATION_ENTER_TREE and what != NOTIFICATION_READY and what != NOTIFICATION_VISIBILITY_CHANGED:
		return
	if not is_visible_in_tree():
		set_process(false)
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		_heat = _target_heat()
		queue_redraw()


func _process(delta: float) -> void:
	var target: float = _target_heat()
	_heat = lerpf(_heat, target, minf(1.0, delta * HEAT_SPEED))
	if absf(_heat - target) < 0.01:
		_heat = target
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if size.x < KNOB * 2.0 or size.y < 4.0:
		return
	var cy: float = size.y * 0.5
	var half: float = TRACK_HEIGHT * 0.5
	var left: float = KNOB * 0.5 - half
	var right: float = size.x - KNOB * 0.5 + half
	draw_style_box(_pill(TRACK_COLOR, Color(Palette.TEXT_MUTED, 0.14)), Rect2(left, cy - half, right - left, TRACK_HEIGHT))
	# Quiet reference dots at the quarters.
	for t in range(1, TICKS):
		var x: float = lerpf(KNOB * 0.5, size.x - KNOB * 0.5, float(t) / TICKS)
		draw_circle(Vector2(x, cy), 1.6, Color(Palette.TEXT_MUTED, 0.35), true, -1.0, true)
	var knob: Vector2 = get_knob_center()
	if knob.x > left + TRACK_HEIGHT:
		draw_style_box(_pill(get_fill_color(), Color(0, 0, 0, 0)), Rect2(left, cy - half, knob.x - left, TRACK_HEIGHT))
	_draw_knob(knob)


## The knob is a quick bar figure: a glass rim tinted with the fill and a light core,
## morphing from the rhombus (rest) to the circle (heat 1).
func _draw_knob(center: Vector2) -> void:
	var radius: float = KNOB * 0.5
	var outer: PackedVector2Array = QuickShape.morph_outline(QuickShape.Kind.RHOMBUS, QuickShape.Kind.CIRCLE, _heat, center, radius)
	var shadow := outer.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(0.0, 1.5)
	draw_colored_polygon(shadow, Color(Palette.OUTLINE, 0.5))
	draw_colored_polygon(outer, Color(get_fill_color(), 0.35 + 0.15 * _heat))
	var core: PackedVector2Array = QuickShape.morph_outline(QuickShape.Kind.RHOMBUS, QuickShape.Kind.CIRCLE, _heat, center, radius - 3.0)
	draw_colored_polygon(core, KNOB_COLOR)
	if _heat > 0.01:
		var halo: PackedVector2Array = QuickShape.morph_outline(QuickShape.Kind.RHOMBUS, QuickShape.Kind.CIRCLE, _heat, center, radius + 3.0)
		halo.append(halo[0])
		draw_polyline(halo, Color(get_fill_color(), 0.22 * _heat), 3.0, true)


## A capsule style box of the given colour and rim, used for the track and the fill.
func _pill(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(int(ceilf(TRACK_HEIGHT * 0.5)))
	box.corner_detail = 8
	box.set_border_width_all(1 if border.a > 0.0 else 0)
	box.border_color = border
	box.anti_aliasing = true
	return box
