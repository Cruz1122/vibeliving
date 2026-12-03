extends SceneTree
## Headless test for the vibecoding screen against docs/contracts/presentation_computer.md.
## Run: godot --headless --path . -s res://game/presentation/computer/tests/test_computer_screen.gd

const ScreenScene: PackedScene = preload("res://game/presentation/computer/computer_screen.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/computer/computer_playground.tscn")
const SCREEN := Vector2(1600, 1000)

var _failures: int = 0


func _initialize() -> void:
	await _test_standalone_and_before_ready()
	await _test_indicator_bounces()
	await _test_delta_partitions()
	await _test_attempt_key()
	await _test_one_attempt_per_crossing()
	await _test_session_gates()
	await _test_block_0400()
	await _test_proposed_parameters()
	await _test_zone()
	await _test_progress_and_quality()
	await _test_dashboard_parts()
	await _test_view_does_not_decide()
	await _test_feedback()
	await _test_reduce_motion()
	await _test_close()
	await _test_tool_level()
	await _test_layout()
	await _test_contrast()
	await _test_playground_ten_attempts()
	if _failures == 0:
		print("PASS test_computer_screen")
	quit(1 if _failures > 0 else 0)


func _test_standalone_and_before_ready() -> void:
	var screen: Control = ScreenScene.instantiate()
	screen.set_tool_level(2)
	screen.set_zone(0.3)
	screen.set_zone_center(0.4)
	screen.set_progress(0.5)
	screen.set_quality(0.8)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "viernes")
	screen.set_session_active(true)
	root.add_child(screen)
	await process_frame
	_check(screen.get_tool_level() == 2, "tool level kept before ready")
	_check(is_equal_approx(screen.get_zone().x, 0.25) and is_equal_approx(screen.get_zone().y, 0.55), "zone kept before ready")
	_check(screen.get_node("%ProgressValue").text == "50%", "progress kept before ready")
	_check(screen.get_node("%QualityValue").text == "80%", "quality kept before ready")
	_check(screen.is_session_running(), "session running when started before ready")
	screen.free()

	screen = ScreenScene.instantiate()
	root.add_child(screen)
	await process_frame
	_check(not screen.is_session_running(), "standalone: no session")
	_check(screen.get_node("%ProgressValue").text == "—" and screen.get_node("%QualityValue").text == "—", "standalone: no values invented")
	_check(screen.get_node("%HintLabel").text.contains("proyecto"), "without a project the station explains it (VIB-001)")
	_check(not screen.has_signal(&"prompt_submitted"), "the prompt input is gone")
	_check(screen.find_children("*", "LineEdit", true, false).is_empty(), "no text field (VIB-003)")
	screen.free()


func _test_indicator_bounces() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	_check(is_equal_approx(bar.crossing_seconds, 2.0), "one crossing lasts 2 s")
	_check(is_zero_approx(bar.get_indicator_position()), "starts at the left end")
	bar.advance(1.0)
	_check(is_equal_approx(bar.get_indicator_position(), 0.5), "half way after 1 s")
	bar.advance(1.0)
	_check(is_equal_approx(bar.get_indicator_position(), 1.0), "right end after 2 s")
	bar.advance(0.5)
	_check(is_equal_approx(bar.get_indicator_position(), 0.75), "reversed at the right end")
	bar.advance(1.5)
	_check(absf(bar.get_indicator_position()) < 0.0001, "back at the left end after 4 s")
	bar.advance(0.5)
	_check(is_equal_approx(bar.get_indicator_position(), 0.25), "reversed at the left end")
	# Every turn of a 20 s run happens at an end.
	var previous: float = bar.get_indicator_position()
	var direction: float = 1.0
	var turns: int = 0
	var inside: bool = true
	for i in 2000:
		bar.advance(0.01)
		var now: float = bar.get_indicator_position()
		inside = inside and now >= 0.0 and now <= 1.0
		if signf(now - previous) != 0.0 and signf(now - previous) != direction:
			direction = signf(now - previous)
			turns += 1
			_check(previous > 0.98 or previous < 0.02, "turn %d happens at an end (%.3f)" % [turns, previous])
		previous = now
	_check(turns == 10, "20 s hold 10 turns, got %d" % turns)
	_check(inside, "indicator never leaves the bar")
	for bad in [NAN, INF, -1.0]:
		bar.advance(bad)
	_check(is_equal_approx(bar.get_indicator_position(), previous), "NaN, infinite and negative deltas ignored")
	screen.free()


func _test_delta_partitions() -> void:
	var total: float = 37.3  # 18.65 crossings
	var expected: float = pingpong(total / 2.0, 1.0)
	var uneven: Array[float] = []
	var left: float = total
	var step: float = 0.003
	while left > step:
		uneven.append(step)
		left -= step
		step = fmod(step * 1.7, 5.0) + 0.001  # up to 5 s: bigger than one and two crossings.
	uneven.append(left)
	var partitions: Dictionary = {
		"one delta of 18 crossings": [total],
		"60 fps": _repeat(1.0 / 60.0, total),
		"7 ms": _repeat(0.007, total),
		"2.5 s (more than a crossing)": _repeat(2.5, total),
		"4.1 s (more than a round trip)": _repeat(4.1, total),
		"uneven": uneven,
	}
	for label: String in partitions:
		var screen: Control = await _session()
		var bar: Control = screen.get_node("%TimingBar")
		for delta: float in partitions[label]:
			bar.advance(delta)
		_check(absf(bar.get_indicator_position() - expected) < 0.0001, "partition '%s' gives %.5f, expected %.5f" % [label, bar.get_indicator_position(), expected])
		_check(bar.get_crossing_index() == 18, "partition '%s' ends in crossing 18, got %d" % [label, bar.get_crossing_index()])
		screen.free()


func _test_attempt_key() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var attempts: Array[float] = _record(screen)
	bar.advance(0.5)
	for key in [KEY_SPACE, KEY_A, KEY_TAB]:
		_press(key)
	_check(attempts.is_empty(), "only Enter attempts")
	_press(KEY_ENTER, false, true)
	_check(attempts.is_empty(), "Alt+Enter is not an attempt")
	_press(KEY_ENTER)
	_check(attempts.size() == 1 and is_equal_approx(attempts[0], 0.25), "Enter emits the indicator position")
	bar.advance(2.0)
	_press(KEY_KP_ENTER)
	_check(attempts.size() == 2 and is_equal_approx(attempts[1], 0.75), "numpad Enter too, on the way back")
	_check(root.is_input_handled(), "Enter is consumed, it does not reach the world")
	screen.free()

	# A focused control outside must not swallow the attempts.
	var outside := Button.new()
	root.add_child(outside)
	screen = await _session()
	screen.set_session_active(false)
	attempts = _record(screen)
	outside.grab_focus()
	await process_frame
	_check(outside.has_focus(), "the outside button has the focus before the session")
	screen.set_session_active(true)
	_check(not outside.has_focus(), "starting the session releases the focus")
	_press(KEY_ENTER)
	_check(attempts.size() == 1, "the attempt arrives with a focusable button outside")
	screen.hide()
	outside.grab_focus()
	await process_frame
	screen.show()
	_check(not outside.has_focus(), "showing an open session releases the focus")
	screen.free()
	outside.free()


func _test_one_attempt_per_crossing() -> void:
	# Held for 10 s: the key repeats as echo on every frame.
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var attempts: Array[float] = _record(screen)
	_press(KEY_ENTER)
	for i in 600:
		_press(KEY_ENTER, true)
		bar.advance(1.0 / 60.0)
	_check(attempts.size() == 1, "holding Enter 10 s emits 1 attempt, got %d" % attempts.size())
	screen.free()

	# Hammered for 10 s (fresh press and release on every frame): one per crossing.
	screen = await _session()
	bar = screen.get_node("%TimingBar")
	var crossings: Array[int] = []
	screen.attempt_requested.connect(func(_p: float) -> void: crossings.append(bar.get_crossing_index()))
	for i in 600:
		_press(KEY_ENTER)
		bar.advance(1.0 / 60.0)
	_check(crossings == [0, 1, 2, 3, 4], "hammering 10 s emits one attempt per crossing, got %s" % [crossings])
	screen.free()

	# A hitch longer than a crossing gives one attempt, not the skipped ones.
	screen = await _session()
	bar = screen.get_node("%TimingBar")
	attempts = _record(screen)
	_press(KEY_ENTER)
	bar.advance(7.0)
	for i in 5:
		_press(KEY_ENTER)
	_check(attempts.size() == 2, "a 7 s hitch does not bank attempts, got %d" % attempts.size())
	# Repeating the same state in the middle of a crossing is not a way around the limit.
	screen.set_session_active(true)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	screen.set_zone(0.15)
	screen.hide()
	screen.show()
	_press(KEY_ENTER)
	_check(attempts.size() == 2, "replayed state keeps the limit of the crossing")
	screen.free()


func _test_session_gates() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var attempts: Array[float] = _record(screen)
	screen.set_process(true)
	await process_frame
	await process_frame
	_check(bar.get_indicator_position() > 0.0, "the indicator moves by itself while the session runs")
	screen.hide()
	var frozen: float = bar.get_indicator_position()
	_press(KEY_ENTER)
	await process_frame
	await process_frame
	_check(is_equal_approx(bar.get_indicator_position(), frozen), "hidden: indicator stops")
	_check(attempts.is_empty(), "hidden: no attempts")
	screen.show()
	screen.set_session_active(false, "Son las 04:00. Toca dormir.")
	_press(KEY_ENTER)
	_check(attempts.is_empty(), "session closed: no attempts")
	_check(screen.get_node("%HintLabel").text == "Son las 04:00. Toca dormir.", "the received reason is shown (VIB-013)")
	screen.set_session_active(true)
	_check(is_zero_approx(bar.get_indicator_position()), "a new session starts at the left end")
	_press(KEY_ENTER)
	screen.set_session_active(false)
	_check(attempts.size() == 1 and screen.get_feedback() == &"" and bar.get_mark_state() == &"", "closing drops the attempt without result")
	attempts.clear()
	screen.set_session_active(true)
	screen.clear_contract()
	_press(KEY_ENTER)
	_check(attempts.is_empty() and not screen.is_session_running(), "no contract: no attempts")
	screen.set_session_active(true)
	_check(not screen.is_session_running(), "a session needs a contract")
	screen.free()

	screen = _make()
	root.add_child(screen)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	screen.set_session_active(true)
	attempts = _record(screen)
	_press(KEY_ENTER)
	_check(attempts.is_empty(), "no zone received yet: no attempts")
	screen.set_zone(0.2)
	_press(KEY_ENTER)
	_check(attempts.size() == 1, "zone received: attempts open")
	screen.free()

	# The consumer may close the session inside the signal (the hit that completes the work).
	screen = await _session()
	screen.attempt_requested.connect(func(_p: float) -> void:
		screen.show_attempt_result(true)
		screen.set_session_active(false))
	_press(KEY_ENTER)
	_check(not screen.is_session_running(), "session closed from inside attempt_requested")
	_check(screen.get_feedback() == &"hit", "the last result stays visible after closing")
	screen.free()


func _test_block_0400() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var attempts: Array[float] = _record(screen)
	bar.advance(0.5)
	_press(KEY_ENTER)
	screen.set_progress_blocked(true)
	_check(screen.is_progress_blocked() and not screen.is_session_running(), "04:00 blocks the session")
	_check(screen.get_feedback() == &"", "04:00 drops the attempt without result")
	_check(screen.get_node("%HintLabel").text.contains("04:00") and screen.get_node("%HintLabel").text.contains("dormir"), "04:00 tells the player to sleep")
	_check(not screen.get_node("%EnterKey").visible, "04:00 does not offer Enter")
	screen.set_process(true)
	await process_frame
	await process_frame
	screen.set_process(false)
	_check(is_equal_approx(bar.get_indicator_position(), 0.25), "04:00 stops the indicator")
	bar.advance(2.0)
	_press(KEY_ENTER)
	_check(attempts.size() == 1, "04:00: Enter does nothing")
	screen.set_session_active(true)
	_check(not screen.is_session_running(), "a session cannot skip the block")
	screen.set_progress_blocked(true, "A dormir")
	_check(screen.get_node("%HintLabel").text == "A dormir", "custom block message")
	screen.set_progress_blocked(false)
	_press(KEY_ENTER)
	_check(screen.is_session_running() and attempts.size() == 2, "unblocked: attempts are back")
	screen.set_progress_blocked(true)
	screen.set_progress_blocked(false)
	_press(KEY_ENTER)
	_check(attempts.size() == 2, "the block does not give a second attempt in the crossing")
	screen.free()


func _test_proposed_parameters() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	_check(bar.back_and_forth and bar.attempts_per_crossing == 1, "proposed values of the GDD are the default")
	bar.back_and_forth = false
	bar.advance(2.5)
	_check(is_equal_approx(bar.get_indicator_position(), 0.25), "without bounce every crossing starts at the left")
	bar.attempts_per_crossing = 2
	var attempts: Array[float] = _record(screen)
	for i in 5:
		_press(KEY_ENTER)
	_check(attempts.size() == 2, "attempts per crossing is a parameter")
	screen.free()


func _test_zone() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	screen.size = SCREEN
	await process_frame
	var track: Rect2 = bar.get_track_rect()
	var zone: Rect2 = bar.get_zone_rect()
	_check(absf(zone.size.x / track.size.x - 0.2) < 0.001, "20 %% zone paints 20 %% of the bar, got %.4f" % (zone.size.x / track.size.x))
	_check(bar.get_zone_text() == "Zona de acierto: 20 %", "the zone is named, not only colored")
	var before: Vector2 = screen.get_zone()
	bar.advance(13.7)
	_press(KEY_ENTER)
	screen.show_attempt_result(false)
	_check(screen.get_zone().is_equal_approx(before), "the zone does not move during the session")
	screen.set_zone(0.14)
	var narrow: Vector2 = screen.get_zone()
	_check(is_equal_approx(narrow.y - narrow.x, 0.14), "received width used as is")
	_check(is_equal_approx((narrow.x + narrow.y) * 0.5, 0.5), "changing the width keeps the place")
	screen.set_zone_center(0.95)
	screen.set_zone(0.2)
	_check(is_equal_approx(screen.get_zone().x, 0.85) and is_equal_approx(screen.get_zone().y, 1.0), "a zone past the end is cut, not moved")
	screen.set_zone(5.0)
	_check(is_equal_approx(screen.get_zone().x, 0.45), "width clamped to 1")
	screen.set_zone(NAN)
	screen.set_zone_center(NAN)
	_check(is_equal_approx(screen.get_zone().x, 0.45), "NaN ignored")
	screen.free()


func _test_progress_and_quality() -> void:
	var screen: Control = await _session()
	var progress: Label = screen.get_node("%ProgressValue")
	var quality: Label = screen.get_node("%QualityValue")
	screen.set_progress(0.42)
	screen.set_quality(0.8)
	_check(progress.text == "42%" and quality.text == "80%", "progress and quality are two labels")
	_check(progress.is_visible_in_tree() and quality.is_visible_in_tree(), "both visible")
	_check(screen.get_node("%ProgressBar") != screen.get_node("%QualityBar"), "two bars")
	screen.set_quality(0.795)
	_check(quality.text == "79,5%", "a 0.5 miss is readable, got %s" % quality.text)
	_check(progress.text == "42%", "quality does not touch progress")
	screen.set_progress(0.29)
	_check(progress.text == "29%" and quality.text == "79,5%", "progress does not touch quality")
	screen.set_progress(0.999)
	_check(progress.text == "99%", "never reads 100% before the work is complete")
	screen.set_progress(1.7)
	_check(progress.text == "100%" and is_equal_approx(screen.get_progress(), 1.0), "clamped high")
	screen.set_quality(-2.0)
	_check(quality.text == "0%" and is_zero_approx(screen.get_quality()), "clamped low")
	screen.set_progress(NAN)
	screen.set_quality(NAN)
	_check(is_equal_approx(screen.get_progress(), 1.0) and is_zero_approx(screen.get_quality()), "NaN ignored")
	screen.progress_duration = 0.05
	screen.set_progress(0.25)
	screen.set_quality(0.6)
	await create_timer(0.2).timeout
	_check(is_equal_approx(screen.get_node("%ProgressBar").value, 0.25), "progress bar reaches the value")
	_check(is_equal_approx(screen.get_node("%QualityBar").value, 0.6), "quality bar reaches the value")
	screen.free()


func _test_dashboard_parts() -> void:
	var screen: Control = await _session()
	var app: Control = screen.get_node("%ControlTowerApp")
	screen.set_progress(0.0)
	_check(app.get_revealed_count() == 0, "0 % shows no part")
	var last_count: int = 0
	var last_amount: float = 0.0
	for i in range(1, 101):
		screen.set_progress(i / 100.0)
		_check(app.get_revealed_amount() > last_amount, "%d %% reveals more of the dashboard" % i)
		_check(app.get_revealed_count() >= last_count, "%d %% hides nothing" % i)
		last_count = app.get_revealed_count()
		last_amount = app.get_revealed_amount()
		if i == 99:
			_check(last_count < app.get_part_count(), "99 % is not complete")
	_check(last_count == app.get_part_count(), "100 % shows the complete dashboard")
	_check(app.get_part_count() > 20, "the dashboard is built from many parts")
	screen.set_progress(0.0)
	for i in 5:
		screen.set_progress(0.5)
	_check(app.get_revealed_count() == floori(0.5 * app.get_part_count()), "the parts depend only on the received progress")
	screen.clear_contract()
	_check(app.get_revealed_count() == 0, "without a contract the dashboard is empty")
	screen.free()


func _test_view_does_not_decide() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var app: Control = screen.get_node("%ControlTowerApp")
	screen.set_progress(0.5)
	screen.set_quality(0.7)
	var parts: int = app.get_revealed_count()
	for seconds in [1.0, 2.6]:  # In the middle of the zone, then far from it.
		bar.advance(seconds)
		_press(KEY_ENTER)
		_check(screen.get_feedback() == &"pending", "an attempt alone has no result")
	_check(is_equal_approx(screen.get_progress(), 0.5) and is_equal_approx(screen.get_quality(), 0.7), "attempts change neither progress nor quality")
	_check(app.get_revealed_count() == parts, "attempts build nothing")
	# The result is painted as received, even if it looks impossible from the view.
	screen.show_attempt_result(true)
	_check(screen.get_feedback() == &"hit", "paints the received hit outside the zone")
	_check(is_equal_approx(screen.get_progress(), 0.5) and is_equal_approx(screen.get_quality(), 0.7), "a result changes neither value")
	screen.free()


func _test_feedback() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var flash: Panel = screen.get_node("%Flash")
	var label: Label = screen.get_node("%ResultLabel")
	var cues: Array[StringName] = []
	screen.feedback_cue_requested.connect(func(cue: StringName) -> void: cues.append(cue))
	_check(not flash.visible, "no flash at start")
	bar.advance(0.6)
	_press(KEY_ENTER)
	_check(cues.is_empty() and not flash.visible, "no feedback before the result")
	screen.show_attempt_result(true)
	var hit_text: String = label.text
	var hit_color: Color = (flash.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color
	var hit_fill: bool = (flash.get_theme_stylebox(&"panel") as StyleBoxFlat).draw_center
	_check(flash.visible and flash.modulate.a > 0.9, "hit flashes")
	_check(is_equal_approx(bar.get_mark_position(), 0.3), "the mark stays where Enter was pressed")
	_check(bar.get_mark_state() == &"hit", "mark shows the hit")
	await create_timer(screen.flash_seconds + 0.25).timeout
	_check(not flash.visible, "the flash ends")
	bar.advance(2.0)
	_press(KEY_ENTER)
	_check(bar.get_mark_state() == &"pending", "a new attempt clears the previous result")
	screen.show_attempt_result(false)
	var miss_style: StyleBoxFlat = flash.get_theme_stylebox(&"panel")
	_check(flash.visible and miss_style.border_color != hit_color and miss_style.draw_center != hit_fill, "miss flashes with another color and shape")
	_check(label.text != hit_text and not label.text.is_empty(), "hit and miss read different")
	_check(bar.get_mark_state() == &"miss", "mark shows the miss")
	_check(cues == [&"hit", &"miss"], "sound hook: one cue per result, got %s" % [cues])
	screen.hide()
	screen.show_attempt_result(true)
	_check(cues.size() == 2, "hidden: no cue")
	screen.free()


func _test_reduce_motion() -> void:
	var screen: Control = await _session()
	screen.reduce_motion = true
	screen.progress_duration = 0.5
	var bar: Control = screen.get_node("%TimingBar")
	var flash: Panel = screen.get_node("%Flash")
	screen.set_progress(0.6)
	_check(is_equal_approx(screen.get_node("%ProgressBar").value, 0.6), "reduced: the bar jumps to the value")
	_press(KEY_ENTER)
	screen.show_attempt_result(true)
	_check(not (flash.get_theme_stylebox(&"panel") as StyleBoxFlat).draw_center, "reduced: the flash does not tint the screen")
	await process_frame
	await process_frame
	_check(is_equal_approx(flash.modulate.a, 1.0), "reduced: steady frame, no fade")
	await create_timer(screen.flash_seconds + 0.25).timeout
	_check(not flash.visible, "reduced: the frame ends too")
	_check(screen.get_feedback() == &"hit" and bar.get_mark_state() == &"hit", "reduced: the result is still readable")
	bar.advance(1.0)
	_check(bar.get_indicator_position() > 0.4, "reduced: the indicator still moves, it is the game")
	screen.free()


func _test_close() -> void:
	var screen: Control = await _session()
	var counter: Array[int] = [0]
	screen.computer_close_requested.connect(func() -> void: counter[0] += 1)
	_press(KEY_E)
	_check(counter[0] == 0, "the E that opened the screen does not close it")
	await process_frame
	await process_frame
	_press(KEY_E, true)
	_check(counter[0] == 0, "E echo ignored")
	_press(KEY_E)
	_check(counter[0] == 1, "E leaves (VIB-012)")
	_press(KEY_ESCAPE)
	_check(counter[0] == 2, "Escape leaves")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(2, 2)
	root.push_input(click)
	_check(counter[0] == 2, "a click (also 'interact') does not leave")
	screen.get_node("%CloseButton").pressed.emit()
	_check(counter[0] == 3, "the button leaves")
	_check(is_equal_approx(screen.get_progress(), 0.0) and screen.is_session_running(), "leaving is an intent: state unchanged")
	screen.hide()
	_press(KEY_E)
	_check(counter[0] == 3, "hidden: no intents")
	_check(screen.get_node("%CloseButton").focus_mode == Control.FOCUS_NONE, "no button can swallow Enter")
	screen.free()


func _test_tool_level() -> void:
	var screen: Control = await _session()
	var app: Control = screen.get_node("%ControlTowerApp")
	screen.set_progress(0.5)
	var parts: int = app.get_part_count()
	var shown: int = app.get_revealed_count()
	var names: Array[String] = []
	var texts: Array[String] = []
	for level in 4:
		screen.set_tool_level(level)
		await process_frame
		names.append(screen.get_node("%ToolLabel").text)
		texts.append(_all_text(app))
		_check(app.get_part_count() == parts and app.get_revealed_count() == shown, "level %d keeps structure and progress" % level)
	_check(names[0] != names[1] and names[1] != names[2] and names[2] != names[3], "each tool shows its name")
	_check(texts[0] == texts[1] and texts[1] == texts[2] and texts[2] == texts[3], "the content is the same in the four tools")
	screen.set_tool_level(9)
	_check(screen.get_tool_level() == 3, "level clamped")
	_check(screen.is_session_running(), "changing the tool does not stop the session")
	screen.free()


func _test_layout() -> void:
	for host_size: Vector2 in [Vector2(1600, 1000), Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var host := Control.new()
		host.size = host_size
		root.add_child(host)
		var screen: Control = _make()
		host.add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screen.set_contract(&"c1", "INVERSIONES Y COBRANZAS DEL CARIBE S.A.S.", "Portal de recobros con un nombre larguísimo que no acaba nunca", "viernes 18:00")
		screen.set_zone(0.2)
		screen.set_quality(0.795)
		screen.set_progress(1.0)
		screen.set_session_active(true)
		for i in 3:
			await process_frame
		var monitor: Control = screen.get_node("%Monitor")
		var rect: Rect2 = monitor.get_global_rect()
		_check(rect.size.is_equal_approx(SCREEN), "%s: monitor is 1600 x 1000, got %s" % [host_size, rect.size])
		_check((rect.get_center() - host_size * 0.5).length() < 1.5, "%s: monitor centered" % host_size)
		_check(Rect2(Vector2.ZERO, host_size).grow(0.5).encloses(rect), "%s: monitor inside" % host_size)
		_check(screen.size.is_equal_approx(host_size), "%s: the overlay fills its container, got %s" % [host_size, screen.size])
		for node in monitor.find_children("*", "Control", true, false):
			var control: Control = node
			if control.is_visible_in_tree():
				_check(rect.grow(0.5).encloses(control.get_global_rect()), "%s: %s inside the monitor" % [host_size, control.name])
		for label_name in ["%ProgressValue", "%QualityValue", "%HintLabel", "%ResultLabel"]:
			var label: Label = screen.get_node(label_name)
			_check(label.get_theme_font_size(&"font_size") >= 24, "%s at least 24 px" % label_name)
		var dock: Rect2 = screen.get_node("%Dock").get_global_rect()
		var app: Control = screen.get_node("%ControlTowerApp")
		_check(not app.get_global_rect().grow(-1.0).intersects(dock), "%s: the bar does not cover the dashboard" % host_size)
		_check(app.get_combined_minimum_size().y <= app.size.y + 0.5, "%s: the dashboard is not cut" % host_size)
		_check(dock.encloses(screen.get_node("%TimingBar").get_global_rect()), "%s: the bar is inside the dock" % host_size)
		host.free()


func _test_contrast() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var dock: StyleBoxFlat = screen.get_node("%Dock").get_theme_stylebox(&"panel")
	_check(is_equal_approx(dock.bg_color.a, 1.0), "the bar sits on an opaque dock, whatever the dashboard shows")
	_check(_contrast(bar.ZONE_COLOR, bar.TRACK_COLOR) >= 3.0, "zone over track")
	_check(_contrast(bar.INDICATOR_COLOR, bar.TRACK_COLOR) >= 4.5, "indicator over track")
	_check(_contrast(bar.INDICATOR_OUTLINE, bar.ZONE_COLOR) >= 4.5, "indicator outline over zone")
	_check(_contrast(bar.INDICATOR_SPENT_COLOR, bar.TRACK_COLOR) >= 3.0, "spent indicator over track")
	_check(_contrast(bar.BORDER_COLOR, dock.bg_color) >= 3.0, "bar border over dock")
	var app_bg: StyleBoxFlat = screen.get_node("%ControlTowerApp").get_theme_stylebox(&"panel")
	_check(_contrast(app_bg.bg_color, dock.bg_color) >= 3.0, "dock over dashboard")
	screen.free()


func _test_playground_ten_attempts() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var screen: Control = playground.get_node("%ComputerScreen")
	var stub: Node = playground.get_node("%VibecodingStub")
	var bar: Control = screen.get_node("%TimingBar")
	screen.set_process(false)
	var positions: Array[float] = []
	var results: Array[bool] = []
	var cues: Array[StringName] = []
	screen.attempt_requested.connect(func(p: float) -> void: positions.append(p))
	stub.attempt_resolved.connect(func(hit: bool, _work: float) -> void: results.append(hit))
	screen.feedback_cue_requested.connect(func(cue: StringName) -> void: cues.append(cue))
	bar.set_zone(0.2, 0.5)
	stub.zone_center = 0.5
	# Alternates: middle of the zone (1 s into the crossing) and near the end (1.8 s).
	for i in 10:
		var at: float = 1.0 if i % 2 == 0 else 1.8
		bar.advance(at)
		_press(KEY_ENTER)
		_press(KEY_ENTER, true)
		_press(KEY_ENTER)
		bar.advance(2.0 - at)
	_check(positions.size() == 10 and results.size() == 10 and cues.size() == 10, "10 attempts, 10 results, 10 cues: %d/%d/%d" % [positions.size(), results.size(), cues.size()])
	_check(results == [true, false, true, false, true, false, true, false, true, false], "each result belongs to its attempt: %s" % [results])
	for i in mini(results.size(), cues.size()):
		_check(cues[i] == (&"hit" if results[i] else &"miss"), "cue %d matches its result" % i)
	_check(is_equal_approx(screen.get_progress(), stub.get_progress()), "screen paints the stub progress")
	_check(is_equal_approx(screen.get_quality(), stub.get_quality()), "screen paints the stub quality")
	playground.free()


# --- Helpers -----------------------------------------------------------------

func _make() -> Control:
	var screen: Control = ScreenScene.instantiate()
	screen.progress_duration = 0.0
	screen.set_process(false)  # The test owns the clock.
	return screen


func _session() -> Control:
	var screen: Control = _make()
	root.add_child(screen)
	await process_frame
	screen.set_process(false)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	screen.set_zone(0.2)
	screen.set_zone_center(0.5)
	screen.hide()
	screen.show()
	screen.set_session_active(true)
	return screen


func _record(screen: Control) -> Array[float]:
	var attempts: Array[float] = []
	screen.attempt_requested.connect(func(p: float) -> void: attempts.append(p))
	return attempts


func _press(key: Key, echo: bool = false, alt: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	event.alt_pressed = alt
	root.push_input(event)


func _repeat(step: float, total: float) -> Array[float]:
	var parts: Array[float] = []
	var count: int = floori(total / step)
	for i in count:
		parts.append(step)
	parts.append(total - count * step)
	return parts


func _all_text(node: Node) -> String:
	var text: String = ""
	for child in node.find_children("*", "Label", true, false):
		text += (child as Label).text + "|"
	return text


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func _contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
