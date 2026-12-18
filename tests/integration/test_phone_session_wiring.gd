extends SceneTree

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures: int = 0
var _save_path := "user://phone_session_wiring_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = false
	app.save_path = _save_path
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	for _frame in 3:
		await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var phone: Control = flow._phone

	_check(phone.team_app == &"crews", "SessionFlow keeps the team view in Crews")
	phone.open_team()
	_check(phone.get_current_app() == &"crews", "open_team opens the Crews app")

	flow._open_phone()
	phone.open_app(&"scrolltok")
	flow._set_scrolltok(true)
	flow.session.clock.time_scale = 2.0
	flow._close_overlay()
	_check(flow._view == flow.View.WORLD, "closing the phone returns to the world")
	_check(not flow._scrolltok and is_equal_approx(flow.session.clock.time_scale, 1.0),
		"leaving the phone stops ScrollTok and restores normal clock speed")

	flow._open_phone()
	phone.go_home()
	var search := phone.get_node("%Home/%SearchInput") as LineEdit
	search.clear()
	search.grab_focus()
	_check(search.has_focus(), "the phone search field receives focus")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	key.keycode = KEY_P
	key.unicode = "p".unicode_at(0)
	key.pressed = true
	root.push_input(key)
	await process_frame
	_check(flow._view == flow.View.PHONE and search.text == "p",
		"P types into the focused phone field without closing the phone")
	key.pressed = false
	key.unicode = 0
	root.push_input(key)
	await process_frame

	var crews_before: int = phone.get_unread_count()
	phone.add_crews_message(&"p13_crews", "P-13", "Mensaje de equipo")
	phone.open_app(&"crews")
	var crews_app := phone.get_node("%Content").get_child(1) as Control
	crews_app.get_conversation_row("P-13").pressed.emit()
	_check(phone.get_unread_count() == crews_before,
		"opening an unread Crews message clears its badge count")

	var chat_before: int = phone.get_chat_unread_count()
	phone.add_chat_message(&"p13_chat", "P-13 Client", "Mensaje de cliente")
	phone.open_app(&"chateo")
	var messages_app := phone.get_node("%Content").get_child(1) as Control
	messages_app.get_conversation_row("P-13 Client").pressed.emit()
	_check(phone.get_chat_unread_count() == chat_before,
		"opening an unread Mensajes message clears its badge count")

	app.free()
	await process_frame
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("test_phone_session_wiring: all checks passed")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
