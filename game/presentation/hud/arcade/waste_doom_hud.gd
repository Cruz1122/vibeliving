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
	if game._damage_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.04, 0.02, 0.34 * game._damage_flash))
	draw_set_transform(offset, 0.0, Vector2(s, s))
	var modal: bool = game._credits or game._game_over or game._victory
	if not modal:
		_draw_top()
		_draw_crosshair()
		_draw_weapon(offset, s)
		_draw_status_bar()
		_draw_messages()
	if game._game_over:
		_draw_game_over()
	elif game._victory:
		_draw_victory()
	if game._credits:
		_draw_credits()


func _draw_top() -> void:
	var room: String = game.get_room_name()
	var badge := Rect2(18, 16, 12, 12)
	draw_rect(badge, RED)
	draw_rect(badge.grow(-3), GOLD)
	_text(Vector2(38, 27), "PISO 13 · INFERNAL RESOURCES", 11, MUTED)
	_text(Vector2(38, 47), room.to_upper(), 21, INK)
	var objective: String = _objective()
	_text(Vector2(38, 67), objective, 11, GOLD)
	var kills := "BAJAS %d/%d" % [game.get_kills(), game.get_enemy_count()]
	_text_right(Vector2(942, 27), kills, 12, INK)
	var secret := "SECRETO %s" % ("1/1" if game.is_secret_found() else "0/1")
	_text_right(Vector2(942, 47), secret, 11, GREEN if game.is_secret_found() else MUTED)
	var exit := "PORTAL ABIERTO" if game.is_exit_active() else "PORTAL BLOQUEADO"
	_text_right(Vector2(942, 67), exit, 11, GREEN if game.is_exit_active() else RED)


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
	var pain: float = maxf(1.0 - hp, game._damage_flash)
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
		var look := Vector2(clampf(sin(game._bob * 0.25) * 2.2, -2.0, 2.0), 0.0)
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
	if game._credits or game._game_over or game._victory:
		return
	draw_rect(Rect2(center + Vector2(-7, -1), Vector2(5, 2)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(2, -1), Vector2(5, 2)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, -7), Vector2(2, 5)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, 2), Vector2(2, 5)), Color(1, 1, 1, 0.8))
	draw_rect(Rect2(center + Vector2(-1, -1), Vector2(2, 2)), GOLD)
	if game._hit_marker > 0.0:
		var c := Color(1.0, 0.3, 0.2, game._hit_marker * 4.0)
		draw_line(center + Vector2(-9, -9), center + Vector2(-4, -4), c, 2.0)
		draw_line(center + Vector2(9, -9), center + Vector2(4, -4), c, 2.0)
		draw_line(center + Vector2(-9, 9), center + Vector2(-4, 4), c, 2.0)
		draw_line(center + Vector2(9, 9), center + Vector2(4, 4), c, 2.0)


func _draw_messages() -> void:
	if game._message_timer <= 0.0 or game._message.is_empty():
		return
	var alpha := clampf(game._message_timer, 0.0, 1.0)
	var width := 520.0
	var rect := Rect2(220, 92, width, 34)
	draw_rect(rect, Color(0.03, 0.02, 0.04, 0.72 * alpha))
	draw_rect(Rect2(rect.position.x, rect.position.y, 4, rect.size.y), Color(0.94, 0.3, 0.2, alpha))
	draw_string(ThemeDB.fallback_font, Vector2(236, 115), game._message,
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


## Doom-style 2D weapon overlay. Crisp at the TV resolution, zero 3D draw calls,
## and immediately readable as a pistol or a shotgun (the 3D world stays
## first-person). Recoil, bob and the muzzle flash are driven by game state.
func _draw_weapon(offset: Vector2, s: float) -> void:
	var recoil: float = game._recoil
	var bob: float = sin(game._bob) * 1.8
	var base := offset + Vector2(760.0, 412.0 + bob - recoil * 16.0) * s
	var angle := (0.30 if game.get_weapon() == 0 else 0.20) + recoil * 0.07
	draw_set_transform(base, angle, Vector2(s, s))
	if game.get_weapon() == 1:
		_draw_shotgun_sprite()
		if game._muzzle > 0.0:
			_draw_muzzle_flash(Vector2(-266, -9))
	else:
		_draw_pistol_sprite()
		if game._muzzle > 0.0:
			_draw_muzzle_flash(Vector2(-188, -6))
	draw_set_transform(offset, 0.0, Vector2(s, s))


func _draw_pistol_sprite() -> void:
	var dark := Color("15131a")
	var metal := Color("2c2a35")
	var light := Color("57525f")
	var skin := Color("c78d67")
	var glove := Color("2f3b36")
	# Forearm and hand.
	draw_colored_polygon(PackedVector2Array([
		Vector2(18, 26), Vector2(76, 78), Vector2(136, 86), Vector2(88, 26), Vector2(34, 12),
	]), Color("0e0c11"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(20, 24), Vector2(72, 72), Vector2(124, 78), Vector2(82, 24), Vector2(38, 10),
	]), skin)
	# Grip and trigger guard.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, 4), Vector2(16, 4), Vector2(26, 64), Vector2(2, 72),
	]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12, 10), Vector2(11, 10), Vector2(18, 58), Vector2(5, 64),
	]), Color("3c3542"))
	for k in 4:
		draw_line(Vector2(-10 + k * 1.5, 18 + k * 10), Vector2(13, 20 + k * 10), Color("1c1a22"), 1.5)
	draw_rect(Rect2(-22, 18, 32, 4), dark)
	draw_rect(Rect2(-22, 18, 4, 18), dark)
	# Slide, ejection port and barrel.
	draw_rect(Rect2(-120, -20, 146, 38), dark)
	draw_rect(Rect2(-116, -16, 138, 30), metal)
	draw_rect(Rect2(-116, -16, 138, 7), light)
	draw_rect(Rect2(-102, -8, 56, 10), Color("131218"))
	draw_rect(Rect2(-48, -8, 18, 10), Color("3f3a47"))
	draw_rect(Rect2(-184, -14, 70, 24), dark)
	draw_rect(Rect2(-181, -12, 64, 18), light)
	draw_rect(Rect2(-181, -12, 64, 4), Color("817b88"))
	draw_rect(Rect2(-186, -16, 6, 28), GOLD)
	draw_rect(Rect2(-118, -28, 9, 8), GOLD)
	draw_rect(Rect2(-38, -26, 8, 7), GOLD)
	# Gloved hand over the grip.
	draw_rect(Rect2(-7, 21, 32, 32), glove)
	for k in 3:
		draw_rect(Rect2(-2 + k * 8, 29, 6, 20), skin)
	draw_rect(Rect2(-7, 21, 32, 32), Color("0e0c11"), false, 1.5)


func _draw_shotgun_sprite() -> void:
	var dark := Color("15131a")
	var metal := Color("3b3844")
	var light := Color("6b6575")
	var wood := Color("6b4b34")
	var wood_light := Color("8a6244")
	var skin := Color("c78d67")
	var glove := Color("2f3b36")
	# Wooden stock and forearm.
	draw_colored_polygon(PackedVector2Array([
		Vector2(18, -8), Vector2(92, 10), Vector2(126, 74), Vector2(58, 84), Vector2(12, 30),
	]), dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(24, -4), Vector2(86, 14), Vector2(114, 68), Vector2(60, 76), Vector2(20, 30),
	]), wood)
	draw_colored_polygon(PackedVector2Array([
		Vector2(30, 2), Vector2(78, 18), Vector2(92, 38), Vector2(54, 32),
	]), wood_light)
	# Receiver.
	draw_rect(Rect2(-54, -26, 116, 50), dark)
	draw_rect(Rect2(-50, -22, 108, 42), metal)
	draw_rect(Rect2(-50, -22, 108, 7), light)
	draw_rect(Rect2(-28, -12, 58, 10), Color("19171e"))
	# Twin barrels.
	for row in 2:
		var y := -18.0 + row * 14.0
		draw_rect(Rect2(-264, y, 222, 18), dark)
		draw_rect(Rect2(-260, y + 2, 214, 14), metal)
		draw_rect(Rect2(-260, y + 2, 214, 4), light)
	draw_rect(Rect2(-266, -22, 8, 52), GOLD)
	draw_rect(Rect2(-236, -30, 9, 8), GOLD)
	# Pump.
	draw_rect(Rect2(-184, 6, 76, 28), dark)
	draw_rect(Rect2(-180, 9, 68, 22), wood)
	for k in 4:
		draw_line(Vector2(-174 + k * 16, 11), Vector2(-168 + k * 16, 29), wood_light, 2.0)
	# Hands.
	draw_rect(Rect2(-142, 24, 34, 30), glove)
	draw_rect(Rect2(-10, 30, 38, 32), glove)
	for k in 3:
		draw_rect(Rect2(-4 + k * 9, 38, 7, 20), skin)
	draw_rect(Rect2(-142, 24, 34, 30), Color("0e0c11"), false, 1.5)


func _draw_muzzle_flash(at: Vector2) -> void:
	var alpha: float = clampf(game._muzzle * 18.0, 0.0, 1.0)
	if alpha <= 0.0:
		return
	draw_circle(at, 17.0, Color(1.0, 0.55, 0.12, alpha * 0.7))
	draw_circle(at, 9.0, Color(1.0, 0.86, 0.45, alpha))
	draw_circle(at, 4.0, Color(1.0, 0.98, 0.82, alpha))
	for k in 6:
		var angle: float = k * PI / 3.0 + game._time * 4.0
		var tip := at + Vector2(cos(angle), sin(angle)) * 24.0
		draw_line(at, tip, Color(1.0, 0.72, 0.24, alpha), 3.0)


func _hazard_band(y: float) -> void:
	for k in 24:
		var color := GOLD if k % 2 == 0 else Color("161016")
		draw_colored_polygon(PackedVector2Array([
			Vector2(k * 40, y),
			Vector2(k * 40 + 22, y),
			Vector2(k * 40 + 12, y + 10),
			Vector2(k * 40 - 10, y + 10),
		]), color)


func _objective() -> String:
	if not game.has_key(0) and not game.is_door_open(0):
		return "OBJETIVO: tarjeta AZUL en Recepción"
	if not game.has_key(1) and not game.is_door_open(1):
		return "OBJETIVO: tarjeta ROJA en Sinergia"
	if not game.is_exit_active():
		return "OBJETIVO: despedir al CEO en Junta Eterna"
	return "OBJETIVO: cruzar el portal de ascenso"


func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_right(pos: Vector2, text: String, size: int, color: Color) -> void:
	var measured := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(ThemeDB.fallback_font, pos - Vector2(measured.x, 0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_center(pos: Vector2, text: String, size: int, color: Color) -> void:
	var measured := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(ThemeDB.fallback_font, pos - Vector2(measured.x * 0.5, 0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
