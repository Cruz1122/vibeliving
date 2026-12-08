extends HSlider
## Options slider without round pieces (user, 7/12 redesign): the track is a long
## glass bar with pointed ends, the filled part is green glass ending in a chevron and
## the knob is a glass rhombus that turns with the value. While the slider holds the
## focus the knob grows and morphs into a hexagon (the figures of the quick access,
## hud_quick_shape.gd). Everything is drawn here; the theme boxes are only kept as an
## empty track (its margins give the height) and the shared thin focus ring.

const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")

## Side of the knob; the native grabber has the same size so the mouse maps exactly.
const KNOB: float = 30.0
const TRACK_HEIGHT: float = 14.0
const TRACK_COLOR := Color(0.07, 0.05, 0.12, 0.9)
const KNOB_COLOR := Color(1.0, 0.973, 0.925)
const TICKS: int = 10
const HEAT_SPEED: float = 16.0

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value:
			_heat = _target_heat()
			queue_redraw()

var _heat: float = 0.0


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
	add_theme_stylebox_override(&"focus", MenuStyle.focus_ring(14, 6.0, true))
	focus_entered.connect(_wake)
	focus_exited.connect(_wake)
	value_changed.connect(func(_v: float) -> void: queue_redraw())


## 0 (resting) to 1 (focused): the knob size and figure follow it.
func get_heat() -> float:
	return _heat


## Fill colour of the part up to the knob.
func get_fill_color() -> Color:
	return Palette.BUTTON_HOVER if has_focus() else Palette.BUTTON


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


func _target_heat() -> float:
	return 1.0 if has_focus() else 0.0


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
	var tip: float = half
	var left: float = 2.0
	var right: float = size.x - 2.0
	var track := PackedVector2Array([
		Vector2(left, cy), Vector2(left + tip, cy - half), Vector2(right - tip, cy - half),
		Vector2(right, cy), Vector2(right - tip, cy + half), Vector2(left + tip, cy + half),
	])
	draw_colored_polygon(track, TRACK_COLOR)
	for t in range(1, TICKS):
		var x: float = lerpf(left + tip, right - tip, float(t) / TICKS)
		draw_line(Vector2(x, cy - half * 0.45), Vector2(x, cy + half * 0.45), Color(Palette.TEXT_MUTED, 0.14), 1.0)
	var knob: Vector2 = get_knob_center()
	var end: float = maxf(knob.x, left + tip + 1.0)
	var fill_color: Color = Palette.BUTTON.lerp(Palette.BUTTON_HOVER, _heat)
	var fill := PackedVector2Array([
		Vector2(left, cy), Vector2(left + tip, cy - half), Vector2(end, cy - half),
		Vector2(end + tip, cy), Vector2(end, cy + half), Vector2(left + tip, cy + half),
	])
	draw_colored_polygon(fill, Color(fill_color, 0.78))
	draw_colored_polygon(PackedVector2Array([fill[0], fill[1], fill[2], fill[3]]), Color(1, 1, 1, 0.12))
	var closed := track.duplicate()
	closed.append(track[0])
	draw_polyline(closed, Color(Palette.PANEL_BORDER.lightened(0.25 + 0.25 * _heat), 1.0), 2.0, true)
	_draw_knob(knob)


func _draw_knob(center: Vector2) -> void:
	var from: PackedFloat32Array = QuickShape.radii_of(QuickShape.Kind.RHOMBUS)
	var to: PackedFloat32Array = QuickShape.radii_of(QuickShape.Kind.HEXAGON)
	var span: float = maxf(max_value - min_value, 0.0001)
	# The knob turns a quarter turn across the range: it reads like a dial.
	var turn: float = (value - min_value) / span * PI * 0.5
	var radius: float = KNOB * 0.5 * (0.92 + 0.22 * _heat)
	var samples: int = from.size()
	var points := PackedVector2Array()
	for k in range(0, samples, 3):
		var angle: float = TAU * k / samples
		points.append(center + Vector2.from_angle(angle + turn) * lerpf(from[k], to[k], _heat) * radius)
	if _heat > 0.01:
		var glow := PackedVector2Array()
		for p in points:
			glow.append(center + (p - center) * 1.25)
		glow.append(glow[0])
		draw_polyline(glow, Color(Palette.BUTTON_HOVER, 0.35 * _heat), 3.0, true)
	var body: Color = KNOB_COLOR.lerp(Palette.TEXT, _heat)
	draw_colored_polygon(points, body)
	var below := PackedVector2Array([center + Vector2(-radius * 2.0, 1.0), center + Vector2(radius * 2.0, 1.0),
		center + Vector2(radius * 2.0, radius * 2.0), center + Vector2(-radius * 2.0, radius * 2.0)])
	for part in Geometry2D.intersect_polygons(points, below):
		if part.size() >= 3:
			draw_colored_polygon(part, Color(body.darkened(0.2), 0.7))
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Palette.OUTLINE, 2.0, true)
