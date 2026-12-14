extends Control
## Full-screen menu / credits overlay for the standalone "Infernal Resources"
## demo. It is deliberately outside the shared TV catalog: the lead can lift
## GAME_META and this drawing into the real cartridge menu later.
## Unique icon key: "horned_crt" (a demonic CRT badge, drawn in code).

const BORDER_LIGHT := Color("6b5b68")
const BLINK_PERIOD := 1.0
const BLINK_ON_DURATION := 0.65

var game
var mode := "menu"
var time := 0.0
var _blink_on := true
var _last_mode := ""
var _redraw_requests := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	time += delta
	var next_blink := fposmod(time, BLINK_PERIOD) < BLINK_ON_DURATION
	var mode_changed := mode != _last_mode
	var blink_changed := mode != "credits" and next_blink != _blink_on
	if mode_changed or blink_changed:
		_last_mode = mode
		_blink_on = next_blink
		_redraw_requests += 1
		queue_redraw()


func get_redraw_requests() -> int:
	return _redraw_requests


func _draw() -> void:
	if game == null:
		return
	var base := Vector2(960.0, 540.0)
	var s := minf(size.x / base.x, size.y / base.y)
	var offset := (size - base * s) * 0.5
	draw_set_transform(offset, 0.0, Vector2(s, s))
	var meta: Dictionary = game.get_menu_data()
	var colors: Dictionary = meta["menu_colors"]
	draw_rect(Rect2(0, 0, 960, 540), Color(colors["bg"], 0.9))
	for y in range(0, 540, 4):
		draw_rect(Rect2(0, y, 960, 1), Color(1, 1, 1, 0.02))
	_hazard_band(0, colors["accent"])
	_hazard_band(528, colors["danger"])
	if mode == "credits":
		_draw_credits(meta, colors)
	else:
		_draw_menu(meta, colors)


func _draw_menu(meta: Dictionary, colors: Dictionary) -> void:
	var ink: Color = colors["ink"]
	var accent: Color = colors["accent"]
	var danger: Color = colors["danger"]
	# Unique icon: a horned CRT with a corporate smile and a lanyard.
	_draw_horned_crt(Vector2(218, 278), colors)
	_text(Vector2(400, 150), "WASTESTATION · CARTUCHO 5", 13, Color("9d8f88"))
	_text(Vector2(400, 214), "INFERNAL", 52, ink)
	_text(Vector2(400, 268), "RESOURCES", 52, danger)
	draw_rect(Rect2(402, 286, 118, 3), accent)
	_text(Vector2(400, 318), meta["tagline"], 15, Color("c9bba8"))
	_text(Vector2(400, 356), "WASD: mover · ratón: mirar", 13, ink)
	_text(Vector2(400, 378), "Espacio: saltar · clic: disparar", 13, ink)
	_text(Vector2(400, 400), "Clic derecho: puertas y secretos · 1/2: arma", 13, ink)
	_text(Vector2(400, 422), "R: reiniciar", 13, ink)
	# Blinking contract prompt.
	var pulse := 1.0 if _blink_on else 0.35
	draw_rect(Rect2(400, 448, 374, 34), Color(danger, 0.14))
	draw_rect(Rect2(400, 448, 4, 34), Color(accent, pulse))
	_text(Vector2(416, 471), "ENTER: FIRMAR EL CONTRATO", 18, Color(accent, pulse))
	_text(Vector2(400, 504), "C: créditos   ·   ESC: salir del edificio", 12, Color("9d8f88"))
	_text_right(Vector2(940, 504), "PISO 13 · SINERGIA", 11, Color("6f6470"))


func _draw_credits(meta: Dictionary, colors: Dictionary) -> void:
	var ink: Color = colors["ink"]
	var accent: Color = colors["accent"]
	var danger: Color = colors["danger"]
	_text(Vector2(84, 92), "INFERNAL RESOURCES", 32, accent)
	_text(Vector2(84, 118), "CRÉDITOS · UNA PRODUCCIÓN SINERGIA", 12, Color("9d8f88"))
	var lines: Array = meta["credits"]
	var y := 172.0
	for line: String in lines:
		draw_rect(Rect2(84, y - 11, 4, 13), danger if int(y) % 2 == 0 else accent)
		_text(Vector2(102, y), line, 16, ink)
		y += 31.0
	draw_rect(Rect2(84, 438, 792, 34), Color(danger, 0.12))
	_text(Vector2(102, 461), "ENTER / C: volver al menú", 17, accent)
	_text(Vector2(84, 500), "Ningún demonio fue sindicalizado. El comité lo aprobó por unanimidad.", 10, Color("9d8f88"))


func _draw_horned_crt(center: Vector2, colors: Dictionary) -> void:
	var accent: Color = colors["accent"]
	var danger: Color = colors["danger"]
	var ink: Color = colors["ink"]
	# Glow rings.
	for k in range(5, 0, -1):
		draw_circle(center, 88 + k * 13, Color(danger, 0.035 + k * 0.012), false, 2, true)
	# Stand and lanyard.
	draw_rect(Rect2(center + Vector2(-40, 96), Vector2(80, 10)), Color("2a222e"))
	draw_rect(Rect2(center + Vector2(-9, 78), Vector2(18, 22)), Color("2a222e"))
	draw_rect(Rect2(center + Vector2(-3, 86), Vector2(6, 38)), Color(danger, 0.9))
	draw_rect(Rect2(center + Vector2(-10, 120), Vector2(20, 14)), Color(accent))
	_text(Vector2(center.x - 7, center.y + 131), "IR", 8, Color("160f18"))
	# CRT shell.
	draw_rect(Rect2(center + Vector2(-96, -88), Vector2(192, 168)), Color("241b29"))
	draw_rect(Rect2(center + Vector2(-96, -88), Vector2(192, 168)), BORDER_LIGHT, false, 2.0)
	draw_rect(Rect2(center + Vector2(-80, -72), Vector2(160, 122)), Color("101d1c"))
	# Demon horns.
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-82, -82), center + Vector2(-128, -136), center + Vector2(-44, -100),
	]), danger)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(82, -82), center + Vector2(128, -136), center + Vector2(44, -100),
	]), danger)
	# Face on the screen: angry eyes, smile, tiny tie.
	draw_rect(Rect2(center + Vector2(-48, -38), Vector2(30, 10)), accent)
	draw_rect(Rect2(center + Vector2(18, -38), Vector2(30, 10)), accent)
	draw_rect(Rect2(center + Vector2(-40, -26), Vector2(10, 8)), Color("f5efe0"))
	draw_rect(Rect2(center + Vector2(30, -26), Vector2(10, 8)), Color("f5efe0"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-34, 4), center + Vector2(-20, 22), center + Vector2(0, 26),
		center + Vector2(20, 22), center + Vector2(34, 4), center + Vector2(24, 10),
		center + Vector2(12, 15), center + Vector2(0, 16), center + Vector2(-12, 15), center + Vector2(-24, 10),
	]), danger)
	for k in 3:
		draw_rect(Rect2(center + Vector2(-18 + k * 14, 16), Vector2(8, 8)), ink)
	draw_rect(Rect2(center + Vector2(-4, 30), Vector2(8, 18)), accent)
	# Screen scanlines and a small "ON AIR" badge.
	for y in range(-70, 50, 5):
		draw_rect(Rect2(center + Vector2(-80, y), Vector2(160, 1)), Color(1, 1, 1, 0.03))
	draw_rect(Rect2(center + Vector2(-86, -102), Vector2(52, 12)), Color(danger))
	_text(Vector2(center.x - 82, center.y - 92), "ON AIR", 8, Color("140e12"))



func _hazard_band(y: float, color: Color) -> void:
	for k in 25:
		draw_colored_polygon(PackedVector2Array([
			Vector2(k * 40, y),
			Vector2(k * 40 + 22, y),
			Vector2(k * 40 + 12, y + 12),
			Vector2(k * 40 - 10, y + 12),
		]), color if k % 2 == 0 else Color("161016"))


func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_right(pos: Vector2, text: String, size: int, color: Color) -> void:
	var measured := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(ThemeDB.fallback_font, pos - Vector2(measured.x, 0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
