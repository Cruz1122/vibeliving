extends Control
## Flat low-poly "purple bedroom" behind the title screen, drawn with simple shapes
## so the scene needs no image assets (GCD title mockup: window at night, shelf,
## checklist frame, bed, desk and a ceiling lamp). Decorative only.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const WALL_TOP := Color(0.239, 0.18, 0.337)      # 3D2E56
const WALL_BOTTOM := Palette.BACKGROUND          # 2E2340
const CEILING := Color(0.165, 0.122, 0.235)      # 2A1F3C
const NIGHT := Color(0.153, 0.2, 0.388)          # 273363
const CITY := Color(0.098, 0.106, 0.239)         # 191B3D
const WOOD := Color(0.392, 0.235, 0.204)         # 643C34
const WOOD_DARK := Color(0.29, 0.169, 0.161)     # 4A2B29
const BED := Color(0.196, 0.204, 0.4)            # 323466
const LAMP := Color(1.0, 0.851, 0.541)           # FFD98A


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	# Wall gradient, drawn as horizontal bands (cheap and resolution independent).
	var bands: int = 24
	for i in bands:
		var t: float = float(i) / float(bands - 1)
		draw_rect(Rect2(0.0, h * i / bands, w, h / bands + 1.0), WALL_TOP.lerp(WALL_BOTTOM, t))
	# Ceiling and lamp glow.
	draw_rect(Rect2(0.0, 0.0, w, h * 0.07), CEILING)
	for r in [0.24, 0.17, 0.11]:
		draw_circle(Vector2(w * 0.5, h * 0.05), h * r, Color(LAMP, 0.05))
	draw_rect(Rect2(w * 0.44, h * 0.02, w * 0.12, h * 0.055), LAMP)
	draw_rect(Rect2(w * 0.44, h * 0.065, w * 0.12, h * 0.012), Color(LAMP.darkened(0.25)))
	# Window at night with a city silhouette (left).
	var win := Rect2(w * 0.05, h * 0.12, w * 0.15, h * 0.38)
	draw_rect(win.grow(h * 0.014), WOOD_DARK)
	draw_rect(win, NIGHT)
	var blocks: Array = [[0.0, 0.55, 0.18], [0.16, 0.35, 0.2], [0.34, 0.62, 0.16], [0.5, 0.45, 0.22], [0.7, 0.3, 0.3]]
	for b in blocks:
		var bx: float = win.position.x + win.size.x * b[0]
		var by: float = win.position.y + win.size.y * b[1]
		draw_rect(Rect2(bx, by, win.size.x * b[2], win.end.y - by), CITY)
	draw_rect(Rect2(win.position.x + win.size.x * 0.48, win.position.y, h * 0.012, win.size.y), WOOD_DARK)
	# Shelf with books and a box (right).
	var shelf_y: float = h * 0.3
	draw_rect(Rect2(w * 0.82, shelf_y, w * 0.18, h * 0.02), WOOD)
	draw_rect(Rect2(w * 0.84, shelf_y - h * 0.09, w * 0.06, h * 0.09), Color(0.137, 0.11, 0.173))
	var book_colors: Array[Color] = [Color(0.5, 0.29, 0.31), Color(0.36, 0.25, 0.42), Color(0.6, 0.4, 0.3)]
	for i in book_colors.size():
		draw_rect(Rect2(w * (0.915 + i * 0.022), shelf_y - h * (0.12 - i * 0.012), w * 0.018, h * (0.12 - i * 0.012)), book_colors[i])
	# Checklist frame.
	var frame := Rect2(w * 0.87, h * 0.38, w * 0.09, h * 0.18)
	draw_rect(frame.grow(h * 0.01), WOOD_DARK)
	draw_rect(frame, Color(0.78, 0.71, 0.75))
	for i in 2:
		var row_y: float = frame.position.y + frame.size.y * (0.3 + i * 0.35)
		draw_rect(Rect2(frame.position.x + frame.size.x * 0.12, row_y - h * 0.015, h * 0.03, h * 0.03), Color(0.25, 0.2, 0.3))
		draw_rect(Rect2(frame.position.x + frame.size.x * 0.45, row_y - h * 0.005, frame.size.x * 0.42, h * 0.01), Color(0.25, 0.2, 0.3))
	# Bed (left) and desk (bottom).
	draw_rect(Rect2(0.0, h * 0.64, w * 0.2, h * 0.16), BED)
	draw_rect(Rect2(w * 0.02, h * 0.6, w * 0.1, h * 0.06), Color(0.6, 0.6, 0.72))
	draw_rect(Rect2(0.0, h * 0.8, w * 0.21, h * 0.04), WOOD_DARK)
	draw_rect(Rect2(0.0, h * 0.86, w, h * 0.14), WOOD)
	draw_rect(Rect2(0.0, h * 0.86, w, h * 0.012), WOOD.lightened(0.15))
	# Chair silhouette (right).
	draw_rect(Rect2(w * 0.83, h * 0.58, w * 0.1, h * 0.28), Color(0.2, 0.17, 0.26))
	# Yellow "spark" strokes around the logo (GCD mockup).
	var spark := Palette.BRAND_YELLOW
	var stroke: float = h * 0.009
	for side in [-1.0, 1.0]:
		var origin := Vector2(w * 0.5 + side * w * 0.215, h * 0.2)
		for angle in [-0.5, 0.0, 0.5]:
			var dir := Vector2(side * cos(angle + PI * 0.25), -sin(angle + PI * 0.25))
			draw_line(origin + dir * h * 0.02, origin + dir * h * 0.065, spark, stroke)
