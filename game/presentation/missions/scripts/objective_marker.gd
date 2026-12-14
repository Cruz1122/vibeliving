extends Control
## Objective marker (TUT-001): a ring over the current objective with its
## distance, or an arrow on the screen edge when the objective is off screen.
## It only paints what it receives through [method set_target]; the session
## projects the world point and decides when to show it.
##
## Fill the whole view (full-rect anchors); it never takes the mouse.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Ring radius at ui_scale 1, in pixels. # PROVISIONAL (R5: marker size)
const BASE_RADIUS := 14.0
## Distance kept from the screen edge by the off-screen arrow, at ui_scale 1.
const BASE_EDGE_MARGIN := 36.0
## Pulse of the ring: amplitude and beats per second. Off with reduce_motion.
const PULSE_AMOUNT := 0.12
const PULSE_HZ := 1.2
const COLOR := Palette.BRAND_YELLOW
const OUTLINE := Palette.OUTLINE

var _showing := false
var _on_screen := false
var _target := Vector2.ZERO
var _distance := 0.0
var _ui_scale := 1.0
var _reduce_motion := false
var _time := 0.0
var _label: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_label = Label.new()
	_label.name = "Distance"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override(&"font_color", Palette.TEXT)
	_label.add_theme_color_override(&"font_outline_color", OUTLINE)
	_label.add_theme_constant_override(&"outline_size", 4)
	_label.visible = false
	add_child(_label)
	set_process(false)


## Shows the marker toward [param screen_position] (viewport pixels). With
## [param on_screen] false it becomes an arrow on the nearest edge. The session
## calls this every frame, so an unchanged target and label cost nothing.
func set_target(screen_position: Vector2, on_screen: bool, distance: float) -> void:
	var moved := not _showing or on_screen != _on_screen or not screen_position.is_equal_approx(_target)
	_showing = true
	_target = screen_position
	_on_screen = on_screen
	_distance = maxf(distance, 0.0)
	var text := get_distance_text()
	if not moved and text == _label.text:
		return
	_label.text = text
	_label.visible = true
	_layout_label()
	set_process(not _reduce_motion)
	queue_redraw()


func clear_target() -> void:
	_showing = false
	_label.visible = false
	set_process(false)
	queue_redraw()


func set_ui_scale(factor: float) -> void:
	_ui_scale = clampf(factor, 0.5, 3.0)
	_label.add_theme_font_size_override(&"font_size", roundi(16.0 * _ui_scale))
	_layout_label()
	queue_redraw()


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled
	if enabled:
		_time = 0.0
	set_process(_showing and not enabled)
	queue_redraw()


func is_showing() -> bool:
	return _showing


func is_edge_arrow() -> bool:
	return _showing and not _on_screen


## Where the ring or the arrow is drawn, always inside the view.
func get_marker_position() -> Vector2:
	var rect := Rect2(Vector2.ZERO, size)
	if _on_screen:
		var inset := get_marker_radius()
		return _target.clamp(rect.position + Vector2.ONE * inset, rect.end - Vector2.ONE * inset)
	var margin := BASE_EDGE_MARGIN * _ui_scale
	var center := rect.get_center()
	var direction := _target - center
	if direction.length_squared() < 0.0001:
		direction = Vector2.DOWN
	var half := rect.size / 2.0 - Vector2.ONE * margin
	var scale_x := half.x / absf(direction.x) if absf(direction.x) > 0.0001 else INF
	var scale_y := half.y / absf(direction.y) if absf(direction.y) > 0.0001 else INF
	return center + direction * minf(scale_x, scale_y)


## Angle of the off-screen arrow in radians (0 = right, -PI/2 = up).
func get_arrow_angle() -> float:
	return (_target - size / 2.0).angle()


func get_distance_text() -> String:
	return "%d m" % roundi(_distance)


func get_marker_radius() -> float:
	return BASE_RADIUS * _ui_scale


## 1.0 at rest; breathes around it unless reduce_motion is on.
func get_pulse_scale() -> float:
	if _reduce_motion:
		return 1.0
	return 1.0 + PULSE_AMOUNT * sin(_time * TAU * PULSE_HZ)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_label()


func _draw() -> void:
	if not _showing:
		return
	var at := get_marker_position()
	var radius := get_marker_radius() * get_pulse_scale()
	if _on_screen:
		draw_circle(at, radius + 2.0 * _ui_scale, OUTLINE, false, 4.0 * _ui_scale, true)
		draw_circle(at, radius, COLOR, false, 3.0 * _ui_scale, true)
		draw_circle(at, 3.0 * _ui_scale, COLOR, true, -1.0, true)
		return
	var angle := get_arrow_angle()
	var tip := at + Vector2.from_angle(angle) * radius
	var left := at + Vector2.from_angle(angle + 2.5) * radius
	var right := at + Vector2.from_angle(angle - 2.5) * radius
	var points := PackedVector2Array([tip, left, at, right])
	draw_colored_polygon(points, COLOR)
	points.append(tip)
	draw_polyline(points, OUTLINE, 2.0 * _ui_scale, true)


func _layout_label() -> void:
	if _label == null or not _showing:
		return
	_label.reset_size()
	var at := get_marker_position()
	var below := Vector2(-_label.size.x / 2.0, get_marker_radius() + 4.0 * _ui_scale)
	var spot := at + below
	_label.position = spot.clamp(Vector2.ZERO, (size - _label.size).max(Vector2.ZERO))
