extends SceneTree
## Section H regression test: arcade QA, UI and credits (#188, R4).
##
## Drives the five WasteStation cartridges through catalog -> cabinet menu ->
## credits -> menu -> play -> menu at 1280x720 and 960x540. It uses real mouse
## input through a SubViewport (not pressed.emit()) for the menu buttons and the
## catalog "Jugar"/"Créditos" buttons, and asserts that no menu, credits or in-game text
## overflows its frame at either TV size.
##
## Also locks the bugs fixed in this pass:
##   - Pulso Verde's title band wave crossed its own title.
##   - HUD status/score lines were clipped at 960x540.
##   - The catalog "ABRIR MENÚ" badge was a dead click target.
##   - Doom's in-game credits could not be closed with Enter/click on game over,
##     and Esc left the whole session instead of closing the credits first.
##
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_ui.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"
const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")
const DESIGN := Vector2(1280, 720)

var _failures: int = 0
var _checks: int = 0
var _viewport: SubViewport
var _screen: Control


func _initialize() -> void:
	await _test_size(Vector2i(1280, 720), "1280x720")
	await _test_size(Vector2i(960, 540), "960x540")
	await _test_doom_credits_paths()
	await _test_arcade_perf_invariants()
	await create_timer(0.2).timeout
	if _failures == 0:
		print("PASS test_arcade_ui (%d checks)" % _checks)
	quit(0 if _failures == 0 else 1)


func _test_size(size_px: Vector2i, tag: String) -> void:
	await _mount(size_px)
	print("-- ", tag)
	var catalog: Control = _screen._tv_catalog
	_check(_screen.get_screen_state() == &"catalog", "%s: catalog is the first screen" % tag)
	for i in Cabinet.count():
		var rect: Rect2 = catalog.card_rect(i)
		_check(Rect2(Vector2.ZERO, catalog.DESIGN).encloses(rect), "%s: card %d is inside the design space" % [tag, i])
		_check(catalog.CHROME_FONT.get_string_size(Cabinet.title(i), HORIZONTAL_ALIGNMENT_LEFT, -1, catalog.NAME_SIZE).x
			<= catalog.NAME_W - 30.0 + 0.5, "%s: card %d name fits beside its tile" % [tag, i])
		_check(catalog.CHROME_FONT.get_string_size(Cabinet.credits(i)[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			<= catalog.DESC_W * 2.0 - 40.0, "%s: card %d detail fits in two lines" % [tag, i])
	# The "Jugar" button must open the card actually selected; there is no CABINA badge.
	catalog.index = 4
	await _click(catalog.design_offset() + catalog.OPEN_RECT.get_center() * catalog.get_zoom())
	_check(_screen.get_screen_state() == &"menu" and _screen.get_menu_cartridge() == 4,
		"%s: the Jugar button opens the selected cabinet" % tag)
	_screen._menu.back_button.pressed.emit()
	await process_frame
	# The secondary "Créditos" button opens that cabinet's credits.
	catalog.index = 1
	await _click(catalog.design_offset() + catalog.CREDITS_RECT.get_center() * catalog.get_zoom())
	_check(_screen.get_screen_state() == &"credits" and _screen.get_menu_cartridge() == 1,
		"%s: the Créditos button opens the selected cabinet credits" % tag)
	_screen.back()
	_screen._menu.back_button.pressed.emit()
	await process_frame
	_check(_screen.get_screen_state() == &"catalog", "%s: credits path returns to the catalog" % tag)
	# Keyboard: down focuses Créditos, Enter opens them.
	_screen._unhandled_input(_action(&"ui_down"))
	_check(catalog.get_focused_button() == 1, "%s: ui_down focuses Créditos" % tag)
	_screen._unhandled_input(_action(&"ui_accept"))
	_check(_screen.get_screen_state() == &"credits", "%s: Enter on Créditos opens the credits" % tag)
	_screen.back()
	_screen._menu.back_button.pressed.emit()
	await process_frame
	_screen._unhandled_input(_action(&"ui_up"))
	var catalog_source := FileAccess.get_file_as_string("res://game/presentation/hud/arcade/tv_catalog.gd")
	_check(not catalog_source.contains("CABINA"), "%s: the CABINA badge is gone" % tag)
	# A card click still works at both sizes.
	var card_point: Vector2 = catalog.card_rect(2).get_center() * catalog.get_zoom() + catalog.design_offset()
	await _click(card_point)
	_check(_screen.get_screen_state() == &"menu" and _screen.get_menu_cartridge() == 2,
		"%s: a card click opens its cabinet menu" % tag)
	_screen._menu.back_button.pressed.emit()
	await process_frame
	for i in Cabinet.count():
		_screen.open_menu(i)
		await process_frame
		_check(_screen.get_screen_state() == &"menu", "%s: cabinet %d opens its menu" % [tag, i])
		_check_menu_layout(i, tag)
		if i == 1:
			_check_pulse_decor(tag)
		# Mouse: Credits -> Back to menu.
		await _click(_screen._menu.credits_button.get_global_rect().get_center())
		_check(_screen.get_screen_state() == &"credits", "%s: cabinet %d credits open by mouse" % [tag, i])
		_check(_screen._menu.credits_body.text == Cabinet.credits_text(i),
			"%s: cabinet %d shows its own credits" % [tag, i])
		_check(not _screen._menu.credits_body.text.strip_edges().is_empty(),
			"%s: cabinet %d credits are not empty" % [tag, i])
		_check_credits_layout(i, tag)
		if i == 0:
			# Enter must close the credits even if no button owns the focus.
			_viewport.gui_release_focus()
			_screen._unhandled_input(_action(&"ui_accept"))
			_check(_screen.get_screen_state() == &"menu",
				"%s: cabinet %d Enter closes the credits without focus" % [tag, i])
			_screen.open_credits()
			await process_frame
		await _click(_screen._menu.credits_back_button.get_global_rect().get_center())
		_check(_screen.get_screen_state() == &"menu", "%s: cabinet %d credits return to the menu" % [tag, i])
		# Mouse: Jugar -> pending -> playing.
		var starts: Array[String] = []
		var start_cb := func() -> void: starts.append("start")
		_screen.session_start_requested.connect(start_cb)
		await _click(_screen._menu.play_button.get_global_rect().get_center())
		_check(starts.size() == 1 and _screen.is_start_pending(),
			"%s: cabinet %d Jugar asks the domain once" % [tag, i])
		_screen.set_session_active(true)
		await process_frame
		_check(_screen.get_screen_state() == &"playing" and _screen.is_session_active(),
			"%s: cabinet %d starts playing" % [tag, i])
		_check(_screen.get_cartridge_module().is_visible_in_tree(),
			"%s: cabinet %d shows its cartridge module" % [tag, i])
		for tick in 30:
			_screen.step(1.0 / 60.0)
		_check_hud_layout(i, tag)
		_check_long_hud_score(i, tag)
		if i == 0:
			_check_taco_terminal_status(tag)
		# Exit only asks the domain; the shared screen waits for the answer.
		# Cabinet 0 proves the HUD Salir button with a real mouse click; the rest
		# use Esc so both paths are covered at each size.
		var ends: Array[String] = []
		var end_cb := func() -> void: ends.append("end")
		_screen.session_end_requested.connect(end_cb)
		if i == 0:
			await _click(_screen._exit.get_global_rect().get_center())
		else:
			_screen._unhandled_input(_action(&"ui_cancel"))
		_check(ends.size() == 1 and _screen.get_screen_state() == &"playing",
			"%s: cabinet %d Exit asks the domain and stays" % [tag, i])
		_screen.set_session_active(false)
		await process_frame
		_check(_screen.get_screen_state() == &"menu", "%s: cabinet %d returns to its menu" % [tag, i])
		_screen.session_start_requested.disconnect(start_cb)
		_screen.session_end_requested.disconnect(end_cb)
		_screen._menu.back_button.pressed.emit()
		await process_frame
		_check(_screen.get_screen_state() == &"catalog", "%s: cabinet %d returns to the catalog" % [tag, i])
	# Keyboard at this size: arrows select, Enter opens, focus ring navigates,
	# Enter on Volver returns, Esc closes the catalog.
	catalog.index = 3
	_screen._unhandled_input(_action(&"ui_right"))
	_check(catalog.index == 4, "%s: keyboard right reaches the fifth card" % tag)
	_screen._unhandled_input(_action(&"ui_accept"))
	await process_frame
	_check(_screen.get_screen_state() == &"menu" and _screen.get_menu_cartridge() == 4,
		"%s: Enter opens the fifth menu" % tag)
	_screen._unhandled_input(_action(&"ui_down"))
	_screen._unhandled_input(_action(&"ui_down"))
	_check(_viewport.gui_get_focus_owner() == _screen._menu.back_button,
		"%s: two downs reach Volver" % tag)
	_viewport.push_input(_action(&"ui_accept", true))
	_viewport.push_input(_action(&"ui_accept", false))
	await process_frame
	_check(_screen.get_screen_state() == &"catalog", "%s: Enter on Volver returns to the catalog" % tag)
	_viewport.free()
	await process_frame


func _check_menu_layout(index: int, tag: String) -> void:
	var menu: Control = _screen._menu
	var data: Dictionary = Cabinet.style(index)
	_check(menu.title_label.text == Cabinet.styled_title(index), "%s: cabinet %d menu title" % [tag, index])
	_check_label_fits(menu.title_label, "%s: cabinet %d title fits" % [tag, index])
	_check_label_fits(menu.kicker_label, "%s: cabinet %d kicker fits" % [tag, index])
	_check_label_fits(menu.tagline_label, "%s: cabinet %d tagline fits" % [tag, index])
	var visible_buttons: Array[Rect2] = []
	for button: Button in [menu.play_button, menu.credits_button, menu.back_button]:
		_check_button_fits(button, "%s: cabinet %d button %s" % [tag, index, button.name])
		var rect := _menu_design_rect(button)
		_check(Rect2(Vector2.ZERO, DESIGN).encloses(rect),
			"%s: cabinet %d button %s stays inside the design" % [tag, index, button.name])
		for other in visible_buttons:
			_check(not rect.intersects(other),
				"%s: cabinet %d button %s does not overlap another option" % [tag, index, button.name])
		visible_buttons.append(rect)
	_check(menu.play_button.text == "Jugar" and menu.credits_button.text == "Créditos"
		and menu.back_button.text == "Volver", "%s: cabinet %d menu labels are Spanish" % [tag, index])
	_check(menu.get_layout_id() == data.layout and menu.get_frame_id() == data.frame,
		"%s: cabinet %d keeps its layout and frame ids" % [tag, index])


func _check_credits_layout(index: int, tag: String) -> void:
	var menu: Control = _screen._menu
	_check_label_fits(menu.credits_title, "%s: cabinet %d credits title fits" % [tag, index])
	_check_label_fits(menu.credits_body, "%s: cabinet %d credits body fits its frame" % [tag, index])
	_check_label_fits(menu.credits_footer, "%s: cabinet %d credits footer fits" % [tag, index])
	_check_button_fits(menu.credits_back_button, "%s: cabinet %d credits back fits" % [tag, index])
	_check(menu.credits_body.position.y + menu.credits_body.size.y <= menu.credits_footer.position.y + 0.5,
		"%s: cabinet %d credits body ends before the footer" % [tag, index])
	# The footer and the back button share a line in some layouts: the footer
	# text must end before the button starts.
	var glyphs := _glyph_rect(menu.credits_footer)
	if glyphs.end.y > menu.credits_back_button.position.y and glyphs.position.y < menu.credits_back_button.get_global_rect().end.y:
		_check(glyphs.end.x <= menu.credits_back_button.get_global_rect().position.x + 0.5,
			"%s: cabinet %d credits footer does not run under the back button" % [tag, index])


func _check_hud_layout(index: int, tag: String) -> void:
	var hud: Control = _screen._hud
	for label: Label in [hud.title_label, hud.status_label, hud.score_label, hud.hint_label]:
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		_check_label_fits(label, "%s: cabinet %d HUD %s fits" % [tag, index, label.name])
	# A first pass with the design font inflates the title box past its font
	# height; the second layout then shrinks it. Both passes must be equal.
	var title_font: Font = hud.title_label.get_theme_font(&"font")
	var title_size: int = hud.title_label.get_theme_font_size(&"font_size")
	_check(hud.title_label.size.y <= title_font.get_height(title_size) + 1.5,
		"%s: cabinet %d title box matches its font (%.1f vs %.1f)" % [
			tag, index, hud.title_label.size.y, title_font.get_height(title_size)])
	# The Exit button is inside the visible game chrome and never under a label.
	_check(_screen._exit.is_visible_in_tree(), "%s: cabinet %d HUD has Exit" % [tag, index])
	_check(_design_rect(_screen._exit).intersects(Rect2(Vector2.ZERO, DESIGN)),
		"%s: cabinet %d Exit stays inside the design space" % [tag, index])
	var exit_rect: Rect2 = _screen._exit.get_global_rect()
	_check(exit_rect.position.x >= -0.5 and exit_rect.end.x <= _screen.size.x + 0.5
		and exit_rect.end.y <= _screen.size.y + 0.5,
		"%s: cabinet %d Exit stays inside the screen (%s in %s)" % [tag, index, exit_rect, _screen.size])
	if index == 3:
		# Fog's title glyphs are taller than its design frame; the status band
		# must sit fully below the title control (it used to cross the glyphs).
		_check(hud.status_label.position.y >= hud.title_label.position.y + hud.title_label.size.y + 4.0,
			"%s: cabinet %d status clears the Fog title band" % [tag, index])
	_check_hud_layout_idempotent(index, tag)
	if index == 4:
		_check(not hud.score_label.visible and not hud.status_label.visible,
			"%s: the fifth cabinet hides the generic score/status" % tag)
		_check(not _screen._hint.text.is_empty(), "%s: the fifth cabinet keeps a control hint" % tag)


## The three real Taco crash lines must keep the "R reintentar" action even at a
## four-digit distance; the old 46-character cap silently dropped it.
func _check_taco_terminal_status(tag: String) -> void:
	var taco = _screen._taco
	taco._phase = taco.PHASE_GAME_OVER
	taco.distance = 1234.0
	for result: String in ["Tropezaste con el trámite", "Te noqueó la reunión de las 8",
			"RRHH bloqueó el carril"]:
		taco.result = result
		_screen._update_score()
		_check(_screen._score_label.text.contains("R reintentar"),
			"%s: Taco game-over line keeps R reintentar (%s)" % [tag, result])
		_check_label_fits(_screen._score_label, "%s: Taco game-over line fits (%s)" % [tag, result])
	_check(_screen._hint.text.contains("R: reiniciar"), "%s: Taco hint explains R" % tag)


func _check_long_hud_score(index: int, tag: String) -> void:
	if index == 4:
		return
	var long_scores: Array[String] = [
		"12345 m · 987 monedas · x20 · escudo",
		"Nivel 5/5 · Bajas 14/14 · Vida 5 · Mejoras 5 · Velocidad",
		"Nivel 5/5 · Hada · Fragmentos 9/9 · Caídas 99",
		"Nivel 5/5 · Sombras 7 · Farol a 27 m",
	]
	var hud: Control = _screen._hud
	hud.set_texts(hud.title_label.text, hud.status_label.text, long_scores[index], hud.hint_label.text)
	_check_label_fits(hud.score_label, "%s: cabinet %d long HUD score fits" % [tag, index])


## The first layout must equal a later one. Before the two-pass fix, the first
## pass used the design font, grew the title/Exit to their unscaled minimum, and
## only a second _layout() snapped them back.
func _check_hud_layout_idempotent(index: int, tag: String) -> void:
	var hud: Control = _screen._hud
	var controls: Array[Control] = [hud.title_label, hud.status_label, hud.score_label,
		hud.hint_label, _screen._exit]
	var before: Array[Rect2] = []
	for control in controls:
		before.append(control.get_rect())
	hud._layout()
	for i in controls.size():
		var after := controls[i].get_rect()
		_check(before[i].position.is_equal_approx(after.position) and before[i].size.is_equal_approx(after.size),
			"%s: cabinet %d first HUD layout equals a later one for %s (%s vs %s)" % [
				tag, index, controls[i].name, before[i], after])


func _check_pulse_decor(tag: String) -> void:
	var menu: Control = _screen._menu
	var title_rect: Rect2 = menu.get_title_text_rect()
	var bands: Array[Rect2] = menu.get_decor_bands()
	_check(bands.size() >= 2, "%s: Pulso Verde declares its title-band decorations" % tag)
	for band in bands:
		_check(not band.intersects(title_rect),
			"%s: Pulso Verde decoration %s stays off the title %s" % [tag, band, title_rect])


func _test_doom_credits_paths() -> void:
	await _mount(Vector2i(1280, 720))
	print("-- doom credits paths")
	_screen.open_menu(4)
	_screen._menu.play_button.pressed.emit()
	_screen.set_session_active(true)
	await process_frame
	var doom = _screen._doom
	doom._victory = true
	doom._game_over = false
	doom._credits = false
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_screen._gui_input(click)
	_check(doom.is_credits_visible(), "Doom: a click opens the credits on victory")
	_screen._gui_input(click)
	_check(not doom.is_credits_visible(), "Doom: a second click closes the credits on victory")
	_screen._unhandled_input(_key(KEY_ENTER))
	_check(doom.is_credits_visible(), "Doom: Enter opens the credits on victory")
	_screen.step(0.2)
	_check(_screen._hint.text.contains("volver"), "Doom: the hint switches to the credits action")
	_screen._unhandled_input(_action(&"ui_cancel"))
	_check(not doom.is_credits_visible() and _screen.get_screen_state() == &"playing",
		"Doom: Esc closes the credits before leaving the session")
	var ends: Array[String] = []
	var end_cb := func() -> void: ends.append("end")
	_screen.session_end_requested.connect(end_cb)
	_screen._unhandled_input(_action(&"ui_cancel"))
	_check(ends == ["end"], "Doom: a second Esc asks the domain to end the session")
	_screen.set_session_active(false)
	await process_frame
	# Game over: Enter opens and closes the credits; a click also closes them.
	_screen._menu.play_button.pressed.emit()
	_screen.set_session_active(true)
	await process_frame
	doom._victory = false
	doom._game_over = true
	doom._credits = false
	_screen.step(0.2)
	_check(_screen._hint.text.contains("créditos"), "Doom: the game-over hint advertises the credits")
	_screen._unhandled_input(_key(KEY_ENTER))
	_check(doom.is_credits_visible(), "Doom: Enter opens the credits on game over")
	_screen._unhandled_input(_key(KEY_ENTER))
	_check(not doom.is_credits_visible(), "Doom: Enter closes the credits on game over")
	_screen._gui_input(click)
	_check(doom.is_credits_visible(), "Doom: a click opens the credits on game over")
	_screen._gui_input(click)
	_check(not doom.is_credits_visible(), "Doom: a click closes the credits on game over")
	_screen.set_session_active(false)
	await process_frame
	_screen.session_end_requested.disconnect(end_cb)
	_viewport.free()
	await process_frame


func _test_arcade_perf_invariants() -> void:
	print("-- arcade perf invariants")
	# 1. arcade_hud.gd: no refit or plate rebuild on repeated identical input; resize invalidates.
	await _mount(Vector2i(1280, 720))
	var hud: Control = _screen._hud
	hud.visible = true
	hud.set_cartridge(2)
	await process_frame
	var title_txt := "ÓRBITA NEÓN"
	var status_txt := "Nivel 2/5"
	var score_txt := "Nivel 2/5 · Alas · Doble salto · 3/6 · Caídas 0"
	var hint_txt := "WASD mover · Espacio saltar"
	hud.set_texts(title_txt, status_txt, score_txt, hint_txt)
	await process_frame
	_check(hud.has_method("get_fit_count") and hud.has_method("get_plate_redraw_count"),
		"arcade_hud exposes fit and plate redraw counters")
	if hud.has_method("get_fit_count") and hud.has_method("get_plate_redraw_count"):
		var fits_before: int = hud.get_fit_count()
		var redraws_before: int = hud.get_plate_redraw_count()
		for _i in 40:
			hud.set_texts(title_txt, status_txt, score_txt, hint_txt)
		_check(int(hud.get_fit_count()) == fits_before,
			"repeated identical set_texts() does not refit labels (%d -> %d)" % [fits_before, int(hud.get_fit_count())])
		_check(int(hud.get_plate_redraw_count()) == redraws_before,
			"repeated identical set_texts() does not queue readability plate redraws (%d -> %d)" % [redraws_before, int(hud.get_plate_redraw_count())])
		hud.set_texts(title_txt, status_txt, score_txt + "!", hint_txt)
		_check(int(hud.get_fit_count()) == fits_before + 1,
			"changing one HUD label refits only that label (%d -> %d)" % [fits_before, int(hud.get_fit_count())])
		_check(int(hud.get_plate_redraw_count()) == redraws_before + 1,
			"changing score queues one plate redraw (%d -> %d)" % [redraws_before, int(hud.get_plate_redraw_count())])
		var fits_before_resize: int = hud.get_fit_count()
		_viewport.size = Vector2i(960, 540)
		(_screen.get_parent() as Control).size = Vector2(960, 540)
		await process_frame
		_check(int(hud.get_fit_count()) > fits_before_resize,
			"resizing the HUD invalidates fit cache and refits labels")
		_check_label_fits(hud.score_label, "resized HUD score label still fits its frame")
	var hud_source := FileAccess.get_file_as_string("res://game/presentation/hud/arcade/arcade_hud.gd")
	var plate_idx := hud_source.find("func _draw_plate(")
	var plate_body := hud_source.substr(plate_idx, 1200) if plate_idx >= 0 else ""
	_check(not plate_body.contains("StyleBoxFlat.new()"),
		"arcade_hud._draw_plate reuses a cached StyleBoxFlat instead of allocating per draw")
	_viewport.free()
	await process_frame

	# 2. waste_arcade_2d.gd: preallocated enemy polygon and cached best_sq.
	var arcade_2d_src := FileAccess.get_file_as_string("res://game/presentation/hud/arcade/waste_arcade_2d.gd")
	var draw_idx := arcade_2d_src.find("func _draw(")
	var draw_body := arcade_2d_src.substr(draw_idx, 1200) if draw_idx >= 0 else ""
	_check(not draw_body.contains("PackedVector2Array(["),
		"waste_arcade_2d._draw allocates no PackedVector2Array per enemy")
	var survive_idx := arcade_2d_src.find("var best_sq")
	var loop_idx := arcade_2d_src.find("for i in range(1, _enemies.size())", maxi(survive_idx, 0))
	var loop_body := arcade_2d_src.substr(loop_idx, 260) if loop_idx >= 0 else arcade_2d_src
	_check(survive_idx >= 0 and not loop_body.contains("distance_squared_to(nearest)"),
		"waste_arcade_2d._survive caches best_sq instead of recomputing distance_squared_to(nearest)")
	var arcade_2d: Control = load("res://game/presentation/hud/arcade/waste_arcade_2d.gd").new()
	arcade_2d.size = Vector2(960, 540)
	root.add_child(arcade_2d)
	await process_frame
	arcade_2d.start()
	arcade_2d._enemies.append(Vector2(200, 200))
	arcade_2d._enemies.append(Vector2(560, 262))
	arcade_2d._cooldown = 0.0
	arcade_2d.step(0.016, Vector2.ZERO)
	await process_frame
	_check(arcade_2d._shots.size() == 1 and arcade_2d._directions[0].x > 0.9,
		"waste_arcade_2d fires toward the nearest enemy")
	arcade_2d.stop()
	arcade_2d.free()
	await process_frame

	# 3. waste_doom_menu.gd: redraw only when blink state or mode changes.
	var doom_menu: Control = load("res://game/presentation/hud/arcade/waste_doom_menu.gd").new()
	doom_menu.size = Vector2(960, 540)
	root.add_child(doom_menu)
	await process_frame
	_check(doom_menu.has_method("get_redraw_requests"), "waste_doom_menu exposes redraw request counter")
	if doom_menu.has_method("get_redraw_requests"):
		doom_menu.time = 0.0
		doom_menu._process(0.016)
		var idle_start: int = doom_menu.get_redraw_requests()
		for _i in 10:
			doom_menu._process(0.016)
		_check(int(doom_menu.get_redraw_requests()) == idle_start,
			"waste_doom_menu does not redraw while blink state is unchanged (%d -> %d)" % [idle_start, int(doom_menu.get_redraw_requests())])
		doom_menu._process(0.7)
		_check(int(doom_menu.get_redraw_requests()) == idle_start + 1,
			"waste_doom_menu redraws once when blink state flips (%d -> %d)" % [idle_start, int(doom_menu.get_redraw_requests())])
		doom_menu.mode = "credits"
		doom_menu._process(0.016)
		var credits_start: int = doom_menu.get_redraw_requests()
		for _i in 30:
			doom_menu._process(0.05)
		_check(int(doom_menu.get_redraw_requests()) == credits_start,
			"waste_doom_menu does not redraw on static credits screen (%d -> %d)" % [credits_start, int(doom_menu.get_redraw_requests())])
	doom_menu.free()
	await process_frame


# --- Text fitting helpers ---------------------------------------------------------

func _check_label_fits(label: Label, message: String) -> void:
	if label == null or label.text.is_empty():
		return
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	if font == null or font_size <= 0:
		_fail(message + " (no font)")
		return
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var measured := font.get_multiline_string_size(label.text, label.horizontal_alignment,
			label.size.x, font_size)
		var line_height := font.get_height(font_size)
		var lines := maxi(1, int(round(measured.y / maxf(line_height, 1.0))))
		var paragraphs := label.text.count("
")
		var total := measured.y + label.get_theme_constant(&"line_spacing") * float(lines - 1) 			+ label.get_theme_constant(&"paragraph_spacing") * float(paragraphs)
		_check(total <= label.size.y + 1.5,
			"%s (wrapped height %.1f in %.1f)" % [message, total, label.size.y])
		# The label's own layout is the ground truth: no line may be clipped.
		_check(label.get_line_count() <= label.get_visible_line_count(),
			"%s (%d lines, %d visible)" % [message, label.get_line_count(), label.get_visible_line_count()])
	else:
		var width := font.get_string_size(label.text, label.horizontal_alignment, -1, font_size).x
		_check(width <= label.size.x + 1.0, "%s (width %.1f in %.1f)" % [message, width, label.size.x])


func _check_button_fits(button: Button, message: String) -> void:
	var minimum := button.get_minimum_size()
	_check(minimum.x <= button.size.x + 1.0 and minimum.y <= button.size.y + 1.0,
		"%s (min %s in %s)" % [message, minimum, button.size])


## Glyph box of a single-line label, in the screen's local coordinates.
func _glyph_rect(label: Label) -> Rect2:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var measured := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var x := label.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (label.size.x - measured.x) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += label.size.x - measured.x
	var y := label.position.y + (label.size.y - measured.y) * 0.5
	return Rect2(Vector2(x, y), measured)


func _design_rect(control: Control) -> Rect2:
	var scale: float = _screen._hud.get_design_scale()
	var origin: Vector2 = _screen._hud.get_design_offset()
	return Rect2((control.get_global_rect().position - origin) / scale,
		control.get_global_rect().size / scale)


func _menu_design_rect(control: Control) -> Rect2:
	var menu: Control = _screen._menu
	var scale: float = menu.get_design_scale()
	var origin: Vector2 = menu.get_design_offset()
	return Rect2((control.get_global_rect().position - origin) / scale,
		control.get_global_rect().size / scale)


# --- Harness ----------------------------------------------------------------------

func _mount(size_px: Vector2i) -> void:
	_viewport = SubViewport.new()
	_viewport.size = size_px
	root.add_child(_viewport)
	var holder := Control.new()
	holder.size = Vector2(size_px)
	_viewport.add_child(holder)
	_screen = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(_screen)
	await process_frame
	_screen.enable_tv_catalog()
	await process_frame
	await process_frame


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	_viewport.push_input(motion)
	await process_frame
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = at
	_viewport.push_input(down)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	_viewport.push_input(up)
	await process_frame


func _action(action: StringName, pressed: bool = true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("  FAIL ", label)
