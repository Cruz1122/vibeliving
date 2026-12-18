extends SceneTree
## Regression tests for T-333: arcade catalog input and honest retry hint.
##
## Covers:
##   - A10-005: batched Right + Down + process tick preserves Créditos focus until Enter.
##   - A10-006: pointer jitter after keyboard selection or settled focus transition
##     never hijacks or drops the target tile; deliberate movement and clicks work.
##   - A11-010: every cartridge advertising "R para reintentar" restarts on R in
##     waste_station_screen, and standalone scripts without R handling do not advertise it.
##
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_tv_catalog_input.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"
const ARCADE_2D_PATH := "res://game/presentation/hud/arcade/waste_arcade_2d.gd"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	await _test_batched_keyboard_credits_selection()
	await _test_pointer_then_keyboard_credits_selection()
	await _test_keyboard_selection_survives_pointer_jitter()
	await _test_settled_focus_transition_and_click()
	await _test_deliberate_pointer_move_and_click()
	await _test_retry_hint_and_r_restart_all_cartridges()
	await _test_standalone_arcade_2d_honest_status()
	await create_timer(0.1).timeout
	if _failures == 0:
		print("PASS test_tv_catalog_input (%d checks)" % _checks)
	quit(0 if _failures == 0 else 1)


func _test_batched_keyboard_credits_selection() -> void:
	var mount := await _mount_screen()
	var screen: Control = mount.screen
	var catalog: Control = screen._tv_catalog
	var selected_ids: Array[int] = []
	var credits_ids: Array[int] = []
	catalog.selected.connect(func(i: int) -> void: selected_ids.append(i))
	catalog.credits_requested.connect(func(i: int) -> void: credits_ids.append(i))

	# Dispatch Right and Down in the same frame before _process runs.
	_check(catalog.navigate(_action(&"ui_right")), "Right handled")
	_check(catalog.navigate(_action(&"ui_down")), "Down handled")
	_check(catalog.index == 1 and catalog.get_focused_button() == 1,
		"batched Right+Down selects tile 1 and Créditos immediately")

	# Process tick must advance animation state without resetting _button.
	catalog._process(0.016)
	await process_frame
	_check(catalog.get_focused_button() == 1,
		"process tick preserves keyboard Créditos focus after tile change")

	_check(catalog.navigate(_action(&"ui_accept")), "Enter handled")
	_check(credits_ids == [1] and selected_ids.is_empty(),
		"Enter after batched Right+Down+tick emits credits_requested(1) (got credits=%s selected=%s)" % [
			str(credits_ids), str(selected_ids)])

	# Subsequent tile change resets button focus back to Jugar.
	screen.back()
	screen.back()
	await process_frame
	_check(catalog.navigate(_action(&"ui_right")), "second Right handled")
	_check(catalog.get_focused_button() == 0,
		"changing tile with keyboard resets button focus to Jugar")

	mount.viewport.free()
	await process_frame


func _test_pointer_then_keyboard_credits_selection() -> void:
	var mount := await _mount_screen()
	var catalog: Control = mount.screen._tv_catalog
	var credits_ids: Array[int] = []
	catalog.credits_requested.connect(func(i: int) -> void: credits_ids.append(i))

	# Hover selects tile 2, then keyboard Down before _process runs.
	var tile2_pt := _to_local(catalog, catalog.card_rect(2).get_center())
	catalog._gui_input(_motion(tile2_pt))
	_check(catalog.index == 2, "initial pointer move onto tile 2 focuses tile 2")
	_check(catalog.navigate(_action(&"ui_down")), "Down after pointer selection handled")
	catalog._process(0.016)
	await process_frame
	_check(catalog.get_focused_button() == 1,
		"process tick preserves Créditos focus after pointer tile selection")
	catalog.navigate(_action(&"ui_accept"))
	_check(credits_ids == [2], "Enter emits credits_requested(2) after pointer+Down")

	mount.viewport.free()
	await process_frame


func _test_keyboard_selection_survives_pointer_jitter() -> void:
	var mount := await _mount_screen()
	var catalog: Control = mount.screen._tv_catalog
	var selected_ids: Array[int] = []
	catalog.selected.connect(func(i: int) -> void: selected_ids.append(i))

	# Rest pointer over tile 0.
	var tile0_pt := _to_local(catalog, catalog.card_rect(0).get_center())
	catalog._gui_input(_motion(tile0_pt))
	await process_frame

	# Navigate with keyboard to tile 2.
	catalog.navigate(_action(&"ui_right"))
	catalog.navigate(_action(&"ui_right"))
	_check(catalog.index == 2, "keyboard moves selection to tile 2")
	for _i in 20:
		catalog._process(0.05)

	# Small pointer jitter over tile 0 must not steal keyboard focus.
	catalog._gui_input(_motion(tile0_pt + Vector2(1.0, 0.0), Vector2(1.0, 0.0)))
	_check(catalog.index == 2,
		"1 px pointer jitter over tile 0 keeps keyboard-selected tile 2 (got %d)" % catalog.index)

	catalog.navigate(_action(&"ui_accept"))
	_check(selected_ids == [2], "Enter opens keyboard-selected tile 2 despite pointer jitter")

	mount.viewport.free()
	await process_frame


func _test_settled_focus_transition_and_click() -> void:
	# Both animated and reduce_motion modes must keep the target tile stable.
	for reduced: bool in [false, true]:
		var mount := await _mount_screen()
		var catalog: Control = mount.screen._tv_catalog
		catalog.reduce_motion = reduced
		var selected_ids: Array[int] = []
		catalog.selected.connect(func(i: int) -> void: selected_ids.append(i))

		_check(catalog.index == 0, "starts on tile 0 (reduced=%s)" % reduced)
		var target_design: Vector2 = catalog.card_rect(1).get_center()
		var target_local := _to_local(catalog, target_design)

		# Move pointer to tile 1's center.
		catalog._gui_input(_motion(target_local))
		_check(catalog.index == 1, "pointer move to tile 1 selects tile 1 (reduced=%s)" % reduced)

		# Let the focus layout animation settle completely.
		for _i in 40:
			catalog._process(0.05)

		# Move pointer 1 px horizontally: tile 1 must remain selected.
		catalog._gui_input(_motion(target_local + Vector2(1.0, 0.0), Vector2(1.0, 0.0)))
		_check(catalog.index == 1,
			"1 px pointer move after settled transition keeps tile 1 (reduced=%s, got %d)" % [reduced, catalog.index])

		# Clicking at the original target opens tile 1 even after tile 1 slid left.
		catalog._gui_input(_click_event(target_local + Vector2(1.0, 0.0)))
		_check(selected_ids == [1],
			"clicking the settled target still opens tile 1 (reduced=%s, got %s)" % [reduced, str(selected_ids)])

		mount.viewport.free()
		await process_frame


func _test_deliberate_pointer_move_and_click() -> void:
	var mount := await _mount_screen()
	var catalog: Control = mount.screen._tv_catalog
	var selected_ids: Array[int] = []
	catalog.selected.connect(func(i: int) -> void: selected_ids.append(i))

	var tile1_pt := _to_local(catalog, catalog.card_rect(1).get_center())
	catalog._gui_input(_motion(tile1_pt))
	for _i in 40:
		catalog._process(0.05)

	# Deliberate movement to tile 3 switches focus to tile 3.
	var tile3_pt := _to_local(catalog, catalog.card_rect(3).get_center())
	catalog._gui_input(_motion(tile3_pt, tile3_pt - tile1_pt))
	_check(catalog.index == 3, "deliberate pointer move to tile 3 selects tile 3 (got %d)" % catalog.index)

	# Clicking tile 4 directly selects and emits selected(4).
	var tile4_pt := _to_local(catalog, catalog.card_rect(4).get_center())
	catalog._gui_input(_click_event(tile4_pt))
	_check(catalog.index == 4 and selected_ids == [4],
		"direct click on tile 4 selects and opens tile 4")

	mount.viewport.free()
	await process_frame


func _test_retry_hint_and_r_restart_all_cartridges() -> void:
	var mount := await _mount_screen()
	var screen: Control = mount.screen

	# Cartridge 0: Taco Express
	_start_cartridge_session(screen, 0)
	screen._taco._phase = screen._taco.PHASE_GAME_OVER
	screen._taco.result = "Tropezaste con el trámite"
	screen._update_score()
	_check(screen._taco.status().contains("R reintentar"), "Taco game-over status advertises R")
	screen._unhandled_input(_key_r())
	_check(not screen._taco.is_game_over(), "R restarts Taco Express from game over")
	_check(not screen._score_label.text.contains("R reintentar"),
		"Taco HUD score clears retry prompt immediately on R")
	screen.set_session_active(false)

	# Cartridge 1: Pulso Verde
	_start_cartridge_session(screen, 1)
	screen._arena.result = "El pulso se apagó"
	screen._arena.health = 0
	screen._arena._level = 3
	screen._update_score()
	_check(screen._arena.status().contains("R para reintentar"), "Pulso Verde defeat status advertises R")
	_check(screen._score_label.text.contains("R para reintentar"), "Pulso Verde HUD shows R para reintentar")
	screen._unhandled_input(_key_r())
	_check(screen._arena.result.is_empty() and screen._arena.health == screen._arena.MAX_HEALTH and screen._arena._level == 1,
		"R restarts Pulso Verde from defeat")
	screen.set_session_active(false)

	# Cartridge 2: Órbita Neón
	_start_cartridge_session(screen, 2)
	screen._orbit_game._finished = true
	screen._orbit_game._level = 3
	screen._orbit_game._falls = 4
	screen._update_score()
	_check(screen._orbit_game.status().contains("R para reintentar"), "Órbita Neón end status advertises R")
	_check(screen._score_label.text.contains("R para reintentar"), "Órbita Neón HUD shows R para reintentar")
	screen._unhandled_input(_key_r())
	_check(not screen._orbit_game.is_finished() and screen._orbit_game.get_level() == 1,
		"R restarts Órbita Neón from completion")
	screen.set_session_active(false)

	# Cartridge 3: Paso de Niebla
	_start_cartridge_session(screen, 3)
	screen._fog_game.result = "Salieron de la niebla"
	screen._fog_game._level = 3
	screen._update_score()
	_check(screen._fog_game.status().contains("R para reintentar"), "Paso de Niebla end status advertises R")
	_check(screen._score_label.text.contains("R para reintentar"),
		"Paso de Niebla HUD keeps R para reintentar (got '%s')" % screen._score_label.text)
	screen._unhandled_input(_key_r())
	_check(screen._fog_game.result.is_empty() and screen._fog_game._level == 1,
		"R restarts Paso de Niebla from completion")
	screen.set_session_active(false)

	# Cartridge 4: Infernal Resources
	_start_cartridge_session(screen, 4)
	screen._doom._game_over = true
	screen._doom._health = 0.0
	screen._update_score()
	_check(screen._doom.status().contains("R para reintentar"), "Doom game-over status advertises R")
	_check(screen._hint.text.contains("R: reiniciar"), "Doom game-over hint advertises R")
	screen._unhandled_input(_key_r())
	_check(not screen._doom.is_game_over() and screen._doom.get_health() == 100.0,
		"R restarts Infernal Resources from game over")
	_check(not screen._hint.text.begins_with("R: reiniciar"),
		"Doom hint updates immediately on R restart")
	screen.set_session_active(false)

	mount.viewport.free()
	await process_frame


func _test_standalone_arcade_2d_honest_status() -> void:
	var arcade_2d: Control = load(ARCADE_2D_PATH).new()
	root.add_child(arcade_2d)
	await process_frame
	arcade_2d.start()
	arcade_2d.result = "El pulso se apagó"
	var text: String = arcade_2d.status()
	_check(not text.contains("R para reintentar"),
		"standalone waste_arcade_2d does not advertise R para reintentar (got '%s')" % text)
	arcade_2d.free()
	await process_frame


func _mount_screen() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	viewport.add_child(holder)
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	await process_frame
	screen.enable_tv_catalog()
	await process_frame
	await process_frame
	return {"viewport": viewport, "screen": screen}


func _start_cartridge_session(screen: Control, cartridge: int) -> void:
	screen.open_menu(cartridge)
	screen._menu.play_button.pressed.emit()
	screen.set_session_active(true)


func _to_local(catalog: Control, design_pt: Vector2) -> Vector2:
	return catalog.design_offset() + design_pt * catalog.get_zoom()


func _action(action_name: StringName, pressed: bool = true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = pressed
	return event


func _motion(pos: Vector2, rel: Vector2 = Vector2.ZERO) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.relative = rel
	return event


func _click_event(pos: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event


func _key_r() -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.keycode = KEY_R
	event.pressed = true
	return event


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("  FAIL ", label)
