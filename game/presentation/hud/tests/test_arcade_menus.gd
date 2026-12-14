extends SceneTree
## Headless tests for the five arcade cabinet identities (#188, R4).
##
## Proves: catalog card -> cabinet menu -> Play -> session -> menu -> credits ->
## back -> catalog for all five cartridges; distinct palettes, typography, frames and
## layouts; detailed code-drawn icons; mouse and keyboard routing; legacy APIs.
##
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_menus.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"
const Cabinet = preload("res://game/presentation/hud/arcade/arcade_cabinet.gd")

var _failures: int = 0


func _initialize() -> void:
	_test_identity_data()
	await _test_flow_all_cabinets()
	await _test_mouse_and_keyboard_routing()
	await _test_focused_enter_activates_once()
	await _test_exit_and_refusal()
	await _test_menu_reflow_across_cartridges()
	await _test_legacy_screen()
	await _test_credits_readability()
	await create_timer(0.2).timeout
	if _failures == 0:
		print("PASS test_arcade_menus")
	quit(0 if _failures == 0 else 1)


func _test_identity_data() -> void:
	var layouts: Dictionary = {}
	var frames: Dictionary = {}
	var types: Dictionary = {}
	var hud_layouts: Dictionary = {}
	var accents: Dictionary = {}
	for i in Cabinet.count():
		var data: Dictionary = Cabinet.style(i)
		layouts[data.layout] = true
		frames[data.frame] = true
		types[data.type_id] = true
		hud_layouts[data.hud_layout] = true
		accents["%s/%s" % [data.accent.to_html(), data.bg.to_html()]] = true
		_check(Cabinet.credits(i).size() == 3, "cabinet %d has three credit lines" % i)
		_check(Cabinet.credits_text(i).length() > 100, "cabinet %d credits are not a placeholder" % i)
	_check(layouts.size() == Cabinet.count(), "five different menu layouts (%s)" % str(layouts.keys()))
	_check(frames.size() == Cabinet.count(), "five different frames (%s)" % str(frames.keys()))
	_check(types.size() == Cabinet.count(), "five different typography recipes")
	_check(hud_layouts.size() == Cabinet.count(), "five different in-game HUD layouts")
	_check(accents.size() == Cabinet.count(), "five different palettes")
	var credit_texts: Dictionary = {}
	for i in Cabinet.count():
		credit_texts[Cabinet.credits_text(i)] = true
	_check(credit_texts.size() == Cabinet.count(), "credits are unique per cabinet")
	var icon_signatures: Dictionary = {}
	for i in Cabinet.count():
		var parts: Array[Dictionary] = Cabinet.icon_parts(i)
		var kinds: Dictionary = {}
		var convex_free := true
		for part in parts:
			kinds[part.kind] = true
			if part.kind == &"poly":
				var points: Array = part.points
				if points.size() < 3:
					convex_free = false
		_check(parts.size() >= 20, "icon %d has %d primitives (detailed, not a circle)" % [i, parts.size()])
		_check(kinds.size() >= 4, "icon %d mixes %d primitive kinds" % [i, kinds.size()])
		_check(kinds.size() > 1 or not kinds.has(&"circle"), "icon %d is not only circles" % i)
		_check(convex_free, "icon %d polygons have at least three points" % i)
		var signature := ""
		for part in parts:
			signature += String(part.kind)
		icon_signatures[signature] = true
	_check(icon_signatures.size() == Cabinet.count(), "the five icons have different primitive recipes")


func _test_flow_all_cabinets() -> void:
	var menu_styles: Dictionary = {}
	var hud_styles: Dictionary = {}
	for i in Cabinet.count():
		var screen: Control = await _screen()
		screen.enable_tv_catalog()
		await process_frame
		_check(screen.get_screen_state() == &"catalog", "cabinet %d opens in the catalog" % i)
		_check(screen._tv_catalog.visible and not screen._menu.visible, "cabinet %d: catalog visible, menu hidden" % i)
		_check(screen.get_menu_cartridge() == -1, "cabinet %d: the catalog has no menu cartridge" % i)
		screen.set_session_active(false)
		_check(screen.get_screen_state() == &"catalog", "cabinet %d: a false answer before a session keeps the catalog" % i)
		screen._tv_catalog.index = i
		var accept := _action(&"ui_accept")
		screen._unhandled_input(accept)
		_check(screen.get_screen_state() == &"menu", "cabinet %d: Enter opens the menu" % i)
		_check(screen.get_menu_cartridge() == i and screen._menu.visible and not screen._tv_catalog.visible,
			"cabinet %d: only its menu is visible" % i)
		var data: Dictionary = Cabinet.style(i)
		var menu_title: Label = screen._menu.title_label
		_check(menu_title.text == Cabinet.styled_title(i), "cabinet %d menu shows its title (%s)" % [i, menu_title.text])
		_check(menu_title.get_theme_font_size(&"font_size") == int(data.title_size),
			"cabinet %d menu uses its title size (%d)" % [i, menu_title.get_theme_font_size(&"font_size")])
		_check(menu_title.get_theme_font(&"font") == Cabinet.font(i, &"title"),
			"cabinet %d menu uses its title font" % i)
		_check(menu_title.get_theme_color(&"font_color") == data.text,
			"cabinet %d menu title uses its palette" % i)
		_check(screen._menu.play_button.is_visible_in_tree() and screen._menu.play_button.text == "Jugar",
			"cabinet %d menu has Play" % i)
		_check(screen._menu.credits_button.is_visible_in_tree() and screen._menu.credits_button.text == "Créditos",
			"cabinet %d menu has Credits" % i)
		_check(screen._menu.back_button.is_visible_in_tree() and screen._menu.back_button.text == "Volver",
			"cabinet %d menu has Back" % i)
		_check(screen._menu.get_layout_id() == data.layout and screen._menu.get_frame_id() == data.frame,
			"cabinet %d applies its menu layout and frame" % i)
		_check(_button_signature(screen._menu.play_button) != "", "cabinet %d menu Play has a style" % i)
		menu_styles[_button_signature(screen._menu.play_button)] = true
		# Play -> pending -> domain answer -> playing.
		var starts: Array[String] = []
		var start_cb := func() -> void: starts.append("start")
		screen.session_start_requested.connect(start_cb)
		screen._menu.play_button.pressed.emit()
		screen._menu.play_button.pressed.emit()
		_check(starts.size() == 1, "cabinet %d Play asks once (%d)" % [i, starts.size()])
		_check(screen.is_start_pending() and screen._menu.play_button.text == "Cargando…",
			"cabinet %d Play waits for the domain" % i)
		_check(screen._menu.back_button.disabled, "cabinet %d Back is disabled while starting" % i)
		screen.set_session_active(true)
		_check(screen.get_screen_state() == &"playing" and screen.is_session_active(),
			"cabinet %d domain answer starts the session" % i)
		_check(not screen._menu.visible and screen._hud.visible, "cabinet %d shows only the in-game HUD" % i)
		_check(screen._cartridge == i, "cabinet %d plays its own cartridge" % i)
		_check(screen._hud.get_layout_id() == data.hud_layout, "cabinet %d HUD uses its own layout" % i)
		_check(screen._hud.get_frame_id() == data.frame, "cabinet %d HUD uses its own frame" % i)
		_check(screen._hud.title_label.text == Cabinet.styled_title(i),
			"cabinet %d HUD shows its title" % i)
		_check(screen._hud.title_label.get_theme_font_size(&"font_size") == int(data.title_size),
			"cabinet %d HUD uses its title size" % i)
		_check(screen._exit.is_visible_in_tree() and screen._hud.hint_label.is_visible_in_tree(),
			"cabinet %d HUD has Exit and Hint" % i)
		if i == 4:
			_check(screen._hud.score_label.text == "" and not screen._hud.score_label.visible,
				"cabinet 4 hides the generic score")
			_check(screen._hud.status_label.text == "" and not screen._hud.status_label.visible,
				"cabinet 4 hides the generic status")
		else:
			_check(screen._hud.score_label.text != "", "cabinet %d HUD shows a live score/status" % i)
		_check(_button_signature(screen._exit) != _button_signature(screen._menu.play_button),
			"cabinet %d HUD Exit is not the menu Play clone" % i)
		hud_styles[_button_signature(screen._exit)] = true
		# Ending the session returns to the same menu, not to the catalog.
		screen.set_session_active(false)
		_check(screen.get_screen_state() == &"menu" and screen._menu.visible,
			"cabinet %d returns to its menu after the session" % i)
		_check(not screen.is_start_pending() and screen._menu.play_button.text == "Jugar",
			"cabinet %d menu is ready to replay" % i)
		# Credits -> Back -> menu -> Back -> catalog.
		screen._menu.credits_button.pressed.emit()
		_check(screen.get_screen_state() == &"credits" and screen._menu.is_showing_credits(),
			"cabinet %d opens its credits" % i)
		_check(screen._menu.credits_body.text == Cabinet.credits_text(i),
			"cabinet %d shows its own credits text" % i)
		_check(not screen._menu.play_button.visible and screen._menu.credits_back_button.visible,
			"cabinet %d credits replace the menu buttons" % i)
		screen._menu.credits_back_button.pressed.emit()
		_check(screen.get_screen_state() == &"menu", "cabinet %d credits back returns to menu" % i)
		var escape := _action(&"ui_cancel")
		screen._unhandled_input(escape)
		_check(screen.get_screen_state() == &"catalog" and screen._tv_catalog.visible,
			"cabinet %d menu back returns to the catalog" % i)
		var closes: Array[String] = []
		screen.close_requested.connect(func() -> void: closes.append("close"))
		screen._unhandled_input(escape)
		_check(closes == ["close"], "cabinet %d catalog Esc closes the activity" % i)
		screen.session_start_requested.disconnect(start_cb)
		screen.get_parent().free()
		await process_frame
	_check(menu_styles.size() == Cabinet.count(), "the five menu Play buttons have different geometry (%d)" % menu_styles.size())
	_check(hud_styles.size() == Cabinet.count(), "the five HUD Exit buttons have different geometry (%d)" % hud_styles.size())


func _test_mouse_and_keyboard_routing() -> void:
	var screen: Control = await _screen()
	screen.enable_tv_catalog()
	await process_frame
	var catalog: Control = screen._tv_catalog
	catalog.queue_redraw()
	await process_frame
	for card in Cabinet.count():
		_check(catalog.get_icon_parts_drawn(card) >= 20,
			"card %d actually draws its %d-part icon" % [card, catalog.get_icon_parts_drawn(card)])
		var card_rect: Rect2 = catalog.card_rect(card)
		_check(Rect2(Vector2.ZERO, catalog.DESIGN).encloses(card_rect),
			"card %d stays inside the 1280x720 design space (%s)" % [card, card_rect])
		if card > 0:
			_check(not card_rect.intersects(catalog.card_rect(card - 1)),
				"card %d does not overlap card %d" % [card, card - 1])
	# Mouse click on card 2.
	var point: Vector2 = catalog.card_rect(2).get_center() * catalog.get_zoom() + catalog.design_offset()
	var click := InputEventMouseButton.new()
	click.position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	catalog._gui_input(click)
	_check(screen.get_screen_state() == &"menu" and screen.get_menu_cartridge() == 2,
		"mouse click on card 3 opens its menu")
	screen._menu.back_button.pressed.emit()
	_check(screen.get_screen_state() == &"catalog", "mouse flow returns to catalog")
	# The fifth card is a real hit target, not a clipped decoration.
	var point4: Vector2 = catalog.card_rect(4).get_center() * catalog.get_zoom() + catalog.design_offset()
	var click4 := InputEventMouseButton.new()
	click4.position = point4
	click4.button_index = MOUSE_BUTTON_LEFT
	click4.pressed = true
	catalog._gui_input(click4)
	_check(screen.get_screen_state() == &"menu" and screen.get_menu_cartridge() == 4,
		"mouse click on card 5 opens the Doom menu")
	screen._menu.back_button.pressed.emit()
	_check(screen.get_screen_state() == &"catalog", "the fifth card returns to the catalog")
	# Keyboard: two rights then Enter open card 3.
	catalog.index = 0
	screen._unhandled_input(_action(&"ui_right"))
	screen._unhandled_input(_action(&"ui_right"))
	_check(catalog.index == 2, "ui_right moves the catalog selection")
	screen._unhandled_input(_action(&"ui_accept"))
	_check(screen.get_screen_state() == &"menu" and screen.get_menu_cartridge() == 2,
		"Enter opens the selected cabinet menu")
	# Arrow keys inside the menu move focus; focused Enter activates Credits via GUI.
	screen._unhandled_input(_action(&"ui_down"))
	_check(screen.get_viewport().gui_get_focus_owner() == screen._menu.credits_button,
		"ui_down moves focus from Play to Credits")
	screen.get_viewport().push_input(_action(&"ui_accept", true))
	screen.get_viewport().push_input(_action(&"ui_accept", false))
	await process_frame
	_check(screen.get_screen_state() == &"credits", "Enter on Credits opens the credits")
	screen._unhandled_input(_action(&"ui_cancel"))
	_check(screen.get_screen_state() == &"menu", "Esc in credits returns to the menu")
	# Mouse jump routing in the physical display: the screen still takes left clicks.
	screen._menu.back_button.pressed.emit()
	_check(screen.get_screen_state() == &"catalog", "Back leaves the selected menu")
	screen.open_menu(0)
	screen._menu.play_button.pressed.emit()
	screen.set_session_active(true)
	for tick in 200:
		screen.step(1.0 / 60.0)
	_check(screen._taco.get_phase() == screen._taco.PHASE_RUNNING, "Taco Express leaves its countdown")
	var click_jump := InputEventMouseButton.new()
	click_jump.button_index = MOUSE_BUTTON_LEFT
	click_jump.pressed = true
	screen._gui_input(click_jump)
	screen.step(0.05)
	_check(screen.get_runner_height() > 0.05, "left click in play jumps the Taco Express runner")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_focused_enter_activates_once() -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var menu: Control = load("res://game/presentation/hud/arcade/arcade_menu.gd").new()
	menu.size = Vector2(1280, 720)
	holder.add_child(menu)
	await process_frame
	menu.show_menu()
	await process_frame
	var counts := {"play": 0, "credits": 0, "back": 0, "cback": 0}
	menu.play_pressed.connect(func() -> void: counts["play"] += 1)
	menu.credits_pressed.connect(func() -> void: counts["credits"] += 1)
	menu.back_pressed.connect(func() -> void: counts["back"] += 1)
	menu.credits_back_pressed.connect(func() -> void: counts["cback"] += 1)
	var enter_down := InputEventKey.new()
	enter_down.keycode = KEY_ENTER
	enter_down.physical_keycode = KEY_ENTER
	enter_down.pressed = true
	var enter_up := InputEventKey.new()
	enter_up.keycode = KEY_ENTER
	enter_up.physical_keycode = KEY_ENTER
	enter_up.pressed = false
	# Host calls navigate() before GUI input while Play owns focus: must emit once.
	menu.play_button.grab_focus()
	await process_frame
	menu.navigate(enter_down)
	root.push_input(enter_down)
	root.push_input(enter_up)
	await process_frame
	_check(counts["play"] == 1, "focused Play + Enter emits play_pressed once (got %d)" % counts["play"])
	# Same for Credits and Back buttons.
	menu.credits_button.grab_focus()
	await process_frame
	menu.navigate(enter_down)
	root.push_input(enter_down)
	root.push_input(enter_up)
	await process_frame
	_check(counts["credits"] == 1, "focused Credits + Enter emits credits_pressed once (got %d)" % counts["credits"])
	menu.back_button.grab_focus()
	await process_frame
	menu.navigate(enter_down)
	root.push_input(enter_down)
	root.push_input(enter_up)
	await process_frame
	_check(counts["back"] == 1, "focused Back + Enter emits back_pressed once (got %d)" % counts["back"])
	# Credits screen: focused CreditsBack emits once; unfocused Enter still returns once.
	menu.show_credits()
	await process_frame
	menu.credits_back_button.grab_focus()
	await process_frame
	menu.navigate(enter_down)
	root.push_input(enter_down)
	root.push_input(enter_up)
	await process_frame
	_check(counts["cback"] == 1, "focused CreditsBack + Enter emits credits_back_pressed once (got %d)" % counts["cback"])
	root.gui_release_focus()
	await process_frame
	menu.navigate(enter_down)
	_check(counts["cback"] == 2, "unfocused Credits + Enter still emits credits_back_pressed once (got %d)" % counts["cback"])
	holder.free()
	await process_frame


func _test_exit_and_refusal() -> void:
	var screen: Control = await _screen()
	screen.enable_tv_catalog()
	await process_frame
	# The domain can refuse a pending start: the menu must come back usable.
	screen.open_menu(2)
	screen._menu.play_button.pressed.emit()
	_check(screen.is_start_pending(), "refusal setup: start is pending")
	screen.set_session_active(false)
	_check(screen.get_screen_state() == &"menu" and not screen.is_start_pending(),
		"a false domain answer clears the pending start and stays in the menu")
	_check(screen._menu.play_button.text == "Jugar" and not screen._menu.play_button.disabled,
		"the refused menu is usable again")
	# Esc/Salir during play only asks the domain; the screen waits for its answer.
	var ends: Array[String] = []
	var end_cb := func() -> void: ends.append("end")
	screen.session_end_requested.connect(end_cb)
	screen._menu.play_button.pressed.emit()
	screen.set_session_active(true)
	screen._unhandled_input(_action(&"ui_cancel"))
	_check(ends.size() == 1 and screen.get_screen_state() == &"playing",
		"Esc during play emits session_end_requested and waits for the domain")
	screen.set_session_active(false)
	_check(screen.get_screen_state() == &"menu", "the domain answer returns to the cabinet menu")
	screen._menu.play_button.pressed.emit()
	screen.set_session_active(true)
	screen._exit.pressed.emit()
	_check(ends.size() == 2 and screen.get_screen_state() == &"playing",
		"the HUD Salir button also asks the domain")
	screen.set_session_active(false)
	_check(screen.get_screen_state() == &"menu", "Salir does not close the activity behind the domain")
	screen.session_end_requested.disconnect(end_cb)
	screen.get_parent().free()
	await process_frame


func _test_menu_reflow_across_cartridges() -> void:
	var screen: Control = await _screen()
	screen.enable_tv_catalog()
	await process_frame
	var expected_widths := {0: 690.0, 1: 840.0, 2: 800.0, 3: 820.0, 4: 590.0}
	for i in [0, 3, 1, 2, 4, 3, 0]:
		screen.open_menu(i)
		await process_frame
		var label: Label = screen._menu.title_label
		var data: Dictionary = Cabinet.style(i)
		_check(absf(label.size.x - expected_widths[i]) < 0.5,
			"cabinet %d title reflows to %.0f px after switching (got %.0f)" % [i, expected_widths[i], label.size.x])
		_check(label.get_theme_font_size(&"font_size") == int(data.title_size),
			"cabinet %d title keeps its font size after switching" % i)
		screen._menu.back_button.pressed.emit()
		_check(screen.get_screen_state() == &"catalog", "cabinet %d returns to the catalog after the reflow check" % i)
	screen.get_parent().free()
	await process_frame


func _test_legacy_screen() -> void:
	var screen: Control = await _screen()
	_check(screen.get_screen_state() == &"menu", "without the TV catalog the cabinet menu is the first screen")
	_check(screen._menu.visible and screen._menu.play_button.is_visible_in_tree(), "legacy mount still has Play")
	screen.set_session_active(false)
	_check(screen.get_screen_state() == &"menu", "a false answer without a session does not change the view")
	screen._menu.play_button.pressed.emit()
	_check(screen.is_start_pending(), "legacy Play asks for a session")
	screen.set_session_active(true)
	_check(screen.get_screen_state() == &"playing" and screen._hud.visible, "legacy mount plays")
	_check(screen._hud.title_label.text == Cabinet.styled_title(0), "legacy mount starts with the first cabinet")
	screen.set_session_active(false)
	_check(screen.get_screen_state() == &"menu", "legacy end returns to the menu")
	screen.get_parent().free()
	await process_frame


## Credits must read on a full-HD TV: body >= 24 px and footer >= 22 px at
## 1920x1080, opaque panel, WCAG AA (4.5:1) for body and footer, and a visible
## "Volver al menú" button inside the screen.
func _test_credits_readability() -> void:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	await process_frame
	screen.enable_tv_catalog()
	await process_frame
	for i in Cabinet.count():
		screen.open_menu(i)
		screen.open_credits()
		await process_frame
		var menu: Control = screen._menu
		var body: Label = menu.credits_body
		var footer: Label = menu.credits_footer
		var panel: Color = menu.get_credits_panel_color()
		_check(is_equal_approx(panel.a, 1.0), "cabinet %d credits panel is opaque" % i)
		_check(body.get_theme_font_size(&"font_size") >= 24,
			"cabinet %d credits body is >= 24 px at 1080p (%d)" % [i, body.get_theme_font_size(&"font_size")])
		_check(footer.get_theme_font_size(&"font_size") >= 22,
			"cabinet %d credits footer is >= 22 px at 1080p (%d)" % [i, footer.get_theme_font_size(&"font_size")])
		var body_contrast := Cabinet.contrast_ratio(body.get_theme_color(&"font_color"), panel)
		var footer_contrast := Cabinet.contrast_ratio(footer.get_theme_color(&"font_color"), panel)
		_check(body_contrast >= 4.5, "cabinet %d credits body contrast %.1f >= 4.5" % [i, body_contrast])
		_check(footer_contrast >= 4.5, "cabinet %d credits footer contrast %.1f >= 4.5" % [i, footer_contrast])
		_check(body.get_theme_constant(&"outline_size") == 0, "cabinet %d credits body has no smudging outline" % i)
		_check(body.get_line_count() <= body.get_visible_line_count(),
			"cabinet %d credits body shows every line at 1080p (%d/%d)" % [i, body.get_visible_line_count(), body.get_line_count()])
		var back: Button = menu.credits_back_button
		_check(back.is_visible_in_tree() and back.text == "Volver al menú"
			and Rect2(Vector2.ZERO, holder.size).encloses(back.get_global_rect()),
			"cabinet %d credits show Volver al menú on screen" % i)
		screen.back()
		screen.back()
		await process_frame
	holder.free()
	await process_frame


func _screen() -> Control:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	root.add_child(holder)
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	await process_frame
	return screen


func _action(action: StringName, pressed: bool = true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	return event


func _button_signature(button: Button) -> String:
	var normal := button.get_theme_stylebox(&"normal") as StyleBoxFlat
	if normal == null:
		return ""
	return "%s|%.1f|%.1f|%s|%d|%d" % [normal.bg_color.to_html(), normal.corner_radius_top_left,
		normal.skew.x, str(normal.draw_center), normal.border_width_top, normal.border_width_bottom]


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("  FAIL ", label)
