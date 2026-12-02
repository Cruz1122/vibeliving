@tool
extends Control
## Fixed illustrations of the ending (#139), drawn with Godot primitives in the
## cartoon, colorful style of the GDD (p. 40-42). No external art.
## The drawing lives in a 1920x1080 design space scaled to FIT the control
## (centered); the backgrounds extend past it, so wider or taller screens show
## more wall/sky/floor instead of black bars or cropped characters.
## Internal to cinematics/: EndingSequence sets `kind`, `location_label` and `zoom`.

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")

## Every illustration this script can draw.
const KINDS: Array[StringName] = [
	&"news_studio",      # fictional newscast: falling "AI bubble" chart + fictional Admiria logo
	&"office_error",     # the stalled office: every screen in error, team with hands on heads
	&"office_no_code",   # same office: nobody can write code by hand (blank editor, "?")
	&"building_silent",  # the three-floor company building, dark and closed at night
	&"d2_storefront",    # the protagonist in an apron at the door of the neighborhood D2
	&"d2_register",      # the protagonist behind the D2 cash register
]
const DESIGN := Vector2(1920, 1080)

const SKIN := Color(0.96, 0.76, 0.6)
const APRON := Color(0.18, 0.62, 0.42)
const HOODIE := Palette.BUTTON
const OUTLINE := Palette.OUTLINE

## Which illustration to draw (one of KINDS).
@export var kind: StringName = &"office_error":
	set(value):
		kind = value
		queue_redraw()
## Text of the shop sign on the D2 drawings (EndingSequence passes epilogue_location).
@export var location_label: String = "D2":
	set(value):
		location_label = value
		queue_redraw()
## Extra scale around the center (slow push-in of the montage).
@export var zoom: float = 1.0:
	set(value):
		zoom = value
		queue_redraw()

var _drawn_texts: PackedStringArray = []
var _xform := Transform2D.IDENTITY


## Words painted in the last drawing (tests use it to check that no real name appears).
func get_drawn_texts() -> PackedStringArray:
	return _drawn_texts


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	_drawn_texts = PackedStringArray()
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var s := minf(size.x / DESIGN.x, size.y / DESIGN.y) * maxf(zoom, 0.01)
	_xform = Transform2D(0.0, Vector2(s, s), 0.0, size * 0.5 - DESIGN * 0.5 * s)
	draw_set_transform_matrix(_xform)
	match kind:
		&"news_studio":
			_draw_news_studio()
		&"office_error":
			_draw_office(false)
		&"office_no_code":
			_draw_office(true)
		&"building_silent":
			_draw_building()
		&"d2_storefront":
			_draw_storefront()
		&"d2_register":
			_draw_register()
		_:
			_vgradient(Color.BLACK, Color.BLACK, 0.0, DESIGN.y)
	draw_set_transform_matrix(Transform2D.IDENTITY)


# --- Scenes -----------------------------------------------------------------

func _draw_news_studio() -> void:
	_vgradient(Color(0.08, 0.07, 0.24), Color(0.25, 0.1, 0.42), 0.0, DESIGN.y)
	for i in 6:  # light beams of the studio
		var x := -300.0 + i * 420.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, -400), Vector2(x + 140, -400),
			Vector2(x + 520, 1500), Vector2(x + 300, 1500)]), Color(1, 1, 1, 0.035))
	# Left panel: the "AI bubble" chart going up and crashing.
	var chart := Rect2(110, 130, 800, 440)
	_box(chart, Color(0.06, 0.05, 0.17, 0.92), 28, 6)
	for i in range(1, 5):
		var y := chart.position.y + i * chart.size.y / 5.0
		draw_line(Vector2(chart.position.x + 30, y), Vector2(chart.end.x - 30, y), Color(1, 1, 1, 0.08), 2)
	_text(Vector2(chart.position.x + 400, chart.position.y + 52), "BURBUJA DE LA IA", 38, Palette.TEXT_MUTED, 0, OUTLINE, true)
	var pts := PackedVector2Array([Vector2(160, 520), Vector2(260, 480), Vector2(340, 450), Vector2(420, 380),
		Vector2(500, 360), Vector2(580, 280), Vector2(640, 220)])
	draw_polyline(pts, Palette.BUTTON, 12, true)
	# The crash: a red arrow from the peak down to the floor of the chart.
	var crash_end := Vector2(720, 450)
	var dir := (crash_end - pts[pts.size() - 1]).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_line(pts[pts.size() - 1], crash_end, Palette.STRESS_CRITICAL, 14, true)
	draw_colored_polygon(PackedVector2Array([crash_end + side * 34.0, crash_end + dir * 70.0, crash_end - side * 34.0]),
		Palette.STRESS_CRITICAL)
	_text(Vector2(820, 290), "▼", 120, Palette.STRESS_CRITICAL, 10)
	# Right panel: the fictional Admiria logo with a "DESTITUIDO" stamp.
	var panel := Rect2(1010, 130, 800, 440)
	_box(panel, Color(0.06, 0.05, 0.17, 0.92), 28, 6)
	var c := Vector2(1410, 280)
	var hexagon := PackedVector2Array()
	for i in 6:
		hexagon.append(c + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * 110.0)
	draw_colored_polygon(hexagon, Palette.CONTROL_TOWER_START)
	draw_colored_polygon(_scaled(hexagon, c, 0.72), Palette.CONTROL_TOWER_END)
	hexagon.append(hexagon[0])
	draw_polyline(hexagon, OUTLINE, 8, true)
	_text(c + Vector2(0, 6), "A", 130, Palette.TEXT, 12, OUTLINE, true)
	_text(Vector2(1410, 455), "ADMIRIA", 64, Palette.TEXT, 10, OUTLINE, true)
	_rotated(Vector2(1650, 515), -0.2)
	_box(Rect2(-150, -40, 300, 80), Color(1, 1, 1, 0.0), 10, 8, Palette.STRESS_CRITICAL)
	_text(Vector2.ZERO, "DESTITUIDO", 44, Palette.STRESS_CRITICAL, 0, OUTLINE, true)
	_unrotated()


func _draw_office(no_code: bool) -> void:
	_vgradient(Color(0.31, 0.23, 0.47), Color(0.22, 0.16, 0.36), 0.0, 780.0)
	_floor(780.0, Color(0.17, 0.13, 0.25))
	# Night window with the city still lit (only this office is down).
	var win := Rect2(1250, 80, 540, 300)
	_box(win, Color(0.1, 0.12, 0.3), 10, 8)
	for b in [Rect2(1280, 230, 90, 150), Rect2(1390, 170, 110, 210), Rect2(1520, 250, 80, 130), Rect2(1620, 200, 140, 180)]:
		draw_rect(b, Color(0.06, 0.07, 0.18))
	for p in [Vector2(1300, 260), Vector2(1420, 200), Vector2(1460, 260), Vector2(1650, 230), Vector2(1700, 290), Vector2(1540, 280)]:
		draw_rect(Rect2(p, Vector2(18, 22)), Palette.BRAND_YELLOW)
	draw_line(Vector2(1520, 80), Vector2(1520, 380), OUTLINE, 8)
	# Poster of the in-game "Torre de control" app, crossed out.
	var poster := Rect2(130, 100, 360, 210)
	_box(poster, Palette.CONTROL_TOWER_START, 18, 6)
	_text(Vector2(310, 160), "Torre de control", 34, Palette.TEXT, 6, OUTLINE, true)
	_text(Vector2(310, 240), "SIN SERVICIO", 40, Palette.BRAND_YELLOW, 8, OUTLINE, true)
	# Three desks: people sit next to monitors that face the camera.
	var shirts: Array[Color] = [Palette.STRESS, HOODIE, Palette.SLEEP]
	var hairs: Array[Color] = [Color(0.35, 0.2, 0.12), Color(0.15, 0.1, 0.08), Color(0.85, 0.65, 0.25)]
	for i in 3:
		var cx := 400.0 + i * 560.0
		var seat := Vector2(cx + 200, 770)
		_box(Rect2(seat.x - 95, seat.y - 260, 190, 260), Color(0.13, 0.12, 0.2), 30, 5)  # chair back
		# Seated: the hands rest on the desk top instead of hanging below it.
		_person(seat, shirts[i], hairs[i], &"confused" if no_code else &"sad", not no_code, false, false, -82.0)
		if no_code:
			_bubble(seat + Vector2(95, -390), "?")
		_box(Rect2(cx - 250, 700, 520, 38), Color(0.55, 0.38, 0.27), 8, 5)  # desk top
		draw_rect(Rect2(cx - 225, 738, 26, 120), OUTLINE)
		draw_rect(Rect2(cx + 220, 738, 26, 120), OUTLINE)
		_box(Rect2(cx - 25, 650, 50, 55), Color(0.2, 0.2, 0.26), 4, 4)  # monitor stand
		_box(Rect2(cx - 165, 450, 330, 210), Color(0.13, 0.12, 0.18), 18, 6)  # bezel
		var screen := Rect2(cx - 145, 470, 290, 170)
		if no_code and i == 1:
			_box(screen, Palette.TRACK, 8, 0)
			for line in 4:
				_text(Vector2(screen.position.x + 26, screen.position.y + 30 + line * 36), str(line + 1), 26, Palette.TEXT_MUTED)
			draw_rect(Rect2(screen.position.x + 56, screen.position.y + 16, 6, 30), Palette.BUTTON)
		else:
			_box(screen, Palette.STRESS_CRITICAL, 8, 0)
			_text(screen.get_center() + Vector2(0, -20), "ERROR", 54, Palette.TEXT, 8, OUTLINE, true)
			_text(screen.get_center() + Vector2(0, 42), "x_x", 34, Palette.TEXT)


func _draw_building() -> void:
	_vgradient(Color(0.05, 0.06, 0.2), Color(0.22, 0.14, 0.38), 0.0, 860.0)
	for p in [Vector2(120, 90), Vector2(330, 210), Vector2(560, 70), Vector2(840, 140), Vector2(1110, 60),
			Vector2(1330, 180), Vector2(1760, 120), Vector2(1860, 300), Vector2(60, 330), Vector2(470, 330)]:
		draw_circle(p, 4.0, Color(1, 1, 0.85, 0.9), true, -1, true)
	draw_circle(Vector2(1580, 200), 72.0, Color(0.98, 0.95, 0.8), true, -1, true)
	draw_circle(Vector2(1610, 180), 14.0, Color(0.88, 0.85, 0.7), true, -1, true)
	# Neighbors still lit.
	for nb in [Rect2(-400, 420, 380, 440), Rect2(180, 360, 330, 500), Rect2(1390, 380, 360, 480), Rect2(1880, 450, 460, 410)]:
		_box(nb, Color(0.13, 0.12, 0.3), 6, 5)
		for wx in range(int(nb.position.x) + 40, int(nb.end.x) - 40, 80):
			for wy in range(int(nb.position.y) + 40, int(nb.end.y) - 40, 90):
				var lit := (wx / 80 + wy / 90) % 3 != 0
				draw_rect(Rect2(wx, wy, 40, 50), Palette.BRAND_YELLOW if lit else Color(0.08, 0.08, 0.2))
	# The company: three floors, every window dark, a few with a red error glow.
	var b := Rect2(620, 220, 680, 640)
	_box(b, Color(0.36, 0.33, 0.55), 10, 7)
	_box(Rect2(700, 160, 520, 70), Color(0.2, 0.18, 0.32), 12, 6)  # sign with the neon off
	for k in 4:
		draw_line(Vector2(760 + k * 120, 195), Vector2(840 + k * 120, 195), Color(0.45, 0.43, 0.55), 10, true)
	for floor_i in 3:
		var fy := 260.0 + floor_i * 190.0
		draw_line(Vector2(b.position.x, fy + 165), Vector2(b.end.x, fy + 165), OUTLINE, 5)
		for col in 4:
			var r := Rect2(670 + col * 155, fy, 110, 120)
			var red := (floor_i == 0 and col == 1) or (floor_i == 1 and col == 3) or (floor_i == 2 and col == 0)
			_box(r, Color(0.5, 0.1, 0.16) if red else Color(0.09, 0.09, 0.17), 6, 4)
	_box(Rect2(880, 740, 160, 120), Color(0.12, 0.1, 0.18), 6, 5)  # door
	_rotated(Vector2(960, 715), 0.06)
	_box(Rect2(-110, -32, 220, 64), Color(0.97, 0.95, 0.9), 8, 5)
	_text(Vector2.ZERO, "CERRADO", 36, Palette.STRESS_CRITICAL, 0, OUTLINE, true)
	_unrotated()
	_floor(860.0, Color(0.2, 0.18, 0.28))
	draw_rect(Rect2(-2000, 940, 5920, 2000), Color(0.12, 0.11, 0.18))
	# Street lamp, off.
	draw_line(Vector2(430, 860), Vector2(430, 560), OUTLINE, 14)
	_box(Rect2(390, 530, 110, 40), Color(0.3, 0.3, 0.38), 12, 5)
	for z in 3:
		_text(Vector2(1250 + z * 55, 130 - z * 50), "z", 40 + z * 14, Color(1, 1, 1, 0.6), 0, OUTLINE, true)


func _draw_storefront() -> void:
	_vgradient(Color(0.45, 0.36, 0.78), Color(1.0, 0.68, 0.42), 0.0, 860.0)
	draw_circle(Vector2(240, 300), 110.0, Color(1.0, 0.85, 0.45), true, -1, true)
	var facade := Rect2(330, 230, 1260, 630)
	_box(facade, Color(0.96, 0.92, 0.84), 12, 7)
	# Striped awning (green and white; fictional D2 colors).
	for i in 14:
		var x := facade.position.x + i * 90.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 340), Vector2(x + 90, 340), Vector2(x + 100, 420), Vector2(x - 10, 420)]),
			APRON if i % 2 == 0 else Palette.TEXT)
	draw_line(Vector2(facade.position.x - 10, 420), Vector2(facade.end.x + 10, 420), OUTLINE, 6)
	var sign := Rect2(760, 150, 400, 160)
	_box(sign, Palette.BUTTON, 24, 8)
	_text(sign.get_center(), location_label, 110, Palette.TEXT, 14, OUTLINE, true)
	# Shop window with shelves and a poster of a fictional product.
	var window := Rect2(400, 470, 500, 300)
	_box(window, Color(0.72, 0.88, 0.96), 8, 6)
	_shelf_products(window.grow(-20), 2)
	_rotated(Vector2(780, 520), 0.08)
	_box(Rect2(-90, -34, 180, 68), Palette.BRAND_YELLOW, 10, 5)
	_text(Vector2.ZERO, "Speedmin", 30, OUTLINE, 0, OUTLINE, true)
	_unrotated()
	# Door with the open sign.
	_box(Rect2(1250, 470, 260, 390), Color(0.72, 0.88, 0.96), 8, 6)
	_box(Rect2(1300, 520, 160, 56), Palette.TEXT, 10, 4)
	_text(Vector2(1380, 548), "Abierto", 30, APRON, 0, OUTLINE, true)
	_floor(860.0, Color(0.6, 0.56, 0.62))
	# The protagonist, standing in the apron.
	_person(Vector2(1080, 700), HOODIE, Color(0.15, 0.1, 0.08), &"meh", false, true, true)


func _draw_register() -> void:
	_vgradient(Color(1.0, 0.92, 0.74), Color(0.98, 0.8, 0.56), 0.0, 1080.0)
	# Shelves full of products.
	for row in 3:
		var y := 270.0 + row * 170.0
		_shelf_products(Rect2(80, y - 120, 1760, 120), 1)
		_box(Rect2(-200, y, 2320, 26), Color(0.55, 0.35, 0.22), 4, 5)
	_rotated(Vector2(330, 520), -0.05)
	_box(Rect2(-110, -40, 220, 80), Palette.BRAND_YELLOW, 12, 5)
	_text(Vector2.ZERO, "Speedmin", 34, OUTLINE, 0, OUTLINE, true)
	_unrotated()
	_rotated(Vector2(1640, 350), 0.04)
	_box(Rect2(-95, -40, 190, 80), Palette.SLEEP, 12, 5)
	_text(Vector2.ZERO, "Human", 36, Palette.TEXT, 6, OUTLINE, true)
	_unrotated()
	var sign := Rect2(800, 20, 320, 110)
	_box(sign, Palette.BUTTON, 22, 7)
	_text(sign.get_center(), location_label, 80, Palette.TEXT, 12, OUTLINE, true)
	# The protagonist behind the counter, in the apron, with a hand on the register.
	_person(Vector2(860, 880), HOODIE, Color(0.15, 0.1, 0.08), &"smile", false, true)
	draw_line(Vector2(915, 715), Vector2(1080, 745), OUTLINE, 34, true)
	draw_line(Vector2(915, 715), Vector2(1080, 745), HOODIE, 24, true)
	draw_circle(Vector2(1088, 746), 22.0, SKIN, true, -1, true)
	# Counter.
	_box(Rect2(120, 790, 1680, 420), Color(0.79, 0.51, 0.31), 18, 7)
	draw_rect(Rect2(126, 796, 1668, 24), Color(0.88, 0.63, 0.42))
	# Products on the counter.
	_box(Rect2(330, 700, 130, 95), Palette.STRESS, 14, 5)
	_box(Rect2(480, 650, 60, 145), Palette.DOPAMINE, 20, 5)
	draw_circle(Vector2(610, 755), 40.0, Palette.STRESS_CRITICAL, true, -1, true)
	draw_arc(Vector2(610, 755), 40.0, 0, TAU, 32, OUTLINE, 5, true)
	# Cash register.
	_box(Rect2(1060, 630, 340, 170), Color(0.36, 0.38, 0.45), 16, 6)
	_box(Rect2(1110, 560, 210, 80), Palette.TRACK, 10, 5)
	_text(Vector2(1215, 600), "TOTAL", 34, Palette.BUTTON, 0, OUTLINE, true)
	for r in 2:
		for c in 4:
			_box(Rect2(1090 + c * 70, 660 + r * 55, 50, 38), Color(0.85, 0.86, 0.9), 6, 3)
	draw_circle(Vector2(1088, 746), 22.0, SKIN, true, -1, true)  # the hand rests on the register


# --- Helpers ----------------------------------------------------------------

func _person(hip: Vector2, shirt: Color, hair: Color, mood: StringName, arms_up: bool = false,
		apron: bool = false, legs: bool = false, hand_rest_y: float = -24.0) -> void:
	if legs:
		for side in [-1.0, 1.0]:
			_box(Rect2(hip.x + side * 32 - 24, hip.y - 10, 48, 170), Color(0.17, 0.18, 0.3), 14, 5)
			_box(Rect2(hip.x + side * 36 - 34, hip.y + 145, 68, 32), OUTLINE, 14, 0)
	_box(Rect2(hip.x - 74, hip.y - 190, 148, 210), shirt, 46, 6)
	if apron:
		_box(Rect2(hip.x - 52, hip.y - 150, 104, 170), APRON, 14, 5)
		draw_line(hip + Vector2(-40, -150), hip + Vector2(-26, -190), APRON, 10, true)
		draw_line(hip + Vector2(40, -150), hip + Vector2(26, -190), APRON, 10, true)
		_box(Rect2(hip.x - 30, hip.y - 120, 60, 26), Palette.TEXT, 6, 3)  # name tag
	var head := hip + Vector2(0, -258)
	for side in [-1.0, 1.0]:
		var shoulder := hip + Vector2(side * 60, -168)
		var hand := head + Vector2(side * 72, -6) if arms_up else hip + Vector2(side * 92, hand_rest_y)
		draw_line(shoulder, hand, OUTLINE, 34, true)
		draw_line(shoulder, hand, shirt, 24, true)
		draw_circle(hand, 21.0, SKIN, true, -1, true)
	draw_circle(head, 64.0, OUTLINE, true, -1, true)
	draw_circle(head, 59.0, hair, true, -1, true)
	draw_circle(head + Vector2(0, 12), 52.0, SKIN, true, -1, true)
	for side in [-1.0, 1.0]:
		draw_circle(head + Vector2(side * 21, 6), 7.0, OUTLINE, true, -1, true)
	match mood:
		&"sad":
			draw_arc(head + Vector2(0, 50), 17.0, PI + 0.35, TAU - 0.35, 16, OUTLINE, 6, true)
			draw_line(head + Vector2(-34, -6), head + Vector2(-12, -16), OUTLINE, 5, true)
			draw_line(head + Vector2(34, -6), head + Vector2(12, -16), OUTLINE, 5, true)
		&"smile":
			draw_arc(head + Vector2(0, 24), 20.0, 0.35, PI - 0.35, 16, OUTLINE, 6, true)
			for side in [-1.0, 1.0]:
				draw_circle(head + Vector2(side * 36, 30), 10.0, Color(1.0, 0.45, 0.55, 0.5), true, -1, true)
		&"meh":
			draw_arc(head + Vector2(0, 30), 16.0, 0.6, PI - 0.6, 12, OUTLINE, 6, true)
		_:
			draw_line(head + Vector2(-16, 40), head + Vector2(16, 32), OUTLINE, 6, true)


func _bubble(center: Vector2, text: String) -> void:
	draw_circle(center, 48.0, OUTLINE, true, -1, true)
	draw_circle(center, 42.0, Palette.TEXT, true, -1, true)
	_text(center + Vector2(0, 2), text, 60, OUTLINE, 0, OUTLINE, true)


func _shelf_products(area: Rect2, rows: int) -> void:
	var colors: Array[Color] = [Palette.STRESS, Palette.SLEEP, Palette.DOPAMINE, Palette.BUTTON,
		Palette.RUMINATION, Palette.STRESS_CRITICAL, Palette.BRAND_YELLOW]
	var row_h := area.size.y / rows
	for r in rows:
		var x := area.position.x + 6.0
		var i := r * 3
		while x < area.end.x - 50.0:
			var w := 46.0 + float((i * 37) % 3) * 14.0
			var h := row_h * (0.55 + float((i * 53) % 4) * 0.1)
			_box(Rect2(x, area.position.y + (r + 1) * row_h - h, w, h), colors[i % colors.size()], 8, 4)
			x += w + 10.0
			i += 1


func _vgradient(top: Color, bottom: Color, y0: float, y1: float) -> void:
	draw_rect(Rect2(-4000, -4000, 9920, 4000 + y0), top)
	draw_polygon(PackedVector2Array([Vector2(-4000, y0), Vector2(5920, y0), Vector2(5920, y1), Vector2(-4000, y1)]),
		PackedColorArray([top, top, bottom, bottom]))
	draw_rect(Rect2(-4000, y1, 9920, 4000), bottom)


func _floor(y: float, color: Color) -> void:
	draw_rect(Rect2(-4000, y, 9920, 4000), color)
	draw_line(Vector2(-4000, y), Vector2(5920, y), OUTLINE, 6)


func _box(rect: Rect2, color: Color, radius: float = 12.0, border: float = 5.0, border_color: Color = OUTLINE) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.set_border_width_all(int(border))
	sb.border_color = border_color
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


func _text(center: Vector2, text: String, font_size: int, color: Color, outline: int = 0,
		outline_color: Color = OUTLINE, bold: bool = false) -> void:
	var font: Font = get_theme_font(&"font", &"BoldLabel") if bold else get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var base := Vector2(center.x - w * 0.5, center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	if outline > 0:
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_color)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	_drawn_texts.append(text)


func _rotated(origin: Vector2, angle: float) -> void:
	draw_set_transform_matrix(_xform * Transform2D(angle, origin))


func _unrotated() -> void:
	draw_set_transform_matrix(_xform)


func _scaled(points: PackedVector2Array, center: Vector2, factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(center + (p - center) * factor)
	return out
