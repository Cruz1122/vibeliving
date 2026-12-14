extends SceneTree
## Headless tests for the phone shell and navigation (contract: presentation_phone.md).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_phone.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const APP_IDS: Array[StringName] = [&"crews", &"chateo", &"linkedout", &"scrolltok", &"stopify", &"linterna"]

var _failures: int = 0


func _initialize() -> void:
	await _test_shell()
	await _test_navigation()
	await _test_state()
	await _test_banner_signal()
	await _test_scrolltok_hide_and_deadline_focus()
	await _test_history_stays_bounded()
	await _test_playground()
	if _failures == 0:
		print("test_phone: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_shell() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	_check(phone.theme == load(THEME_PATH), "phone uses the shared theme")
	_check(phone.size == Vector2(480, 960), "phone has the documented fixed size 480x960")
	var home: Control = phone.get_node("%Home")
	for app_id in APP_IDS:
		_check(home.get_app_button(app_id) != null, "home shows the %s icon" % app_id)
	_check(phone.get_current_app() == &"", "phone opens on the home screen")
	await process_frame
	_check(home.get_app_button(&"crews").has_focus(), "first app icon has keyboard focus")
	phone.free()


func _test_navigation() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var closes: Array[int] = [0]
	phone.phone_close_requested.connect(func() -> void: closes[0] += 1)
	var home: Control = phone.get_node("%Home")
	var content: Control = phone.get_node("%Content")

	for app_id in APP_IDS:
		home.get_app_button(app_id).pressed.emit()
		_check(phone.get_current_app() == app_id and not home.visible, "tapping %s opens it" % app_id)
		_check(content.get_child_count() == 2, "%s is loaded as a child scene of the phone" % app_id)
		phone.go_back()
		await process_frame
		_check(phone.get_current_app() == &"" and home.visible and content.get_child_count() == 1, "back from %s returns home and frees it" % app_id)
	_check(closes[0] == 0, "navigating apps never emits close")

	var flash: Array[bool] = []
	phone.flashlight_change_requested.connect(func(on: bool) -> void: flash.append(on))
	phone.open_app(&"linterna")
	var light_app: Node = phone._app_node
	light_app.emit_signal(&"flashlight_change_requested", true)
	_check(phone.is_flashlight_on() and flash == [true], "the Linterna app forwards its toggle")
	phone.set_flashlight_state(false)
	_check(not phone.is_flashlight_on() and not light_app.is_on(), "the session can mirror the light state back")
	phone.go_back()
	await process_frame

	phone.open_app(&"stopify")
	phone.get_node("%HomeButton").pressed.emit()
	_check(phone.get_current_app() == &"", "Inicio returns home")
	_push_action(&"ui_cancel")
	await process_frame
	_check(closes[0] == 1, "Esc on the home screen emits phone_close_requested")
	phone.open_app(&"crews")
	_push_action(&"ui_cancel")
	await process_frame
	_check(phone.get_current_app() == &"" and closes[0] == 1, "Esc inside an app goes back without closing")
	phone.get_node("%CloseButton").pressed.emit()
	_check(closes[0] == 2, "Cerrar emits phone_close_requested")

	phone.open_app(&"nope")
	_check(phone.get_current_app() == &"", "unknown app id is ignored")
	phone.free()


func _test_state() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var home: Control = phone.get_node("%Home")
	var mutes: Array = []
	var opened: Array = []
	var order: Array[String] = []
	phone.mute_requested.connect(func(on: bool) -> void: mutes.append(on))
	phone.crews_message_opened.connect(func(id: StringName) -> void: opened.append(id))
	phone.scrolltok_stop_requested.connect(func() -> void: order.append("stop"))
	phone.phone_close_requested.connect(func() -> void: order.append("close"))

	phone.add_crews_message(&"m1", "Cliente", "Hola")
	phone.add_crews_message(&"m2", "", "")
	_check(phone.get_unread_count() == 2 and home.get_badge(&"crews") == 2, "unread messages show in the Crews badge")
	_check(phone.get_crews_messages()[0]["id"] == &"m2", "messages are listed newest first")
	_check(phone.get_crews_messages()[0]["sender"] == "—", "empty sender shows a placeholder")
	phone.set_crews_message_read(&"m1", true)
	_check(home.get_badge(&"crews") == 1, "reading a message lowers the badge")
	phone.add_crews_message(&"m2", "Cliente", "Editado", false)
	_check(phone.get_crews_messages().size() == 2 and home.get_badge(&"crews") == 0, "re-using an id replaces the message")
	phone.remove_crews_message(&"m1")
	phone.remove_crews_message(&"zzz")
	_check(phone.get_crews_messages().size() == 1, "remove_crews_message removes; unknown id only warns")

	var mute: Button = phone.get_node("%MuteButton")
	mute.pressed.emit()
	_check(mutes == [true] and not phone.is_muted_shown(), "the bell emits mute_requested but waits for set_muted")
	phone.set_muted(true)
	_check(phone.is_muted_shown() and mute.is_muted_shown(), "set_muted shows the pill and the crossed-out bell")
	mute.pressed.emit()
	_check(mutes == [true, false], "pressing the bell while muted asks to unmute")

	_check(home.get_node_or_null("Margin/Stack/Greeting") == null, "home has no greeting, only the search bar")
	var search: LineEdit = home.get_node("%SearchInput")
	search.text = "link"
	search.text_changed.emit("link")
	_check(home.get_visible_apps() == [&"linkedout"], "search filters the apps by name")
	search.text_submitted.emit("link")
	_check(phone.get_current_app() == &"linkedout", "Enter in the search opens the first match")
	phone.go_home()
	_check(search.text == "" and home.get_visible_apps().size() == APP_IDS.size(), "coming home clears the search")

	phone.set_status_time("23:59")
	_check(phone.get_node("%TimeLabel").text == "23:59", "set_status_time shows the clock")

	phone.open_app(&"scrolltok")
	phone.set_scrolltok_active(true)
	phone.go_home()
	_check(order == ["stop"], "leaving ScrollTok while active emits scrolltok_stop_requested")
	phone.set_scrolltok_active(false)
	phone.open_app(&"scrolltok")
	phone.set_scrolltok_active(true)
	phone.request_close()
	_check(order == ["stop", "stop", "close"], "closing during ScrollTok stops it before closing")

	var app_script := GDScript.new()
	app_script.source_code = "extends Control\nsignal message_opened(message_id: StringName)\n"
	app_script.reload()
	var app_with_signal := Control.new()
	app_with_signal.set_script(app_script)
	var packed := PackedScene.new()
	packed.pack(app_with_signal)
	phone.app_scenes[&"crews"] = packed
	phone.open_app(&"crews")
	phone.get_node("%Content").get_child(1).emit_signal("message_opened", &"m2")
	_check(opened == [&"m2"], "app message_opened is forwarded as crews_message_opened")
	app_with_signal.free()
	phone.free()


func _test_banner_signal() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var banners: Array[StringName] = []
	phone.notification_banner_shown.connect(func(app_id: StringName) -> void: banners.append(app_id))
	phone.add_crews_message(&"m1", "Cliente", "Hola")
	_check(phone.is_banner_shown() and banners == [&"crews"], "a shown Crews banner emits notification_banner_shown")
	phone.add_crews_message(&"m2", "Cliente", "Otra", false)
	_check(banners.size() == 1, "a read message shows no banner and emits nothing")
	phone.set_muted(true)
	phone.add_crews_message(&"m3", "Cliente", "Silencio")
	_check(banners.size() == 1, "a muted phone shows no banner and emits nothing")
	phone.set_muted(false)
	var posted: Array[StringName] = []
	phone.notification_posted.connect(func(app_id: StringName) -> void: posted.append(app_id))
	phone.hide()
	phone.add_crews_message(&"m4", "Cliente", "Guardado")
	_check(posted == [&"crews"] and banners.size() == 1, "a put-away phone posts the notification without a banner")
	phone.show()
	phone.set_muted(true)
	phone.add_crews_message(&"m5", "Cliente", "Silencio")
	_check(posted.size() == 1, "a muted phone posts nothing")
	# BAL-D7: an open Crews hides the banner but still posts the notification once.
	phone.set_muted(false)
	phone.open_app(&"crews")
	phone.add_crews_message(&"m6", "Cliente", "Con Crews abierto")
	_check(posted == [&"crews", &"crews"] and banners.size() == 1, "an open Crews posts the notification once, with no banner: %s" % [posted])
	phone.free()


func _test_scrolltok_hide_and_deadline_focus() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var stop_requests: Array[int] = [0]
	phone.scrolltok_stop_requested.connect(func() -> void: stop_requests[0] += 1)
	phone.open_app(&"scrolltok")
	phone.set_scrolltok_active(true)
	phone.hide()
	_check(stop_requests[0] == 1, "hiding the phone stops active ScrollTok once")
	phone.hide()
	_check(stop_requests[0] == 1, "hiding the phone repeatedly does not duplicate the stop intent")
	phone.show()
	phone.set_scrolltok_active(false)

	phone.set_scrolltok_focus(1.0)
	phone.show_contract(&"deadline", "Cliente", "Entrega", 1000, "Día 2", 10, 0, 80, 2, &"active")
	phone.set_contract_hours_left(&"deadline", 5.0)
	await process_frame
	_check(not phone.is_banner_shown(), "deadline warning stays queued while ScrollTok focus is high")
	phone.set_scrolltok_focus(0.2)
	await process_frame
	_check(phone.is_banner_shown(), "queued deadline warning appears after ScrollTok focus drops")
	phone.free()


func _test_history_stays_bounded() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.set_day(2)
	phone.show_contract(&"done", "Cliente", "Entregado", 1000, "Día 5", 10, 10, 80, 2, &"delivered")
	phone.show_contract(&"gone", "Cliente", "Cancelado", 1000, "Día 5", 10, 0, 80, 2, &"cancelled")
	phone.show_contract(&"open", "Cliente", "Activo", 1000, "Día 9", 10, 0, 80, 2, &"active")
	phone.set_day(4)
	_check(phone.get_contracts().size() == 3, "ended projects stay inside the retention window")
	phone.set_day(5)
	var ids: Array[StringName] = []
	for contract: Dictionary in phone.get_contracts():
		ids.append(contract["id"])
	_check(ids == [&"open"], "delivered and cancelled projects leave after the retention days")

	phone.show_contract(&"late_one", "Cliente", "Tarde", 1000, "Día 5", 10, 0, 80, 2, &"late")
	phone.set_day(6)
	phone.set_contract_state(&"late_one", &"lost")
	phone.set_contract_state(&"late_one", &"lost")
	phone.set_day(8)
	_check(phone.get_contracts().size() == 2, "re-sending an ended state does not restart its retention")
	phone.set_day(9)
	_check(phone.get_contracts().size() == 1, "a project that ended later is pruned by its own day")
	phone.show_contract(&"done", "Cliente", "Entregado", 1000, "Día 5", 10, 10, 80, 2, &"delivered")
	phone.set_day(8)
	_check(phone.get_contracts().size() == 2, "going back in days never prunes")

	var limit: int = phone.CHAT_HISTORY_LIMIT
	for index in limit + 12:
		phone.add_chat_message(StringName("c%d" % index), "Cliente %d" % (index % 3), "Mensaje %d" % index)
	var chats: Array[Dictionary] = phone.get_chat_messages()
	_check(chats.size() == limit, "chat history keeps at most the fixed limit")
	_check(chats[0]["id"] == StringName("c%d" % (limit + 11)), "the newest chat message is kept first")
	_check(chats[limit - 1]["id"] == &"c12", "the oldest chat messages are dropped first")
	phone.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_unread_count() == 2, "playground seeds two messages through the stub")
	playground.get_node("%NewMessage").pressed.emit()
	_check(phone.get_unread_count() == 3, "playground adds a message")
	phone.get_node("%MuteButton").pressed.emit()
	_check(phone.is_muted_shown(), "stub echoes mute_requested back as set_muted")
	playground.get_node("%ReadAll").pressed.emit()
	_check(phone.get_unread_count() == 0, "stub marks opened messages as read")
	playground.free()


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _push_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
