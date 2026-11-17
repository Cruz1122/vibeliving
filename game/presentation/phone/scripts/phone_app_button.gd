extends Button
## Home-screen app icon: rounded tile with a drawn parody glyph, the app name below
## and an optional unread badge. Focus is shown with the brand yellow outline.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const TILE_SIZE := 84.0
const LABEL_SIZE := 18
const TILE_COLORS: Dictionary[StringName, Color] = {
	&"crews": Color(0.482, 0.424, 0.965),      # 7B6CF6 violet
	&"linkedout": Palette.SLEEP,                # 2F80ED blue
	&"scrolltok": Color(0.09, 0.09, 0.12),      # near black
	&"stopify": Palette.BUTTON,                 # 4CC35A green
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
	custom_minimum_size = Vector2(100, 128)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_tile.set_corner_radius_all(22)
	_tile.border_color = Palette.OUTLINE
	_tile.set_border_width_all(4)
	_tile.shadow_color = Color(Palette.OUTLINE, 0.6)
	_tile.shadow_offset = Vector2(0, 4)
	_tile.shadow_size = 1
	_focus_box.draw_center = false
	_focus_box.border_color = Palette.BRAND_YELLOW
	_focus_box.set_border_width_all(3)
	_focus_box.set_corner_radius_all(27)
	_badge_box.bg_color = Palette.STRESS_CRITICAL
	_badge_box.border_color = Palette.OUTLINE
	_badge_box.set_border_width_all(3)
	_badge_box.set_corner_radius_all(16)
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
	var baseline := Vector2((size.x - text_width) * 0.5, tile_rect.end.y + 26.0)
	draw_string_outline(font, baseline, display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Palette.OUTLINE)
	draw_string(font, baseline, display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.TEXT)
	if badge > 0:
		var label: String = str(badge) if badge < 100 else "99+"
		var bw: float = maxf(32.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 16.0)
		var badge_rect := Rect2(Vector2(tile_rect.end.x - bw * 0.6, tile_rect.position.y - 10.0), Vector2(bw, 32.0))
		draw_style_box(_badge_box, badge_rect)
		var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(badge_rect.position.x + (bw - tw) * 0.5, badge_rect.position.y + 23.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.TEXT)


func _draw_glyph(r: Rect2) -> void:
	var c: Vector2 = r.get_center()
	var s: float = r.size.x
	match app_id:
		&"crews":
			# Three people behind a white plate with a big "C" (team-chat look).
			var tile: Color = TILE_COLORS[&"crews"]
			var people: Array[Color] = [Color(0.78, 0.75, 1.0), Color.WHITE, Color(0.78, 0.75, 1.0)]
			# Back people first (left, right), then the front one (center).
			for i in [0, 2, 1]:
				var x: float = (-0.02 + i * 0.16) * s
				var big: float = 1.15 if i == 1 else 1.0
				var head := c + Vector2(x, -s * 0.2 * big + s * 0.02)
				var hr: float = s * 0.062 * big
				var body_c := head + Vector2(0, hr * 3.1)
				var br: float = hr * 1.75
				var body := PackedVector2Array()
				for k in 13:
					var a: float = PI + PI * k / 12.0
					body.append(body_c + Vector2(cos(a), sin(a)) * br)
				var outline := PackedVector2Array()
				for k in 13:
					var a: float = PI + PI * k / 12.0
					outline.append(body_c + Vector2(cos(a), sin(a)) * (br + s * 0.025))
				draw_colored_polygon(outline, tile)
				draw_circle(head, hr + s * 0.025, tile)
				draw_colored_polygon(body, people[i])
				draw_circle(head, hr, people[i])
			var plate := StyleBoxFlat.new()
			plate.bg_color = Palette.TEXT
			plate.border_color = tile
			plate.set_border_width_all(int(s * 0.03))
			plate.set_corner_radius_all(int(s * 0.08))
			var plate_rect := Rect2(c + Vector2(-s * 0.36, -s * 0.06), Vector2(s * 0.34, s * 0.34))
			draw_style_box(plate, plate_rect)
			draw_arc(plate_rect.get_center(), s * 0.09, PI * 0.3, PI * 1.7, 20, tile, s * 0.055)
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
