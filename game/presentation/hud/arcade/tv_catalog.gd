extends Control
## Cabinet catalog of the WasteStation TV (#188, R4).
##
## Five cards, five cabinets: each one has its own frame geometry, marquee texture
## and a code-drawn illustration (taco commuter, isometric arena, orb and planet,
## foggy forest, horned CRT). Selecting a card no longer starts a game: it emits
## `selected` and the screen opens that cabinet's main menu.
##
## Design space is 1280x720; input and drawing share the same mapping.

signal selected(index: int)

const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const Art = preload("res://game/presentation/hud/arcade/arcade_art.gd")
const TITLES: Array[String] = Cabinet.TITLES
const TYPES: Array[String] = Cabinet.KICKERS
const DESIGN := Vector2(1280, 720)
const CARD_SIZE := Vector2(208, 260)
const CARD_Y := 136.0
const CARD_STEP := 228.0
const CARD_X := 80.0
## The "ABRIR MENÚ" badge is a real button, not a painted label.
const OPEN_RECT := Rect2(1012, 548, 196, 42)

var index: int = 0
var _icon_parts_drawn: Array[int] = [0, 0, 0, 0, 0]
var _open_hover: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(_clear_open_hover)


func _clear_open_hover() -> void:
	if _open_hover:
		_open_hover = false
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var point := design_point((event as InputEventMouse).position)
	if point == Vector2.INF:
		return
	if event is InputEventMouseMotion:
		var hovering := OPEN_RECT.has_point(point)
		if hovering != _open_hover:
			_open_hover = hovering
			queue_redraw()
		for card in TITLES.size():
			if card_rect(card).has_point(point):
				if index != card:
					index = card
					queue_redraw()
				return
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if OPEN_RECT.has_point(point):
			selected.emit(index)
			accept_event()
			return
		for card in TITLES.size():
			if card_rect(card).has_point(point):
				index = card
				selected.emit(index)
				accept_event()
				return


func navigate(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_left"):
		index = posmod(index - 1, TITLES.size())
	elif event.is_action_pressed(&"ui_right"):
		index = posmod(index + 1, TITLES.size())
	elif event.is_action_pressed(&"ui_accept"):
		selected.emit(index)
	else:
		return false
	queue_redraw()
	return true


func card_rect(card: int) -> Rect2:
	return Rect2(CARD_X + float(card) * CARD_STEP, CARD_Y, CARD_SIZE.x, CARD_SIZE.y)


## Converts a local point to the 1280x720 design space, or `Vector2.INF` when the
## point is outside the letterboxed area.
func design_point(local: Vector2) -> Vector2:
	var zoom := get_zoom()
	if zoom <= 0.0:
		return Vector2.INF
	var point: Vector2 = (local - design_offset()) / zoom
	if not Rect2(Vector2.ZERO, DESIGN).has_point(point):
		return Vector2.INF
	return point


func get_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.0
	return minf(size.x / DESIGN.x, size.y / DESIGN.y)


func design_offset() -> Vector2:
	return (size - DESIGN * get_zoom()) * 0.5


## Number of primitives the latest draw used for a card icon. Tests use it to prove
## the catalog actually renders the detailed recipes, not just stores them.
func get_icon_parts_drawn(card: int) -> int:
	return _icon_parts_drawn[clampi(card, 0, Cabinet.count() - 1)]


func _draw() -> void:
	var zoom := get_zoom()
	if zoom <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("101426"))
	draw_set_transform(design_offset(), 0, Vector2.ONE * zoom)
	# House backdrop: deep room, light grid and a marquee rule. Full-bleed: on
	# 2520x1080 and 1920x1200 the letterbox used to show darker bars.
	var vis := Rect2(-design_offset() / zoom, size / zoom)
	for row in range(floori(vis.position.y / 22.0), ceili(vis.end.y / 22.0)):
		draw_rect(Rect2(vis.position.x, row * 22, vis.size.x, 22),
			Color("121b34").lerp(Color("1a2440"), clampf(row / 46.0, 0.0, 1.0)))
	for i in 13:
		draw_line(Vector2(float(i) * 106.0, 0), Vector2(float(i) * 106.0 - 80.0, 720.0),
			Color(0.35, 0.55, 0.95, 0.035), 1.0)
	draw_line(Vector2(58, 118), Vector2(1222, 118), Color("39446b"), 2.0)
	draw_line(Vector2(58, 122), Vector2(1222, 122), Color("232b49"), 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(72, 82), "Waste Station   /   Juegos",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color("eff3ff"))
	draw_string(ThemeDB.fallback_font, Vector2(74, 110), "Cinco cabinas. Cinco maneras de perder la tarde.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("8f9dc4"))
	for card in TITLES.size():
		var rect := card_rect(card)
		_draw_card(card, rect)
		_draw_icon(card, rect)
		var data := Cabinet.style(card)
		# Body tracking keeps long names (Órbita Neón) inside the card; the big
		# selected title below still uses the full display recipe.
		var title_font := Cabinet.font(card, &"body")
		draw_string(title_font, Vector2(rect.position.x + 16, rect.end.y - 34), TITLES[card],
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24, 19, Color("f7f9ff"))
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 16, rect.end.y - 13), Cabinet.kicker(card),
			HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24, 15, data.accent)
		if card == index:
			draw_rect(rect.grow(5), Color(data.accent, 0.28), false, 2.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(rect.position.x + 18, rect.position.y - 12),
				Vector2(rect.position.x + 34, rect.position.y - 12),
				Vector2(rect.position.x + 26, rect.position.y - 2),
			]), data.accent)
	var chosen := Cabinet.style(index)
	draw_rect(Rect2(72, 424, 1136, 2), Color(chosen.accent, 0.5))
	draw_string(ThemeDB.fallback_font, Vector2(72, 462), Cabinet.kicker(index),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, chosen.accent)
	var chosen_size := 58 if index != 4 else 44
	draw_string(Cabinet.font(index, &"title"), Vector2(72, 534), TITLES[index],
		HORIZONTAL_ALIGNMENT_LEFT, -1, chosen_size, Color("eff3ff"))
	draw_string(ThemeDB.fallback_font, Vector2(74, 574), Cabinet.credits(index)[0],
		HORIZONTAL_ALIGNMENT_LEFT, 900, 19, Color("b7c2dc"))
	# A small live badge with the cabinet's primary colors.
	var badge := Rect2(1012, 444, 196, 96)
	draw_rect(badge, Color(chosen.panel, 0.9))
	draw_rect(badge, chosen.accent, false, 2.0)
	draw_circle(badge.position + Vector2(34, 36), 18.0, chosen.accent, true, -1.0, true)
	draw_circle(badge.position + Vector2(34, 36), 9.0, chosen.bg, true, -1.0, true)
	draw_string(ThemeDB.fallback_font, badge.position + Vector2(64, 36), "CABINA %02d" % [index + 1],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, chosen.text)
	draw_string(ThemeDB.fallback_font, badge.position + Vector2(64, 64), "Pulsa Enter",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, chosen.muted)
	draw_rect(OPEN_RECT, Color(chosen.accent, 0.30 if _open_hover else 0.16))
	draw_rect(OPEN_RECT, Color(chosen.accent, 1.0 if _open_hover else 0.55), false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(OPEN_RECT.position.x, 576), "ABRIR MENÚ  →",
		HORIZONTAL_ALIGNMENT_CENTER, OPEN_RECT.size.x, 18, chosen.text if _open_hover else chosen.accent)
	_draw_key_hints(Vector2(72, 640))


## Bottom legend as key caps + action: "← →  Elegir · Enter  Abrir menú · Esc  Salir".
## It used to be one flat string where keys and actions had the same weight.
func _draw_key_hints(origin: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var x := origin.x
	for pair: Array in [["← →", "Elegir"], ["Enter", "Abrir menú"], ["Esc", "Salir"]]:
		var key: String = pair[0]
		var key_w := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 24.0
		var cap := Rect2(x, origin.y, key_w, 34)
		var box := StyleBoxFlat.new()
		box.bg_color = Color("232d4d")
		box.border_color = Color("5a6894")
		box.set_border_width_all(1)
		box.border_width_bottom = 3
		box.set_corner_radius_all(6)
		draw_style_box(box, cap)
		draw_string(font, Vector2(x, origin.y + 24), key, HORIZONTAL_ALIGNMENT_CENTER, key_w, 20, Color("eff3ff"))
		x += key_w + 12.0
		var action: String = pair[1]
		draw_string(font, Vector2(x, origin.y + 25), action, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("bdc9e5"))
		x += font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40.0


func _draw_card(card: int, rect: Rect2) -> void:
	var data := Cabinet.style(card)
	draw_rect(Rect2(rect.position + Vector2(5, 6), rect.size), Color(data.bg, 0.55))
	draw_rect(rect, data.panel)
	match card:
		0:
			# Taquería: sunburst, awning and checker border.
			for i in 18:
				var a0 := TAU * float(i) / 18.0
				var a1 := a0 + TAU / 36.0
				# Rays end inside the card (they used to spill onto the neighbours).
				var center := rect.position + Vector2(rect.size.x * 0.5, 96)
				draw_colored_polygon(PackedVector2Array([center,
					center + Vector2(cos(a0), sin(a0)) * 94.0,
					center + Vector2(cos(a1), sin(a1)) * 94.0]), Color(data.accent, 0.07 if i % 2 == 0 else 0.03))
			# Awning: eight scallops that exactly span the 208 px card.
			var scallop := rect.size.x / 8.0
			for i in 8:
				draw_rect(Rect2(rect.position.x + float(i) * scallop, rect.position.y, scallop, 14),
					data.accent if i % 2 == 0 else data.accent2)
				draw_circle(Vector2(rect.position.x + scallop * (float(i) + 0.5), rect.position.y + 14), scallop * 0.5,
					data.accent if i % 2 == 0 else data.accent2, true, -1.0, true)
			for row in 2:
				for col in 8:
					if (row + col) % 2 == 0:
						draw_rect(Rect2(rect.position.x + col * scallop, rect.end.y - 10 + row * 5, scallop, 5),
							Color(data.text, 0.2))
		1:
			# Terminal: grid, rings and corner brackets.
			for i in 10:
				draw_line(rect.position + Vector2(float(i) * rect.size.x / 9.0, 20), rect.position + Vector2(rect.size.x * 0.5, rect.size.y),
					Color(data.accent, 0.06), 1.0)
			for i in 8:
				draw_line(rect.position + Vector2(0, 80 + float(i) * 20), rect.end - Vector2(0, 12),
					Color(data.accent, 0.05), 1.0)
			for i in 3:
				draw_arc(rect.position + Vector2(rect.size.x * 0.5, 80), 32.0 + float(i) * 22.0, 0, TAU, 32,
					Color(data.accent, 0.10), 1.0, true)
			_draw_brackets(rect.grow(-10), data.accent)
		2:
			# Space: stars and an orbital ellipse.
			for i in 22:
				var x := rect.position.x + 12 + fmod(float(i) * 73.0, rect.size.x - 24)
				var y := rect.position.y + 18 + fmod(float(i) * 47.0, rect.size.y - 60)
				draw_circle(Vector2(x, y), 0.8 + float(i % 3) * 0.5, Color(data.text, 0.5), true, -1.0, true)
			draw_polyline(_ellipse(rect.position + Vector2(rect.size.x * 0.5, 78), 94, 30),
				Color(data.accent, 0.22), 1.0, true)
			draw_arc(rect.position + Vector2(rect.size.x * 0.78, 44), 30.0, 0, TAU, 32,
				Color(data.accent2, 0.25), 1.0, true)
		3:
			# Fog: stacked bands and tree silhouettes at the edges.
			for i in 5:
				Art.horizontal_band(self, Rect2(rect.position.x, rect.position.y + 18 + float(i) * 26, rect.size.x, 30),
					Color(data.muted, 0.06), 10)
			for x in [rect.position.x + 18.0, rect.position.x + 42.0, rect.end.x - 18.0, rect.end.x - 42.0]:
				draw_colored_polygon(PackedVector2Array([
					Vector2(x - 5, rect.size.y * 0.8 + rect.position.y),
					Vector2(x - 2, rect.position.y + 30),
					Vector2(x + 2, rect.position.y + 30),
					Vector2(x + 5, rect.size.y * 0.8 + rect.position.y),
				]), Color(data.ink, 0.6))
			draw_circle(rect.position + Vector2(rect.size.x - 44, 38), 14.0, Color(data.text, 0.5), true, -1.0, true)
		_:
			# Corporate hell: a CRT room with hazard chevrons and scanlines.
			for i in 6:
				Art.horizontal_band(self, Rect2(rect.position.x, rect.position.y + 20 + float(i) * 28, rect.size.x, 22),
					Color(data.accent2, 0.05), 8)
			# Hazard strip along the card's bottom edge, under the kicker. It used
			# to add rect.end.y to rect.position and land inside the "CABINA" badge.
			for col in 8:
				var base := Vector2(rect.position.x + 14 + col * 24, rect.end.y - 6)
				draw_colored_polygon(PackedVector2Array([
					base, base + Vector2(12, 0), base + Vector2(7, 5), base + Vector2(-5, 5),
				]), data.accent if col % 2 == 0 else data.accent2)
			for i in 9:
				draw_line(rect.position + Vector2(14, 24 + float(i) * 20), rect.position + Vector2(rect.size.x - 14, 24 + float(i) * 20),
					Color(data.text, 0.035), 1.0)
			draw_arc(rect.position + Vector2(rect.size.x * 0.5, 92), 58.0, 0.0, TAU, 32, Color(data.accent2, 0.16), 1.0, true)
	_draw_frame(card, rect, data)


func _draw_frame(card: int, rect: Rect2, data: Dictionary) -> void:
	var active := card == index
	var width := 3 if active else 1
	match card:
		0:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0, 0, 0, 0)
			style.border_color = data.accent if active else Color(data.accent, 0.55)
			style.set_border_width_all(width)
			style.set_corner_radius_all(16)
			draw_style_box(style, rect)
		1:
			var points := PackedVector2Array([
				rect.position + Vector2(12, 0), rect.position + Vector2(rect.size.x - 12, 0),
				rect.position + Vector2(rect.size.x, 12), rect.position + Vector2(rect.size.x, rect.size.y - 12),
				rect.position + Vector2(rect.size.x - 12, rect.size.y), rect.position + Vector2(12, rect.size.y),
				rect.position + Vector2(0, rect.size.y - 12), rect.position + Vector2(0, 12),
			])
			var closed := points.duplicate()
			closed.append(points[0])
			draw_polyline(closed, data.accent if active else Color(data.accent, 0.6), width, true)
		2:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0, 0, 0, 0)
			style.border_color = data.accent if active else Color(data.accent, 0.55)
			style.set_border_width_all(width)
			style.set_corner_radius_all(26)
			draw_style_box(style, rect)
			draw_arc(rect.position + Vector2(rect.size.x * 0.5, rect.size.y + 6), 60.0, PI, TAU, 32,
				Color(data.accent, 0.35 if active else 0.2), 1.0, true)
		3:
			draw_rect(rect, data.accent if active else Color(data.muted, 0.55), false, width)
			var tear := PackedVector2Array()
			tear.append(Vector2(rect.position.x, rect.end.y))
			for i in 9:
				tear.append(Vector2(rect.position.x + float(i) * rect.size.x / 8.0,
					rect.end.y + (4.0 if i % 2 == 0 else -2.0)))
			draw_polyline(tear, Color(data.muted, 0.4), 1.0, true)
		_:
			# Hazard frame: square corners, diagonal warning tape and a red seal.
			draw_rect(rect, data.accent if active else Color(data.accent2, 0.65), false, width + 1)
			draw_rect(rect.grow(-4), Color(data.accent2, 0.35 if active else 0.18), false, 1.0)
			for i in 5:
				var corner := rect.position + Vector2(0 if i % 2 == 0 else rect.size.x - 18, 0)
				draw_line(corner, corner + Vector2(18, 18), data.accent if active else Color(data.accent, 0.5), 2.0)
			draw_circle(rect.position + Vector2(rect.size.x - 22, rect.size.y - 22), 9.0,
				data.accent2 if active else Color(data.accent2, 0.7), true, -1.0, true)


func _draw_icon(card: int, rect: Rect2) -> void:
	var icon_scale := minf((rect.size.x - 26.0) / 200.0, 140.0 / 120.0)
	var icon_origin := Vector2(rect.position.x + (rect.size.x - 200.0 * icon_scale) * 0.5,
		rect.position.y + 10)
	var parts := Cabinet.icon_parts(card)
	_icon_parts_drawn[card] = parts.size()
	Art.draw_parts(self, parts, icon_origin, icon_scale)


func _draw_brackets(rect: Rect2, color: Color) -> void:
	var length := 18.0
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y),
		Vector2(rect.position.x, rect.end.y), rect.end]:
		var sx := 1.0 if corner.x < rect.get_center().x else -1.0
		var sy := 1.0 if corner.y < rect.get_center().y else -1.0
		draw_line(corner, corner + Vector2(length * sx, 0), color, 1.0)
		draw_line(corner, corner + Vector2(0, length * sy), color, 1.0)


func _ellipse(center: Vector2, radius_x: float, radius_y: float) -> PackedVector2Array:
	return Art.ellipse_points(center, radius_x, radius_y, 48)
