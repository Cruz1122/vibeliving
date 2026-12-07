extends Control
## Placeholder vector icons drawn in code for the HUD status row and the quick access.
## Each one has its own silhouette, so it reads without color.
## PROVISIONAL (R5: HUD icons): replace with final icon art when it exists.

enum Kind { CLOCK, COIN, PHONE, VAPER, PAPAS, SPEEDMIN, HUMAN, SLEEP_LOCK, BILL, FURNITURE, EMPTY }

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CIRCLE_POINTS: int = 40

@export var kind: Kind = Kind.CLOCK:
	set(value):
		kind = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()

var _scale: float = 1.0
var _origin: Vector2 = Vector2.ZERO


func _draw() -> void:
	# Every icon is drawn in a 0-1 square, centered in the control.
	_scale = minf(size.x, size.y)
	_origin = (size - Vector2(_scale, _scale)) * 0.5
	draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))
	match kind:
		Kind.CLOCK:
			_draw_clock()
		Kind.COIN:
			_draw_coin()
		Kind.PHONE:
			_draw_phone()
		Kind.VAPER:
			_draw_vaper()
		Kind.PAPAS:
			_draw_papas()
		Kind.SPEEDMIN:
			_draw_speedmin()
		Kind.HUMAN:
			_draw_human()
		Kind.SLEEP_LOCK:
			_draw_sleep_lock()
		Kind.BILL:
			_draw_bill()
		Kind.FURNITURE:
			draw_rect(Rect2(0.12, 0.24, 0.76, 0.55), color, false, 0.06)
			draw_line(Vector2(0.12, 0.40), Vector2(0.88, 0.40), color, 0.06)
			draw_line(Vector2(0.46, 0.41), Vector2(0.54, 0.41), color, 0.12)


func _draw_clock() -> void:
	draw_circle(Vector2(0.5, 0.5), 0.46, color, true)
	draw_circle(Vector2(0.5, 0.5), 0.36, Palette.OUTLINE, true)
	draw_line(Vector2(0.5, 0.5), Vector2(0.5, 0.24), color, 0.09)
	draw_line(Vector2(0.5, 0.5), Vector2(0.7, 0.6), color, 0.09)


func _draw_coin() -> void:
	draw_circle(Vector2(0.5, 0.5), 0.46, color, true)
	draw_circle(Vector2(0.5, 0.5), 0.34, Palette.OUTLINE, true)
	draw_circle(Vector2(0.5, 0.5), 0.29, color, true)
	# An "L" for lucas.
	draw_line(Vector2(0.44, 0.32), Vector2(0.44, 0.68), Palette.OUTLINE, 0.09)
	draw_line(Vector2(0.4, 0.64), Vector2(0.62, 0.64), Palette.OUTLINE, 0.09)


func _draw_bill() -> void:
	# A banknote (not a coin): a second bill behind it, an inner frame, a round seal
	# with an "L" for lucas and two corner marks.
	draw_set_transform(_origin + Vector2(0.5, 0.5) * _scale, -0.12, Vector2(_scale, _scale))
	draw_rect(Rect2(-0.4, -0.3, 0.86, 0.5), color.darkened(0.35))
	draw_rect(Rect2(-0.46, -0.22, 0.92, 0.52), color)
	draw_rect(Rect2(-0.4, -0.16, 0.8, 0.4), Palette.OUTLINE, false, 0.035)
	draw_circle(Vector2(0.0, 0.04), 0.13, Palette.OUTLINE, true)
	draw_line(Vector2(-0.03, -0.04), Vector2(-0.03, 0.11), color, 0.045)
	draw_line(Vector2(-0.05, 0.09), Vector2(0.06, 0.09), color, 0.045)
	draw_circle(Vector2(-0.29, -0.05), 0.04, Palette.OUTLINE, true)
	draw_circle(Vector2(0.29, 0.13), 0.04, Palette.OUTLINE, true)
	draw_set_transform(_origin, 0.0, Vector2(_scale, _scale))


func _draw_phone() -> void:
	draw_rect(Rect2(0.28, 0.06, 0.44, 0.88), color)
	draw_rect(Rect2(0.33, 0.16, 0.34, 0.62), Palette.OUTLINE)
	draw_circle(Vector2(0.5, 0.86), 0.04, Palette.OUTLINE, true)
	for y in 3:
		draw_rect(Rect2(0.38, 0.24 + y * 0.16, 0.24, 0.07), color)


func _draw_vaper() -> void:
	# Slanted body, mouthpiece and puffs.
	draw_line(Vector2(0.2, 0.92), Vector2(0.56, 0.4), color, 0.2)
	draw_line(Vector2(0.56, 0.4), Vector2(0.64, 0.28), color, 0.11)
	draw_line(Vector2(0.28, 0.8), Vector2(0.36, 0.69), Palette.OUTLINE, 0.08)
	draw_circle(Vector2(0.72, 0.18), 0.1, color, true)
	draw_circle(Vector2(0.86, 0.26), 0.07, color, true)
	draw_circle(Vector2(0.87, 0.1), 0.06, color, true)


func _draw_papas() -> void:
	# Bag of chips: crimped top and bottom, a chip on the front.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.18, 0.06), Vector2(0.82, 0.06), Vector2(0.77, 0.5),
		Vector2(0.82, 0.94), Vector2(0.18, 0.94), Vector2(0.23, 0.5),
	]), color)
	draw_line(Vector2(0.2, 0.18), Vector2(0.8, 0.18), Palette.OUTLINE, 0.04)
	draw_line(Vector2(0.2, 0.82), Vector2(0.8, 0.82), Palette.OUTLINE, 0.04)
	draw_set_transform(_origin + Vector2(0.5, 0.5) * _scale, -0.5, Vector2(_scale, _scale * 0.7))
	draw_circle(Vector2.ZERO, 0.2, Palette.OUTLINE, true)
	draw_arc(Vector2.ZERO, 0.12, 0.2, PI - 0.2, 10, color, 0.04)


func _draw_speedmin() -> void:
	# Drink can with a lightning bolt.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.32, 0.05), Vector2(0.68, 0.05), Vector2(0.76, 0.16), Vector2(0.76, 0.84),
		Vector2(0.68, 0.95), Vector2(0.32, 0.95), Vector2(0.24, 0.84), Vector2(0.24, 0.16),
	]), color)
	draw_line(Vector2(0.24, 0.17), Vector2(0.76, 0.17), Palette.OUTLINE, 0.04)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.57, 0.26), Vector2(0.34, 0.56), Vector2(0.48, 0.56),
		Vector2(0.43, 0.82), Vector2(0.66, 0.48), Vector2(0.52, 0.48),
	]), Palette.OUTLINE)


func _draw_human() -> void:
	# Packed meal in an "executive" box: a lid and a necktie.
	draw_rect(Rect2(0.1, 0.2, 0.8, 0.74), color)
	draw_rect(Rect2(0.04, 0.1, 0.92, 0.16), color)
	draw_line(Vector2(0.06, 0.28), Vector2(0.94, 0.28), Palette.OUTLINE, 0.04)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.42, 0.36), Vector2(0.58, 0.36), Vector2(0.54, 0.46), Vector2(0.46, 0.46),
	]), Palette.OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.46, 0.49), Vector2(0.54, 0.49), Vector2(0.6, 0.74), Vector2(0.5, 0.86), Vector2(0.4, 0.74),
	]), Palette.OUTLINE)


func _draw_sleep_lock() -> void:
	# Crescent moon: only sleeping resumes the clock.
	var moon: Array[PackedVector2Array] = Geometry2D.clip_polygons(
		_circle(Vector2(0.48, 0.52), 0.44), _circle(Vector2(0.68, 0.4), 0.36))
	for part in moon:
		draw_colored_polygon(part, color)


func _circle(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		points.append(center + Vector2.from_angle(TAU * i / CIRCLE_POINTS) * radius)
	return points
