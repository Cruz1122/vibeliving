extends SceneTree
## Headless tests for the ScrollTok and Stopify apps (#16). No audio is involved.
## Contract: docs/contracts/presentation_phone.md (#12).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_scrolltok_stopify.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const TITLES: PackedStringArray = ["Uno", "Dos", "Tres", "Cuatro", "Cinco"]

var _failures: int = 0


func _initialize() -> void:
	await _test_scrolltok()
	await _test_scrolltok_async()
	await _test_stopify()
	await _test_playground()
	if _failures == 0:
		print("test_scrolltok_stopify: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_scrolltok() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var events: Array[String] = []
	phone.scrolltok_start_requested.connect(func() -> void: events.append("start"))
	phone.scrolltok_stop_requested.connect(func() -> void: events.append("stop"))
	phone.phone_close_requested.connect(func() -> void: events.append("close"))
	phone.open_app(&"scrolltok")
	var app: Control = _app(phone)
	_check(app.get_script().resource_path.ends_with("scrolltok_app.gd"), "ScrollTok opens the real app, not the placeholder")
	var start: Button = app.find_child("StartButton", true, false)
	_check(start.visible and not app.is_feed_running(), "stopped feed shows the start button")
	start.pressed.emit()
	_check(events == ["start"], "start button emits scrolltok_start_requested")
	_check(not app.is_feed_running() and start.disabled, "feed waits for the domain (no optimistic start)")
	start.pressed.emit()
	_check(events == ["start"], "a pending start emits nothing else")

	phone.set_scrolltok_active(true)
	_check(app.is_feed_running() and not start.visible, "set_scrolltok_active(true) runs the feed")
	var first: int = app.get_clip_index()
	var counters: Dictionary = app.get_clip_counters()
	_check(counters.keys() == [&"likes", &"comments", &"saves", &"shares"], "side column shows likes, comments, saves and shares")
	_check(counters.values().all(func(v: Variant) -> bool: return v is String and not (v as String).is_empty()), "every side counter has a value")
	app.next_clip()
	var second: int = app.get_clip_index()
	_check(second != first, "next_clip moves to another clip")
	_check(app.get_clip_counters()[&"comments"] != counters[&"comments"], "counters change with the clip")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	app._gui_input(wheel)
	var third: int = app.get_clip_index()
	_check(third != second, "mouse wheel scrolls to the next clip")
	app.clip_seconds = 0.05
	var advanced: bool = false
	for _step in 30:
		await create_timer(0.02).timeout
		if app.get_clip_index() != third:
			advanced = true
			break
	_check(advanced, "clips auto-advance while running")

	_check(app.find_child("StopButton", true, false) == null, "no stop button: leaving the app is what stops")
	phone.go_back()
	_check(events == ["start", "stop"], "leaving ScrollTok while running emits scrolltok_stop_requested")
	phone.open_app(&"scrolltok")
	phone.go_home()
	_check(events == ["start", "stop"], "leaving again before the domain answers does not repeat it")
	phone.set_scrolltok_active(false)

	phone.set_scrolltok_active(true)
	phone.open_app(&"scrolltok")
	phone.request_close()
	_check(events == ["start", "stop", "stop", "close"], "closing while running stops before closing")
	phone.set_scrolltok_active(false)
	_check(not _app(phone).is_feed_running(), "set_scrolltok_active(false) stops the feed")
	phone.free()


## Domain answers that arrive late (reported in the #94 review).
func _test_scrolltok_async() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var events: Array[String] = []
	phone.scrolltok_start_requested.connect(func() -> void: events.append("start"))
	phone.scrolltok_stop_requested.connect(func() -> void: events.append("stop"))
	phone.phone_close_requested.connect(func() -> void: events.append("close"))

	# 1. Start, leave before the answer, then the late confirmation arrives.
	phone.open_app(&"scrolltok")
	_app(phone).find_child("StartButton", true, false).pressed.emit()
	phone.go_home()
	_check(events == ["start"], "leaving with a pending start sends no stop yet (nothing is active)")
	phone.set_scrolltok_active(true)
	_check(events == ["start", "stop"], "a late start confirmation after leaving asks to stop at once")
	phone.set_scrolltok_active(true)
	_check(events == ["start", "stop"], "repeating the late true does not ask to stop twice")
	phone.set_scrolltok_active(false)

	# Same after closing (R1 hides the phone).
	events.clear()
	phone.open_app(&"scrolltok")
	_app(phone).find_child("StartButton", true, false).pressed.emit()
	phone.request_close()
	phone.hide()
	phone.set_scrolltok_active(true)
	_check(events == ["start", "close", "stop"], "a late confirmation after closing asks to stop")
	phone.set_scrolltok_active(false)
	phone.show()

	# 2. Leave an active session, the domain replays true before acknowledging the stop.
	events.clear()
	phone.open_app(&"scrolltok")
	phone.set_scrolltok_active(true)
	phone.go_home()
	_check(events == ["stop"], "leaving an active session asks to stop once")
	phone.set_scrolltok_active(true)
	phone.request_close()
	_check(events == ["stop", "close"], "a replayed true does not reset the once-per-session stop")
	phone.set_scrolltok_active(false)

	# A real new session (false -> true) can be stopped again.
	events.clear()
	phone.open_app(&"scrolltok")
	phone.set_scrolltok_active(true)
	phone.go_home()
	_check(events == ["stop"], "after false -> true a new session gets its own stop request")
	phone.free()


func _test_stopify() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var plays: Array[int] = []
	var pauses: Array[int] = [0]
	phone.stopify_play_requested.connect(func(i: int) -> void: plays.append(i))
	phone.stopify_pause_requested.connect(func() -> void: pauses[0] += 1)
	phone.open_app(&"stopify")
	var app: Control = _app(phone)
	_check(app.find_child("Empty", true, false) != null and app.get_main_button().disabled, "no tracks: empty state and disabled play")
	phone.set_stopify_tracks(TITLES)
	_check(app.get_row(4) != null and app.get_row(5) == null, "five tracks are listed")
	app.get_main_button().pressed.emit()
	_check(plays == [0], "main play with nothing selected asks for the first song")
	_check(not app.is_playing_shown(), "playback waits for set_stopify_state")
	phone.set_stopify_state(0, true)
	_check(app.is_playing_shown() and (app.get_row(0).find_child("State", true, false) as Label).text == "Sonando", "current row shows Sonando")
	app.get_row(2).pressed.emit()
	_check(plays == [0, 2], "pressing another song asks to play it")
	phone.set_stopify_state(2, true)
	app.get_row(2).pressed.emit()
	_check(pauses[0] == 1, "pressing the playing song asks to pause")
	phone.set_stopify_state(2, false)
	app.get_main_button().pressed.emit()
	_check(plays == [0, 2, 2], "main play resumes the paused song")
	phone.set_stopify_state(9, true)
	_check(phone.get_stopify_state()["track"] == -1 and not app.is_playing_shown(), "out-of-range track is shown as none (warning)")
	phone.go_home()
	phone.set_stopify_state(1, true)
	phone.open_app(&"stopify")
	_check(_app(phone).is_playing_shown(), "reopening Stopify replays the playback state")
	_check(phone.find_children("*", "AudioStreamPlayer", true, false).all(func(p: AudioStreamPlayer) -> bool: return p.stream == null), "no audio stream is bundled (licence pending)")
	phone.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_stopify_state()["tracks"].size() == 5, "stub sends five placeholder songs")
	phone.open_app(&"stopify")
	_app(phone).get_row(3).pressed.emit()
	_check(phone.get_stopify_state()["track"] == 3 and phone.get_stopify_state()["playing"], "stub echoes play")
	phone.open_app(&"scrolltok")
	_app(phone).find_child("StartButton", true, false).pressed.emit()
	_check(phone.is_scrolltok_active_shown(), "stub echoes the ScrollTok start")
	playground.get_node("%DomainStop").pressed.emit()
	_check(not phone.is_scrolltok_active_shown() and not phone.get_stopify_state()["playing"], "domain stop button stops both")
	playground.free()


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
