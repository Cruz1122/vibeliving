extends Button
## Home-screen app icon: rounded tile with a drawn parody glyph, the app name below
## and an optional unread badge. Focus is a thin light outline and the badge uses the
## action green (shared palette of 2/12); the tile and its glyph are the app icon.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

const TILE_SIZE := 124.0
const LABEL_SIZE := 24
const TILE_COLORS: Dictionary[StringName, Color] = {
	&"crews": Color(0.933, 0.937, 1.0),        # EEF0FF lavender (the glyph carries the color)
	&"chateo": Color(0.13, 0.72, 0.79),         # 22B8C9 teal, Mensajes (generic messages)
	&"linkedout": Palette.SLEEP,                # 2F80ED blue
	&"scrolltok": Color(0.09, 0.09, 0.12),      # near black
	&"stopify": Palette.BUTTON,                 # 4CC35A green
	&"linterna": Palette.BRAND_YELLOW,          # FFC629 warm light
}

var app_id: StringName = &""
var badge: int = 0:
	set(value):
		badge = maxi(value, 0)
		queue_redraw()

var _tile := StyleBoxFlat.new()
var _focus_box := StyleBoxFlat.new()
var _badge_box := StyleBoxFlat.new()


func setup(id: StringName, display_name: String) -> void:
	app_id = id
	name = "%sIcon" % display_name
	text = ""
	tooltip_text = display_name
	set_meta(&"display_name", display_name)
	queue_redraw()


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(170, 180)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_tile.set_corner_radius_all(30)
	_tile.border_color = Palette.OUTLINE
	_tile.set_border_width_all(5)
	_tile.shadow_color = Color(Palette.OUTLINE, 0.6)
	_tile.shadow_offset = Vector2(0, 5)
	_tile.shadow_size = 1
	_focus_box.draw_center = false
	_focus_box.border_color = Palette.TEXT_MUTED
	_focus_box.set_border_width_all(UiTokens.BORDER)
	_focus_box.set_corner_radius_all(36)
	_badge_box.bg_color = Palette.BUTTON
	_badge_box.border_color = Palette.BUTTON
	_badge_box.set_border_width_all(0)
	_badge_box.set_corner_radius_all(UiTokens.RADIUS_L)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var lift: float = -4.0 if is_hovered() else 0.0
	var tile_rect := Rect2(Vector2((size.x - TILE_SIZE) * 0.5, 8.0 + lift), Vector2(TILE_SIZE, TILE_SIZE))
	_tile.bg_color = TILE_COLORS.get(app_id, Palette.PANEL)
	draw_style_box(_tile, tile_rect)
	if has_focus():
		draw_style_box(_focus_box, tile_rect.grow(7.0))
	_draw_glyph(tile_rect)
	var font: Font = get_theme_font(&"font", &"Label")
	var display_name: String = get_meta(&"display_name", "")
	var font_size: int = LABEL_SIZE
	var text_width: float = font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := Vector2((size.x - text_width) * 0.5, tile_rect.end.y + 34.0)
	draw_string_outline(font, baseline, display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Palette.OUTLINE)
	draw_string(font, baseline, display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.TEXT)
	if badge > 0:
		var label: String = str(badge) if badge < 100 else "99+"
		var bw: float = maxf(40.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 20.0)
		var badge_rect := Rect2(Vector2(tile_rect.end.x - bw * 0.6, tile_rect.position.y - 12.0), Vector2(bw, 40.0))
		draw_style_box(_badge_box, badge_rect)
		var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, Vector2(badge_rect.position.x + (bw - tw) * 0.5, badge_rect.position.y + 28.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.TEXT)


## Fills [param points] with a diagonal gradient (top-left [param from] to
## bottom-right [param to]) measured over the glyph square around [param c].
func _grad_poly(points: PackedVector2Array, from: Color, to: Color, c: Vector2, s: float) -> void:
	var colors := PackedColorArray()
	for p in points:
		var d: Vector2 = (p - c) / s + Vector2(0.5, 0.5)
		colors.append(from.lerp(to, clampf((d.x + d.y) * 0.5, 0.0, 1.0)))
	draw_polygon(points, colors)
	# Polygons are not antialiased: trace the edge with an antialiased line.
	var edge := points.duplicate()
	edge.append(points[0])
	var edge_colors := colors.duplicate()
	edge_colors.append(colors[0])
	draw_polyline_colors(edge, edge_colors, 1.5, true)


func _circle_pts(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 28:
		var a: float = TAU * k / 28.0
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _round_rect_pts(rect: Rect2, radius: float) -> PackedVector2Array:
	var rr: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners: Array[Vector2] = [
		rect.position + Vector2(rect.size.x - rr, rr), rect.end - Vector2(rr, rr),
		rect.position + Vector2(rr, rect.size.y - rr), rect.position + Vector2(rr, rr),
	]
	for i in 4:
		for k in 7:
			var a: float = -PI * 0.5 + i * PI * 0.5 + PI * 0.5 * k / 6.0
			pts.append(corners[i] + Vector2(cos(a), sin(a)) * rr)
	return pts


func _draw_glyph(r: Rect2) -> void:
	var c: Vector2 = r.get_center()
	var s: float = r.size.x
	match app_id:
		&"crews":
			# Team-chat look (big person in front, small one behind, letter plate),
			# with gradients. Satire: the big person is always on "Do not disturb".
			var light := Color(0.588, 0.663, 1.0)    # 96A9FF
			var mid := Color(0.43, 0.42, 0.91)       # 6E6BE8
			var deep := Color(0.357, 0.373, 0.78)    # 5B5FC7
			var night := Color(0.24, 0.18, 0.62)     # 3D2E9E
			# Small person (behind, right).
			_grad_poly(_circle_pts(c + Vector2(0.21, -0.2) * s, s * 0.1), light, deep, c, s)
			_grad_poly(_round_rect_pts(Rect2(c + Vector2(0.04, -0.06) * s, Vector2(0.33, 0.38) * s), s * 0.12), mid, night, c, s)
			# Big person (front).
			_grad_poly(_circle_pts(c + Vector2(-0.04, -0.25) * s, s * 0.135), light, mid, c, s)
			_grad_poly(_round_rect_pts(Rect2(c + Vector2(-0.3, -0.07) * s, Vector2(0.46, 0.42) * s), s * 0.15), light, deep, c, s)
			# "Do not disturb" status dot on the big person.
			var dot := c + Vector2(0.07, -0.15) * s
			draw_circle(dot, s * 0.06, Color.WHITE)
			draw_circle(dot, s * 0.045, Palette.STRESS_CRITICAL)
			draw_line(dot - Vector2(s * 0.022, 0), dot + Vector2(s * 0.022, 0), Color.WHITE, s * 0.016)
			# Letter plate with the "C".
			var plate := Rect2(c + Vector2(-0.4, 0.0) * s, Vector2(0.34, 0.34) * s)
			_grad_poly(_round_rect_pts(plate.grow(s * 0.02), s * 0.08), Color.WHITE, Color.WHITE, c, s)
			_grad_poly(_round_rect_pts(plate, s * 0.07), deep, night, c, s)
			draw_arc(plate.get_center(), s * 0.085, PI * 0.3, PI * 1.7, 24, Color.WHITE, s * 0.05)
		&"chateo":
			# Generic messaging app: white speech bubble with three dots and a tail.
			var bubble := Rect2(c - Vector2(0.3, 0.22) * s, Vector2(0.6, 0.4) * s)
			_grad_poly(_round_rect_pts(bubble.grow(s * 0.03), s * 0.16), Palette.OUTLINE, Palette.OUTLINE, c, s)
			var tail := PackedVector2Array([c + Vector2(-0.18, 0.14) * s, c + Vector2(-0.02, 0.14) * s, c + Vector2(-0.24, 0.32) * s])
			draw_colored_polygon(tail, Palette.OUTLINE)
			_grad_poly(_round_rect_pts(bubble, s * 0.14), Color.WHITE, Color(0.86, 0.95, 0.97), c, s)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-0.16, 0.15) * s, c + Vector2(-0.05, 0.15) * s, c + Vector2(-0.2, 0.26) * s]), Color(0.86, 0.95, 0.97))
			for k in 3:
				draw_circle(c + Vector2((-0.14 + k * 0.14) * s, -0.02 * s), s * 0.045, Color(0.13, 0.72, 0.79))
		&"linkedout":
			# Big "O" and small "ut".
			var font: Font = get_theme_font(&"font", &"Button")
			var big: int = int(s * 0.62)
			var small: int = int(s * 0.3)
			var w_big: float = font.get_string_size("O", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			var w_small: float = font.get_string_size("ut", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
			var x0: float = c.x - (w_big + w_small) * 0.5
			var baseline: float = c.y + big * 0.36
			draw_string(font, Vector2(x0, baseline), "O", HORIZONTAL_ALIGNMENT_LEFT, -1, big, Palette.TEXT)
			draw_string(font, Vector2(x0 + w_big, baseline), "ut", HORIZONTAL_ALIGNMENT_LEFT, -1, small, Palette.TEXT)
		&"scrolltok":
			# Endless-scroll chevrons with a cyan/pink offset.
			for pair in [[Color(0.247, 0.816, 1.0), Vector2(-3, -2)], [Color(1.0, 0.247, 0.51), Vector2(3, 2)], [Palette.TEXT, Vector2.ZERO]]:
				for k in 2:
					var y: float = c.y - s * 0.12 + k * s * 0.2
					var pts := PackedVector2Array([Vector2(c.x - s * 0.2, y - s * 0.08), Vector2(c.x, y + s * 0.06), Vector2(c.x + s * 0.2, y - s * 0.08)])
					for i in pts.size():
						pts[i] += pair[1]
					draw_polyline(pts, pair[0], s * 0.07)
		&"stopify":
			# Dark disc with equalizer bars.
			draw_circle(c, s * 0.32, Palette.OUTLINE)
			var heights: Array[float] = [0.16, 0.3, 0.22, 0.34, 0.12]
			for i in heights.size():
				var bar_h: float = s * heights[i]
				var x: float = c.x + (i - 2) * s * 0.09 - s * 0.03
				draw_rect(Rect2(x, c.y + s * 0.16 - bar_h, s * 0.06, bar_h), Palette.BUTTON)
		&"linterna":
			# Hand flashlight pointing up, with a soft beam.
			var beam := PackedVector2Array([
				c + Vector2(-0.18, -0.24) * s, c + Vector2(-0.44, -0.5) * s,
				c + Vector2(0.44, -0.5) * s, c + Vector2(0.18, -0.24) * s,
			])
			draw_colored_polygon(beam, Color(1.0, 0.9, 0.3, 0.32))
			var body := Rect2(c + Vector2(-0.11, -0.02) * s, Vector2(0.22, 0.44) * s)
			_grad_poly(_round_rect_pts(body, s * 0.05),
				Color(0.42, 0.45, 0.55), Color(0.22, 0.24, 0.32), c, s)
			var head := Rect2(c + Vector2(-0.18, -0.27) * s, Vector2(0.36, 0.21) * s)
			_grad_poly(_round_rect_pts(head, s * 0.04),
				Color(1.0, 0.95, 0.62), Color(1.0, 0.78, 0.16), c, s)
			draw_rect(Rect2(c + Vector2(-0.03, 0.12) * s, Vector2(0.06, 0.13) * s), Palette.OUTLINE)
