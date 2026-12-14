extends Control
## One rounded "app" tile of the title logo (GCD title mockup), drawn with shapes.
## The four tiles are generic parody icons for the in-game AI tools, not real logos.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

enum Kind { ROBOT, SPARKLE, OCTOPUS, CODE }

@export var kind: Kind = Kind.ROBOT:
	set(value):
		kind = value
		queue_redraw()
@export var tile_color: Color = Color(0.435, 0.839, 0.722):
	set(value):
		tile_color = value
		queue_redraw()

## Offset of this tile in the float/sway cycle, so the four tiles move out of step.
@export var phase: float = 0.0
## 0..1 intro "pop" scale, animated by the title screen.
@export var pop: float = 1.0:
	set(value):
		pop = value
		queue_redraw()
@export var reduce_motion: bool = false

const INK := Color(0.169, 0.157, 0.2)  # 2B2833, dark icon strokes

var _tile := StyleBoxFlat.new()
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _notification(what: int) -> void:
	# A hidden control still gets _process every frame, and READY turns it back on:
	# only run it while it can be seen.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	if reduce_motion:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r: float = minf(size.x, size.y)
	# Float up and down and sway around the tile center.
	var bob: float = 0.0 if reduce_motion else sin(_t * 1.8 + phase) * r * 0.06
	var sway: float = 0.0 if reduce_motion else sin(_t * 1.3 + phase * 1.7) * 0.09
	var center := Vector2(r, r) * 0.5
	var scale_now: float = maxf(pop, 0.001)
	draw_set_transform_matrix(Transform2D(sway, Vector2(scale_now, scale_now), 0.0, center + Vector2(0, bob)) * Transform2D(0.0, -center))
	_tile.bg_color = tile_color
	_tile.border_color = Palette.OUTLINE
	_tile.set_border_width_all(int(r * 0.05))
	_tile.set_corner_radius_all(int(r * 0.22))
	_tile.shadow_color = Color(Palette.OUTLINE, 0.5)
	_tile.shadow_offset = Vector2(0.0, r * 0.05)
	_tile.shadow_size = 1
	draw_style_box(_tile, Rect2(Vector2.ZERO, Vector2(r, r)))
	var c := Vector2(r, r) * 0.5
	match kind:
		Kind.ROBOT:
			_draw_robot(c, r)
		Kind.SPARKLE:
			_draw_sparkle(c, r)
		Kind.OCTOPUS:
			_draw_octopus(c, r)
		Kind.CODE:
			_draw_code(c, r)


func _draw_robot(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(0, -r * 0.18), c + Vector2(0, -r * 0.32), INK, r * 0.04)
	draw_circle(c + Vector2(0, -r * 0.34), r * 0.05, INK)
	var head := Rect2(c + Vector2(-r * 0.28, -r * 0.18), Vector2(r * 0.56, r * 0.4))
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.set_corner_radius_all(int(r * 0.1))
	draw_style_box(box, head)
	for side in [-1.0, 1.0]:
		draw_arc(c + Vector2(side * r * 0.12, r * 0.02), r * 0.06, PI, TAU, 8, tile_color, r * 0.035)
	draw_arc(c + Vector2(0, r * 0.08), r * 0.08, 0.2, PI - 0.2, 8, tile_color, r * 0.03)


func _draw_sparkle(c: Vector2, r: float) -> void:
	var big: float = r * 0.32
	var thin: float = r * 0.09
	var star := PackedVector2Array([
		c + Vector2(0, -big), c + Vector2(thin, -thin), c + Vector2(big, 0), c + Vector2(thin, thin),
		c + Vector2(0, big), c + Vector2(-thin, thin), c + Vector2(-big, 0), c + Vector2(-thin, -thin),
	])
	draw_colored_polygon(star, Color(0.357, 0.247, 0.769))
	for p in [Vector2(0.24, -0.24), Vector2(-0.26, 0.2), Vector2(0.22, 0.26)]:
		var q: Vector2 = c + p * r
		draw_line(q + Vector2(-r * 0.04, 0), q + Vector2(r * 0.04, 0), Color.WHITE, r * 0.02)
		draw_line(q + Vector2(0, -r * 0.04), q + Vector2(0, r * 0.04), Color.WHITE, r * 0.02)


func _draw_octopus(c: Vector2, r: float) -> void:
	var body := tile_color.darkened(0.2)
	for i in 4:
		var x: float = -r * 0.24 + i * r * 0.16
		draw_circle(c + Vector2(x, r * 0.2), r * 0.07, body)
	draw_circle(c + Vector2(0, -r * 0.02), r * 0.25, body)
	draw_rect(Rect2(c + Vector2(-r * 0.27, -r * 0.06), Vector2(r * 0.54, r * 0.05)), INK)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(c + Vector2(side * r * 0.14 - r * 0.11, -r * 0.06), Vector2(r * 0.22, r * 0.12)), INK)
	draw_arc(c + Vector2(0, r * 0.1), r * 0.05, 0.3, PI - 0.3, 6, INK, r * 0.02)


func _draw_code(c: Vector2, r: float) -> void:
	var green := Palette.BUTTON
	var wdt: float = r * 0.06
	draw_polyline(PackedVector2Array([c + Vector2(-r * 0.12, -r * 0.16), c + Vector2(-r * 0.28, 0), c + Vector2(-r * 0.12, r * 0.16)]), green, wdt)
	draw_polyline(PackedVector2Array([c + Vector2(r * 0.12, -r * 0.16), c + Vector2(r * 0.28, 0), c + Vector2(r * 0.12, r * 0.16)]), green, wdt)
	draw_line(c + Vector2(r * 0.06, -r * 0.2), c + Vector2(-r * 0.06, r * 0.2), green, wdt)
