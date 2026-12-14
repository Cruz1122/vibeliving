extends Control
## Doom-style diegetic HUD for the "Infernal Resources" cartridge.
## Drawn inside the TV SubViewport: reactive corporate face, health, armor,
## ammo, weapon, keycards, secret counter, messages, Game Over / Victory and
## the satirical credits screen. The HUD only reads game state; it never
## mutates it and it is not part of step()'s allocation-free path.

const INK := Color("f3ead8")
const MUTED := Color("9d8f88")
const PANEL := Color("17131b")
const PANEL_LIGHT := Color("241d27")
const BORDER := Color("4b3b46")
const RED := Color("d94833")
const BLUE := Color("4b8fff")
const GREEN := Color("71d689")
const GOLD := Color("f0bb4f")

var game


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if game == null or not game.is_started():
		return
	var base := Vector2(960.0, 540.0)
	var s := minf(size.x / base.x, size.y / base.y)
	var offset := (size - base * s) * 0.5
	# Full-screen feedback stays outside the virtual 960x540 frame.
	var damage_flash: float = game.get_damage_flash()
	if damage_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.04, 0.02, 0.34 * damage_flash))
	draw_set_transform(offset, 0.0, Vector2(s, s))
	var credits_visible: bool = game.is_credits_visible()
	var game_over: bool = game.is_game_over()
	var victory: bool = game.is_victory()
	var modal: bool = credits_visible or game_over or victory
	if not modal:
		_draw_top()
		_draw_crosshair()
		_draw_status_bar()
		_draw_messages()
	if game_over:
		_draw_game_over()
	elif victory:
		_draw_victory()
	if credits_visible:
		_draw_credits()


func _draw_top() -> void:
	_text_center(Vector2(480, 36), "INFERNAL RESOURCES", 20, INK)


func _draw_status_bar() -> void:
	var bar := Rect2(0, 452, 960, 88)
	draw_rect(bar, PANEL)
	draw_rect(Rect2(0, 452, 960, 3), RED)
	draw_rect(Rect2(0, 455, 960, 1), Color("6b2a24"))
	# Face panel.
	draw_rect(Rect2(12, 461, 80, 70), Color("0f0c12"))
	draw_rect(Rect2(12, 461, 80, 70), BORDER, false, 1.0)
	_draw_face(Vector2(52, 497))
	# Health, armor, ammo, weapon.
	_panel(Rect2(101, 461, 112, 70))
	_text(Vector2(109, 476), "SALUD", 10, MUTED)
	var hp_ratio: float = clampf(game.get_health() / 100.0, 0.0, 1.0)
	_text(Vector2(109, 512), "%03d%%" % int(game.get_health()), 28,
		RED if hp_ratio < 0.35 else INK)
	draw_rect(Rect2(109, 520, 96, 5), Color("321c1c"))
	draw_rect(Rect2(109, 520, 96 * hp_ratio, 5), RED if hp_ratio < 0.35 else GREEN)
	_panel(Rect2(221, 461, 112, 70))
	_text(Vector2(229, 476), "ARMADURA", 10, MUTED)
	var ar_ratio: float = clampf(game.get_armor() / 100.0, 0.0, 1.0)
	_text(Vector2(229, 512), "%03d%%" % int(game.get_armor()), 28, BLUE)
	draw_rect(Rect2(229, 520, 96, 5), Color("1a2438"))
	draw_rect(Rect2(229, 520, 96 * ar_ratio, 5), BLUE)
	_panel(Rect2(341, 461, 120, 70))
	_text(Vector2(349, 476), "MUNICIÓN", 10, MUTED)
	_text(Vector2(349, 512), "%03d" % game.get_ammo(), 28, GOLD)
	_text(Vector2(404, 512), "balas" if game.get_weapon() == 0 else "cartuchos", 10, MUTED)
	_panel(Rect2(469, 461, 166, 70))
	_text(Vector2(477, 476), "ARMA", 10, MUTED)
	_text(Vector2(477, 501), game.get_weapon_name(), 23, INK)
	_draw_weapon_icon(Vector2(590, 498), game.get_weapon())
	_text(Vector2(477, 518), "1 pistola · 2 escopeta", 10, MUTED)
	# Keycards.
	_panel(Rect2(643, 461, 138, 70))
	_text(Vector2(651, 476), "TARJETAS", 10, MUTED)
	_keycard(Vector2(663, 500), "RRHH", BLUE, game.has_key(0))
	_keycard(Vector2(717, 500), "CFO", RED, game.has_key(1))
	# Kills / secret / contract.
	_panel(Rect2(789, 461, 159, 70))
	_text(Vector2(797, 476), "CONTRATO", 10, MUTED)
	_text(Vector2(797, 496), "BAJAS %d/%d" % [game.get_kills(), game.get_enemy_count()], 13, INK)
	_text(Vector2(797, 513), "SECRETO %s" % ("SÍ" if game.is_secret_found() else "NO"), 11,
		GREEN if game.is_secret_found() else MUTED)
	_text(Vector2(797, 527), "PISO 13 · NDA", 10, MUTED)


func _panel(rect: Rect2) -> void:
	draw_rect(rect, PANEL_LIGHT)
	draw_rect(rect, BORDER, false, 1.0)
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 2), Color("5f2b27"))


func _draw_face(center: Vector2) -> void:
	var hp: float = clampf(game.get_health() / 100.0, 0.0, 1.0)
	var pain: float = maxf(1.0 - hp, game.get_damage_flash())
	var skin := Color("c58a63").lerp(Color("8b4b45"), pain * 0.7)
	var shadow := skin.darkened(0.28)
	var eye_white := Color("f4efe2")
	var dead: bool = game.is_game_over()
	# Shoulders and corporate tie.
	draw_rect(Rect2(center + Vector2(-23, 19), Vector2(46, 16)), Color("2c2a36"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-4, 21), center + Vector2(4, 21), center + Vector2(6, 34), center + Vector2(0, 38), center + Vector2(-6, 34),
	]), Color("a63b34"))
	# Head, ears and hair.
	draw_rect(Rect2(center + Vector2(-17, -25), Vector2(34, 38)), skin)
	draw_rect(Rect2(center + Vector2(-20, -18), Vector2(5, 12)), shadow)
	draw_rect(Rect2(center + Vector2(15, -18), Vector2(5, 12)), shadow)
	draw_rect(Rect2(center + Vector2(-17, -25), Vector2(34, 7)), Color("3a2c2a"))
	draw_rect(Rect2(center + Vector2(-18, -20), Vector2(4, 8)), Color("3a2c2a"))
	draw_rect(Rect2(center + Vector2(14, -20), Vector2(4, 8)), Color("3a2c2a"))
	# Eyes: pupil offset reacts to movement; X eyes when dead.
	if dead:
		for side in [-1.0, 1.0]:
			var eye := center + Vector2(side * 8, -8)
			draw_line(eye + Vector2(-4, -3), eye + Vector2(4, 3), Color("3a2224"), 1.6)
			draw_line(eye + Vector2(-4, 3), eye + Vector2(4, -3), Color("3a2224"), 1.6)
	else:
		var look := Vector2(clampf(sin(game.get_bob() * 0.25) * 2.2, -2.0, 2.0), 0.0)
		for side in [-1.0, 1.0]:
			var eye := center + Vector2(side * 8, -9)
			draw_rect(Rect2(eye + Vector2(-5, -3), Vector2(10, 6)), eye_white)
			draw_rect(Rect2(eye + Vector2(-2 + look.x, -2), Vector2(4, 4)), Color("24202a"))
		# Brows turn angry as health drops.
		var brow_y := -15.0 + pain * 2.0
		draw_line(center + Vector2(-13, brow_y), center + Vector2(-3, brow_y + 2), Color("3a2c2a"), 1.8)
		draw_line(center + Vector2(3, brow_y + 2), center + Vector2(13, brow_y), Color("3a2c2a"), 1.8)
	# Mouth: smirk, gritted teeth or scream.
	if dead:
		draw_rect(Rect2(center + Vector2(-8, 5), Vector2(16, 3)), Color("4b2328"))
	elif hp > 0.65:
		draw_line(center + Vector2(-8, 6), center + Vector2(8, 4), Color("5b3030"), 1.8)
	elif hp > 0.3:
		draw_rect(Rect2(center + Vector2(-9, 4), Vector2(18, 5)), Color("f0e6d2"))
		for k in 4:
			draw_line(center + Vector2(-7 + k * 4, 4), center + Vector2(-7 + k * 4, 9), Color("5b3030"), 1.0)
	else:
		draw_rect(Rect2(center + Vector2(-8, 3), Vector2(16, 8)), Color("481f25"))
		draw_rect(Rect2(center + Vector2(-5, 3), Vector2(10, 2)), Color("c95b4f"))
	# Blood streaks and sweat.
	if hp < 0.6:
		draw_rect(Rect2(center + Vector2(-16, -13), Vector2(2, 12)), Color("8f2f2a"))
	if hp < 0.3:
		draw_rect(Rect2(center + Vector2(13, -11), Vector2(2, 9)), Color("8f2f2a"))
		draw_rect(Rect2(center + Vector2(-3, 15), Vector2(2, 7)), Color("8f2f2a"))
	if hp < 0.5:
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(17, -16), center + Vector2(21, -13), center + Vector2(17, -6),
		]), Color("9fdcff"))


func _draw_weapon_icon(at: Vector2, weapon: int) -> void:
	if weapon == 1:
		draw_rect(Rect2(at + Vector2(-34, -3), Vector2(62, 5)), Color("6f6878"))
		draw_rect(Rect2(at + Vector2(-30, 2), Vector2(16, 4)), Color("8b5c3f"))
		draw_rect(Rect2(at + Vector2(24, -4), Vector2(8, 7)), Color("6f6878"))
	else:
		draw_rect(Rect2(at + Vector2(-14, -5), Vector2(30, 7)), Color("6f6878"))
		draw_rect(Rect2(at + Vector2(-12, 2), Vector2(8, 15)), Color("4a3844"))


func _keycard(at: Vector2, label: String, color: Color, owned: bool) -> void:
	var card := Rect2(at, Vector2(43, 27))
	draw_rect(card, color if owned else Color("262229"))
	draw_rect(card, color if owned else Color("403a44"), false, 1.0)
	draw_rect(Rect2(at + Vector2(4, 4), Vector2(13, 5)), Color("f3ead8") if owned else Color("5b525c"))
	_text(Vector2(at.x + 4, at.y + 22), label, 8, Color("121018") if owned else Color("6f6672"))


func _draw_crosshair() -> void:
	var center := Vector2(480, 262)
	if game.is_credits_visible() or game.is_game_over() or game.is_victory():
		return
	draw_rect(Rect2(center + Vector2(-7, -1), Vector2(5, 2)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(2, -1), Vector2(5, 2)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, -7), Vector2(2, 5)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, 2), Vector2(2, 5)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, -1), Vector2(2, 2)), GOLD)
	var hit_marker: float = game.get_hit_marker()
	if hit_marker > 0.0:
		var c := Color(1.0, 0.3, 0.2, hit_marker * 4.0)
		draw_line(center + Vector2(-9, -9), center + Vector2(-4, -4), c, 2.0)
		draw_line(center + Vector2(9, -9), center + Vector2(4, -4), c, 2.0)
		draw_line(center + Vector2(-9, 9), center + Vector2(-4, 4), c, 2.0)
		draw_line(center + Vector2(9, 9), center + Vector2(4, 4), c, 2.0)


func _draw_messages() -> void:
	var message_timer: float = game.get_message_timer()
	var message: String = game.get_message()
	if message_timer <= 0.0 or message.is_empty():
		return
	var alpha := clampf(message_timer, 0.0, 1.0)
	var width := 520.0
	var rect := Rect2(220, 92, width, 34)
	draw_rect(rect, Color(0.03, 0.02, 0.04, 0.72 * alpha))
	draw_rect(Rect2(rect.position.x, rect.position.y, 4, rect.size.y), Color(0.94, 0.3, 0.2, alpha))
	draw_string(ThemeDB.fallback_font, Vector2(236, 115), message,
		HORIZONTAL_ALIGNMENT_LEFT, width - 28, 15, Color(0.98, 0.94, 0.84, alpha))


func _draw_game_over() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.04, 0.01, 0.02, 0.97))
	_hazard_band(158)
	_text_center(Vector2(480, 238), "GAME OVER", 54, RED)
	_text_center(Vector2(480, 276), "RRHH canceló tu contrato.", 18, INK)
	_text_center(Vector2(480, 306), "Motivo: bajo rendimiento existencial.", 12, MUTED)
	_text_center(Vector2(480, 360), "BAJAS %d/%d · SECRETO %s" % [
		game.get_kills(), game.get_enemy_count(), "SÍ" if game.is_secret_found() else "NO"], 13, GOLD)
	_text_center(Vector2(480, 396), "R: reintentar   ·   C/Enter/clic: créditos", 18, INK)
	_text_center(Vector2(480, 424), "El sindicato no responde.", 10, MUTED)


func _draw_victory() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.02, 0.06, 0.03, 0.97))
	_hazard_band(158)
	_text_center(Vector2(480, 232), "VICTORIA", 58, GREEN)
	_text_center(Vector2(480, 272), "El CEO ha sido despedido.", 20, INK)
	_text_center(Vector2(480, 300), "El nuevo organigrama incluye un portal de ascenso.", 12, MUTED)
	_text_center(Vector2(480, 350), "BAJAS %d/%d · SECRETO %s · HP %d%%" % [
		game.get_kills(), game.get_enemy_count(), "SÍ" if game.is_secret_found() else "NO",
		int(game.get_health())], 13, GOLD)
	_text_center(Vector2(480, 394), "R: reiniciar   ·   Enter/C/clic: créditos", 18, INK)
	_text_center(Vector2(480, 420), "No se pagaron horas extra a ningún demonio.", 10, MUTED)


func _draw_credits() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color(0.025, 0.015, 0.03, 0.985))
	# Scanlines and hazard frame.
	for y in range(0, 540, 4):
		draw_rect(Rect2(0, y, 960, 1), Color(1, 1, 1, 0.018))
	_hazard_band(90)
	_hazard_band(438)
	_text_center(Vector2(480, 140), "INFERNAL RESOURCES", 36, GOLD)
	_text_center(Vector2(480, 164), "CRÉDITOS · WASTESTATION CARTUCHO 5", 12, MUTED)
	var lines: Array = game.get_credits_lines()
	var y := 206.0
	for k in lines.size():
		var line: String = lines[k]
		# Alternate the bullet colors (the old y-parity test was always red).
		draw_rect(Rect2(194, y - 10, 4, 12), RED if k % 2 == 0 else GOLD)
		draw_string(ThemeDB.fallback_font, Vector2(212, y), line,
			HORIZONTAL_ALIGNMENT_LEFT, 620, 16, INK)
		y += 30.0
	_text_center(Vector2(480, 470), "Enter/C/clic: volver   ·   R: reiniciar el infierno", 14, GOLD)
	_text_center(Vector2(480, 492), "© 20XX Sinergia Infernal S.A. · Todos los pecados reservados.", 11, MUTED)



func _hazard_band(y: float) -> void:
	for k in 24:
		var color := GOLD if k % 2 == 0 else Color("161016")
		draw_colored_polygon(PackedVector2Array([
			Vector2(k * 40, y),
			Vector2(k * 40 + 22, y),
			Vector2(k * 40 + 12, y + 10),
			Vector2(k * 40 - 10, y + 10),
		]), color)


func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_center(pos: Vector2, text: String, size: int, color: Color) -> void:
	var measured := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(ThemeDB.fallback_font, pos - Vector2(measured.x * 0.5, 0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
