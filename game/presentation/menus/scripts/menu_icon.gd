extends Control
## The menu's one icon set, drawn in code on a 0-1 square: play, gear, pad, save,
## home, exit, sound, display and access. menu_ring.gd draws its segments' icons with
## the same function, and the options page headers reuse it inside their category
## figure, so the whole menu speaks with one glyph style (flat, solid, with dark cuts
## where the shape needs a hole). No new art: this is the set the pause ring already
## shipped with.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## One of play, gear, pad, save, home, exit, sound, display, access.
@export var icon: StringName = &"play":
	set(value):
		icon = value
		queue_redraw()
@export var color: Color = Palette.TEXT:
	set(value):
		color = value
		queue_redraw()
## Draws a dark cut inside the glyph (gear hole, pad buttons, home door…).
@export var cut_color: Color = Color(Palette.OUTLINE, 0.9):
	set(value):
		cut_color = value
		queue_redraw()

## Radius of the glyph in this control, as a share of the smallest side.
const SHARE: float = 0.42


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if side < 2.0:
		return
	draw_icon(self, size * 0.5, side * SHARE, color, icon, cut_color)


## Flat glyph [param icon] centered on [param c], of radius about [param r].
static func draw_icon(canvas: CanvasItem, c: Vector2, r: float, col: Color, icon: StringName,
		cut: Color = Color(Palette.OUTLINE, 0.9)) -> void:
	match icon:
		&"play":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.7), c + Vector2(r * 0.8, 0), c + Vector2(-r * 0.55, r * 0.7)]), col)
		&"gear":
			for k in 8:
				var a: float = k * TAU / 8.0
				canvas.draw_circle(c + Vector2.from_angle(a) * r * 0.8, r * 0.22, col, true, -1.0, true)
			canvas.draw_circle(c, r * 0.72, col, true, -1.0, true)
			canvas.draw_circle(c, r * 0.28, cut, true, -1.0, true)
		&"pad":
			var body := Rect2(c - Vector2(r * 0.95, r * 0.5), Vector2(r * 1.9, r * 1.05))
			var box := StyleBoxFlat.new()
			box.bg_color = col
			box.set_corner_radius_all(int(r * 0.45))
			canvas.draw_style_box(box, body)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.08), Vector2(r * 0.46, r * 0.16)), cut)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.53, -r * 0.23), Vector2(r * 0.16, r * 0.46)), cut)
			canvas.draw_circle(c + Vector2(r * 0.42, -r * 0.08), r * 0.13, cut, true, -1.0, true)
			canvas.draw_circle(c + Vector2(r * 0.62, r * 0.12), r * 0.13, cut, true, -1.0, true)
		&"exit":
			canvas.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(-r * 0.8, r * 0.8), c + Vector2(0, r * 0.8)]), col, r * 0.18, true)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.14), c + Vector2(r * 0.35, -r * 0.14), c + Vector2(r * 0.35, -r * 0.42), c + Vector2(r * 0.9, 0), c + Vector2(r * 0.35, r * 0.42), c + Vector2(r * 0.35, r * 0.14), c + Vector2(-r * 0.25, r * 0.14)]), col)
		&"save":
			canvas.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.8), Vector2(r * 1.6, r * 1.6)), col)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.8), Vector2(r * 0.8, r * 0.55)), cut)
			canvas.draw_rect(Rect2(c + Vector2(r * 0.12, -r * 0.7), Vector2(r * 0.2, r * 0.35)), col)
		&"home":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.95, -r * 0.05), c + Vector2(r * 0.65, -r * 0.05), c + Vector2(r * 0.65, r * 0.8), c + Vector2(-r * 0.65, r * 0.8), c + Vector2(-r * 0.65, -r * 0.05), c + Vector2(-r * 0.95, -r * 0.05)]), col)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.55)), cut)
		&"sound":
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.4, -r * 0.3), c + Vector2(r * 0.1, -r * 0.8), c + Vector2(r * 0.1, r * 0.8), c + Vector2(-r * 0.4, r * 0.3), c + Vector2(-r * 0.85, r * 0.3)]), col)
			for k: float in [0.45, 0.8]:
				canvas.draw_arc(c + Vector2(r * 0.15, 0), r * k, -0.9, 0.9, 10, col, r * 0.14, true)
		&"display":
			var screen := StyleBoxFlat.new()
			screen.bg_color = col
			screen.set_corner_radius_all(int(r * 0.15))
			canvas.draw_style_box(screen, Rect2(c - Vector2(r * 0.95, r * 0.7), Vector2(r * 1.9, r * 1.2)))
			canvas.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.56), Vector2(r * 1.6, r * 0.92)), cut)
			canvas.draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.6), Vector2(r * 0.8, r * 0.16)), col)
		&"access":
			canvas.draw_circle(c + Vector2(0, -r * 0.62), r * 0.2, col, true, -1.0, true)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.25), c + Vector2(r * 0.75, -r * 0.25)]), col, r * 0.18, true)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.25), c + Vector2(0, r * 0.2)]), col, r * 0.2, true)
			canvas.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.45, r * 0.85), c + Vector2(0, r * 0.2), c + Vector2(r * 0.45, r * 0.85)]), col, r * 0.18, true)
