extends SceneTree
## Headless test for the vibecoding screen against docs/contracts/presentation_computer.md.
## Run: godot --headless --path . -s res://game/presentation/computer/tests/test_computer_screen.gd

const ScreenScene: PackedScene = preload("res://game/presentation/computer/computer_screen.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/computer/computer_playground.tscn")
const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")
const TowerApp = preload("res://game/presentation/computer/scripts/control_tower_app.gd")
const TimingBarScript = preload("res://game/presentation/computer/scripts/timing_bar.gd")
const ToolIconScript = preload("res://game/presentation/computer/scripts/tool_icon.gd")
const SCREEN := Vector2(1600, 1000)
const LEVEL_NAMES: PackedStringArray = ["I", "II", "III", "IV"]
## Smallest visible step of the mean gradient saturation between escalating tiers (T-534).
const MIN_SATURATION_STEP := 0.04
## Purple stops of III stay soft; IV may be vivid, but never a rainbow (hue band checked as well).
const SOFT_SATURATION_LIMIT := 0.5
const VIVID_SATURATION_LIMIT := 0.7
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")

var _failures: int = 0
var _crossings: Array[int] = []


func _initialize() -> void:
	await _test_standalone_and_before_ready()
	await _test_indicator_bounces()
	await _test_delta_partitions()
	await _test_attempt_key()
	await _test_multiple_attempts_per_crossing()
	await _test_attempt_carries_the_crossing_index()
	await _test_enter_hand()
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
	await _test_contract_change_resets_values()
	await _test_tool_level()
	await _test_tool_styles_palette()
	await _test_zone_flat_green()
	await _test_layout()
	await _test_contrast()
	await _test_dashboard_contrast()
	await _test_playground_ten_attempts()
	await _test_playground_level_selector()
	await _test_zone_resize_animated()
	await _test_zone_resize_reduce_motion()
	await _test_elucubration()
	await _test_elucubration_styles()
	await _test_playground_zone_rule()
	await _test_playground_elucubration()
	await _test_decoy_zone()
	await _test_idempotent_setters()
	await _test_project_choice()
	if _failures == 0:
		print("PASS test_computer_screen")
	quit(1 if _failures > 0 else 0)


func _test_standalone_and_before_ready() -> void:
	var screen: Control = ScreenScene.instantiate()
	screen.set_tool_level(2)
	screen.set_zone(0.3)
	screen.set_zone_center(0.4)
	screen.set_crossing_seconds(1.5)
	screen.set_progress(0.5)
	screen.set_quality(0.8)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "viernes")
	screen.set_session_active(true)
	root.add_child(screen)
	await process_frame
	_check(screen.get_tool_level() == 2, "tool level kept before ready")
	_check(is_equal_approx(screen.get_zone().x, 0.25) and is_equal_approx(screen.get_zone().y, 0.55), "zone kept before ready")
	_check(is_equal_approx(screen.get_node("%TimingBar").crossing_seconds, 1.5), "sweep time kept before ready")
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


## T-401: the screen passes the timing-bar crossing with the indicator position
## so the session can gate repeats while the elucubración buff is active.
func _test_attempt_carries_the_crossing_index() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	_crossings.clear()
	var attempts: Array[float] = _record(screen)
	_press(KEY_ENTER)
	bar.advance(2.5)
	_press(KEY_ENTER)
	bar.advance(2.0)
	_press(KEY_ENTER)
	_check(attempts.size() == 3 and _crossings == [0, 1, 2], "each press reports the crossing it happened in, got %s" % [_crossings])

	_press(KEY_ENTER)
	_check(screen.get_feedback() == &"pending" and bar.get_mark_state() == &"pending", "an unanswered press shows the pending mark")
	screen.discard_pending_attempt()
	_check(screen.get_feedback() == &"" and bar.get_mark_state() == &"", "discarding the pending press clears the feedback and the mark")
	screen.show_attempt_result(true)
	screen.discard_pending_attempt()
	_check(screen.get_feedback() == &"hit", "discarding with no pending press keeps the last result")
	screen.free()


func _test_multiple_attempts_per_crossing() -> void:
	# Held for 10 s: the key repeats as echo on every frame. Echo is not a press.
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	var attempts: Array[float] = _record(screen)
	_press(KEY_ENTER)
	for i in 600:
		_press(KEY_ENTER, true)
		bar.advance(1.0 / 60.0)
	_check(attempts.size() == 1, "holding Enter 10 s emits 1 attempt, got %d" % attempts.size())
	screen.free()

	# Hammered for 10 s (fresh press and release on every frame): every press counts.
	screen = await _session()
	bar = screen.get_node("%TimingBar")
	attempts = _record(screen)
	for i in 600:
		_press(KEY_ENTER)
		bar.advance(1.0 / 60.0)
	_check(attempts.size() == 600, "every Enter press counts inside one crossing, got %d" % attempts.size())
	_check(bar.get_crossing_index() >= 4, "the hammering spans several crossings, got %d" % bar.get_crossing_index())
	screen.free()

	# A hitch longer than a crossing does not gate the presses that follow it.
	screen = await _session()
	bar = screen.get_node("%TimingBar")
	attempts = _record(screen)
	_press(KEY_ENTER)
	bar.advance(7.0)
	for i in 5:
		_press(KEY_ENTER)
	_check(attempts.size() == 6, "a 7 s hitch does not stop later attempts, got %d" % attempts.size())
	# Repeating the same state in the middle of a crossing does not close the gate either.
	screen.set_session_active(true)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	screen.set_zone(0.15)
	screen.hide()
	screen.show()
	_press(KEY_ENTER)
	_check(attempts.size() == 7, "replayed state still accepts the attempt, got %d" % attempts.size())
	screen.free()


## ART-002 / T-545: a hand presses the ENTER key whenever an attempt fires.
func _test_enter_hand() -> void:
	var screen: Control = await _session()
	var hand: Control = screen.get_node("%EnterHand")
	_check(hand.is_visible_in_tree(), "the hand shows next to ENTER while the session runs")
	_check(hand.get_parent().get_parent() == screen.get_node("%EnterKey").get_parent(), "the hand sits in the same row as ENTER")
	_check(not screen.is_hand_pressing() and screen.get_hand_press_count() == 0, "the hand rests before the first attempt")
	_press(KEY_ENTER)
	_check(screen.get_hand_press_count() == 1 and screen.is_hand_pressing(), "an attempt starts the press animation")
	await create_timer(0.5).timeout
	_check(not screen.is_hand_pressing(), "the press animation ends")
	_check(is_zero_approx(hand.position.y) and is_zero_approx(hand.position.x), "the hand returns to rest")
	_press(KEY_ENTER, true)
	_check(screen.get_hand_press_count() == 1, "key repeat does not press the hand")
	_press(KEY_ENTER)
	_press(KEY_ENTER)
	_check(screen.get_hand_press_count() == 3, "every press restarts the animation")
	screen.set_session_active(false)
	_check(not hand.is_visible_in_tree(), "the hand hides with the ENTER key when no session runs")
	screen.free()

	screen = await _session()
	screen.reduce_motion = true
	_press(KEY_ENTER)
	_check(screen.get_hand_press_count() == 1 and not screen.is_hand_pressing(), "reduce motion counts the press with no animation")
	hand = screen.get_node("%EnterHand")
	_check(is_zero_approx(hand.position.y) and is_zero_approx(hand.position.x), "reduce motion leaves the hand still")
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
	screen.attempt_requested.connect(func(_p: float, _c: int) -> void:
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
	_check(attempts.size() == 3, "unblocking opens attempts again, got %d" % attempts.size())
	screen.free()


func _test_proposed_parameters() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	_check(bar.back_and_forth and is_equal_approx(bar.crossing_seconds, 2.0), "proposed values of the GDD are the default")
	bar.back_and_forth = false
	bar.advance(2.5)
	_check(is_equal_approx(bar.get_indicator_position(), 0.25), "without bounce every crossing starts at the left")
	var attempts: Array[float] = _record(screen)
	for i in 5:
		_press(KEY_ENTER)
	_check(attempts.size() == 5, "every press counts, there is no per-crossing limit")
	screen.set_crossing_seconds(1.0)
	_check(is_equal_approx(bar.crossing_seconds, 1.0), "the screen forwards the received sweep time")
	bar.advance(0.5)
	_check(is_equal_approx(bar.get_indicator_position(), 0.75), "the new sweep time applies at once, got %.4f" % bar.get_indicator_position())
	for bad in [NAN, INF, 0.0, -1.0]:
		screen.set_crossing_seconds(bad)
	_check(is_equal_approx(bar.crossing_seconds, 1.0), "invalid sweep times are ignored")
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
	# The key that opened the screen is still down in the frame it appears: ignore it.
	_press(KEY_E)
	_check(counter[0] == 0, "E in the show frame does not leave")
	await process_frame
	_press(KEY_E)
	_check(counter[0] == 1, "E leaves from the next frame")
	await process_frame
	await process_frame
	_click(MOUSE_BUTTON_RIGHT)
	_check(counter[0] == 1, "right click does not leave")
	_press(KEY_ESCAPE)
	_check(counter[0] == 2, "Escape leaves")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(2, 2)
	root.push_input(click)
	_check(counter[0] == 2, "a left click does not leave")
	screen.get_node("%CloseButton").pressed.emit()
	_check(counter[0] == 3, "the button leaves")
	_check(is_equal_approx(screen.get_progress(), 0.0) and screen.is_session_running(), "leaving is an intent: state unchanged")
	screen.hide()
	_click(MOUSE_BUTTON_RIGHT)
	_check(counter[0] == 3, "hidden: no intents")
	_check(screen.get_node("%CloseButton").focus_mode == Control.FOCUS_NONE, "no button can swallow Enter")
	screen.free()


func _test_contract_change_resets_values() -> void:
	var screen: Control = await _session()
	screen.set_progress(0.6)
	screen.set_quality(0.7)
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	_check(is_equal_approx(screen.get_progress(), 0.6) and is_equal_approx(screen.get_quality(), 0.7),
		"the same contract keeps its progress and quality")
	screen.set_contract(&"c2", "OTRO", "App", "mañana")
	_check(is_equal_approx(screen.get_progress(), 0.0) and screen.get_quality() == -1.0,
		"another contract starts without the old progress and quality")
	_check(screen.get_node("%ProgressValue").text == "0%", "the progress label follows")
	_check(screen.get_node("%ContractLabel").text == "OTRO — App — Entrega: mañana", "the header shows the new contract")
	screen.set_progress(0.4)
	screen.set_quality(0.5)
	screen.clear_contract()
	_check(is_equal_approx(screen.get_progress(), 0.0) and screen.get_quality() == -1.0,
		"clearing the contract drops progress and quality")
	screen.set_contract(&"c1", "CLIENTE", "Portal", "hoy")
	_check(is_equal_approx(screen.get_progress(), 0.0) and screen.get_quality() == -1.0,
		"a contract set after a clear does not inherit values")
	screen.free()


func _test_tool_level() -> void:
	var screen: Control = await _session()
	var app: Control = screen.get_node("%ControlTowerApp")
	screen.set_progress(0.5)
	screen.set_quality(0.7)
	var bar: Control = screen.get_node("%TimingBar")
	bar.advance(0.6)
	_press(KEY_ENTER)
	screen.show_attempt_result(true)
	bar.advance(0.3)
	await process_frame
	var parts: int = app.get_part_count()
	var shown: int = app.get_revealed_count()
	var nodes: Array[Node] = screen.find_children("*", "", true, false)
	var frame: StyleBox = screen.get_node("Center/Monitor/Frame").get_theme_stylebox(&"panel")
	var monitor_size: Vector2 = screen.get_node("%Monitor").size
	var state: Array = _session_state(screen)
	var names: Array[String] = []
	var texts: Array[String] = []
	var icons: Array[int] = []
	for level in [1, 2, 3, 0]:
		screen.set_tool_level(level)
		await process_frame
		names.append(screen.get_node("%ToolLabel").text)
		texts.append(_all_text(app))
		icons.append(screen.get_node("%ToolIcon").level)
		_check(app.get_part_count() == parts and app.get_revealed_count() == shown, "level %d keeps structure and progress" % level)
		_check(screen.find_children("*", "", true, false) == nodes, "level %d: same nodes, the scene is not rebuilt" % level)
		_check(screen.get_node("Center/Monitor/Frame").get_theme_stylebox(&"panel") == frame, "level %d: the computer (frame) does not change" % level)
		_check(screen.get_node("%Monitor").size == monitor_size, "level %d: same monitor size" % level)
		_check(_session_state(screen) == state, "level %d: the vibecoding session is untouched %s vs %s" % [level, _session_state(screen), state])
	_check(names[0] != names[1] and names[1] != names[2] and names[2] != names[3], "each tool shows its name")
	_check(icons == [1, 2, 3, 0], "each tool shows its own icon, got %s" % [icons])
	_check(texts[0] == texts[1] and texts[1] == texts[2] and texts[2] == texts[3], "the content is the same in the four tools")
	screen.set_tool_level(9)
	_check(screen.get_tool_level() == 3, "level clamped")
	_check(screen.is_session_running(), "changing the tool does not stop the session")
	_check(ToolStyles.CONTINGENCY_LEVEL == 0, "contingency uses the level I look")
	screen.free()


## Everything of the session that a tool change must keep.
func _session_state(screen: Control) -> Array:
	var bar: Control = screen.get_node("%TimingBar")
	return [screen.get_progress(), screen.get_quality(), screen.get_zone(), screen.is_session_running(),
		screen.get_feedback(), screen.get_contract_id(), bar.get_indicator_position(), bar.get_crossing_index(),
		bar.get_mark_state(), bar.get_mark_position(), bar.crossing_seconds, screen.get_node("%HintLabel").text]


## Team comment of 2/12 ("spam de colores", "mucho contraste"): the four styles use
## only the short palette of the theme. Each tool keeps one identity that is not a
## color (font, badge, sparkles, corners), so they still differ at a glance.
func _test_tool_styles_palette() -> void:
	_check(ToolStyles.LEVELS.size() == 4, "four tool styles")
	for level in 4:
		var tool: Dictionary = ToolStyles.LEVELS[level]
		var name: String = LEVEL_NAMES[level]
		var colors: Dictionary = tool["dashboard"]
		var off: Array = []
		for key: StringName in colors:
			if not _in_palette(colors[key]):
				off.append(key)
		for stop: Color in tool["look"]["background"]:
			if not _in_palette(stop):
				off.append("background %s" % stop)
		if not _in_palette(tool["look"]["sidebar"]):
			off.append("sidebar")
		for key in ["chrome", "dock", "dock_line"]:
			if not _in_palette(tool[key]):
				off.append(key)
		_check(off.is_empty(), "%s: every interface color is from the palette, off: %s" % [name, off])
		_check(tool["look"]["sidebar"] is Color, "%s: plain sidebar" % name)
		_check(tool["timing"] == ToolStyles.LEVELS[0]["timing"], "%s: the timing bar is the same at every level" % name)
	# GDD table 10 / VIB-020, sober: I light, II dark, III and IV soft purple gradients.
	var backgrounds: Array = []
	for level in 4:
		backgrounds.append(ToolStyles.LEVELS[level]["look"]["background"])
	_check(backgrounds[0].size() == 1 and _luminance(backgrounds[0][0]) > 0.75, "I is light and plain (GDD table 10)")
	_check(backgrounds[1].size() == 1 and _luminance(backgrounds[1][0]) < 0.03, "II is dark and plain (GDD table 10)")
	_check(backgrounds[2].size() >= 2 and backgrounds[3].size() >= 2, "III and IV have a gradient (GDD table 10)")
	_check(_spread(backgrounds[3]) > _spread(backgrounds[2]), "the gradient of IV is more intense than the one of III")
	# T-534 (VIB-020, GDD-D2): the decorative surfaces escalate I < III < IV in saturation by a
	# visible margin, while the timing bar and the card text stay identical at every level.
	var saturation_i := _saturation(backgrounds[0])
	var saturation_iii := _saturation(backgrounds[2])
	var saturation_iv := _saturation(backgrounds[3])
	_check(saturation_i + MIN_SATURATION_STEP <= saturation_iii,
		"decorative saturation rises from I (%.2f) to III (%.2f)" % [saturation_i, saturation_iii])
	_check(saturation_iii + MIN_SATURATION_STEP <= saturation_iv,
		"decorative saturation rises from III (%.2f) to IV (%.2f)" % [saturation_iii, saturation_iv])
	for level in [2, 3]:
		_check(ToolStyles.LEVELS[level]["dashboard"] == ToolStyles.LEVELS[1]["dashboard"],
			"%s: card and text colors keep the sober palette of II" % LEVEL_NAMES[level])
	for level in [2, 3]:
		var saturation_limit := SOFT_SATURATION_LIMIT if level == 2 else VIVID_SATURATION_LIMIT
		for stop: Color in backgrounds[level]:
			_check(stop.h > 0.68 and stop.h < 0.80 and stop.s < saturation_limit, "%s: gradient stop %s is a purple (h %.2f s %.2f), no rainbow" % [LEVEL_NAMES[level], stop, stop.h, stop.s])
	_check(ToolStyles.LEVELS[1]["mono"] and not ToolStyles.LEVELS[0]["mono"] and not ToolStyles.LEVELS[2]["mono"] and not ToolStyles.LEVELS[3]["mono"], "only II uses the terminal font")
	_check(ToolStyles.LEVELS[3]["look"]["sparkles"] and not ToolStyles.LEVELS[2]["look"]["sparkles"], "only IV looks over-generated")
	var badges: Array[bool] = []
	var identities: Array = []
	for level in 4:
		var tool: Dictionary = ToolStyles.LEVELS[level]
		badges.append(tool["look"]["badge"])
		identities.append([tool["mono"], tool["look"]["badge"], tool["look"]["sparkles"], tool["look"]["radius"]])
	_check(badges == [false, false, true, true], "the AI-Powered badge from level III on (VIB-020)")
	for a in 4:
		for b in range(a + 1, 4):
			_check(identities[a] != identities[b], "%s and %s differ by something else than color" % [LEVEL_NAMES[a], LEVEL_NAMES[b]])

	var screen: Control = await _session()
	screen.size = SCREEN
	var app: Control = screen.get_node("%ControlTowerApp")
	var bar: Control = screen.get_node("%TimingBar")
	for level in 4:
		screen.set_tool_level(level)
		await process_frame
		var name: String = LEVEL_NAMES[level]
		var gradient: bool = backgrounds[level].size() > 1
		_check((app.get_theme_stylebox(&"panel") is StyleBoxTexture) == gradient, "level %s paints its background %s" % [name, "with a gradient" if gradient else "plain"])
		_check((screen.get_node("%Monitor").theme != null) == ToolStyles.LEVELS[level]["mono"], "level %s font" % name)
		_check(app.find_child("Badge", true, false).visible == badges[level], "level %s badge shown: %s" % [name, badges[level]])
		var off: Array = _off_palette(screen.get_node("%Monitor"))
		_check(off.is_empty(), "level %s: every color painted on the monitor is from the palette, off: %s" % [name, off])
	for cue: StringName in bar.MARK_COLORS:
		_check(_in_palette(bar.MARK_COLORS[cue]), "mark %s is from the palette" % cue)
	for state: StringName in screen.RESULT_COLORS:
		_check(_in_palette(screen.RESULT_COLORS[state]), "result text '%s' is from the palette" % state)
	for color in [ToolIconScript.INK, ToolIconScript.INK_MUTED, ToolIconScript.INK_DARK]:
		_check(_in_palette(color), "tool icon ink %s is from the palette" % color)
	# The flash of both results.
	bar.advance(0.2)
	_press(KEY_ENTER)
	screen.show_attempt_result(true)
	var flash: Panel = screen.get_node("%Flash")
	_check(_off_palette(flash).is_empty(), "the hit flash is from the palette: %s" % [_off_palette(flash)])
	bar.advance(2.0)
	_press(KEY_ENTER)
	screen.show_attempt_result(false)
	_check(_off_palette(flash).is_empty(), "the miss flash is from the palette: %s" % [_off_palette(flash)])
	screen.free()


## Short palette of the interface (theme/scripts/palette.gd, decision of 2/12), plus
## TRACK and OUTLINE of the bars. Alpha does not count: a palette color made
## translucent is still that color.
func _in_palette(color: Color) -> bool:
	if color.a <= 0.0:
		return true
	for allowed: Color in [Palette.BACKGROUND, Palette.PANEL, Palette.PANEL_BORDER, Palette.BUTTON,
			Palette.BUTTON_HOVER, Palette.BUTTON_PRESSED, Palette.ACCENT, Palette.TEXT, Palette.TEXT_MUTED,
			Palette.TRACK, Palette.OUTLINE] + ToolStyles.SURFACES:
		if absf(color.r - allowed.r) < 0.003 and absf(color.g - allowed.g) < 0.003 and absf(color.b - allowed.b) < 0.003:
			return true
	return false


## Colors under [param node] that are not from the palette: style boxes, text colors,
## the fills of the GradientPanels and the title. A StyleBoxTexture (a gradient) is
## reported as well.
func _off_palette(node: Node) -> Array:
	var off: Array = []
	for item in [node] + node.find_children("*", "Control", true, false):
		var control: Control = item
		if not control.is_visible_in_tree():
			continue
		for box_name in [&"panel", &"normal", &"hover", &"pressed", &"fill", &"background"]:
			if not control.has_theme_stylebox_override(box_name):
				continue
			var box: StyleBox = control.get_theme_stylebox(box_name)
			if box is StyleBoxTexture:
				# Only the dashboard background of III and IV may be a gradient.
				var texture: GradientTexture2D = (box as StyleBoxTexture).texture as GradientTexture2D
				if not control.name.begins_with("ControlTowerApp") or texture == null:
					off.append("%s/%s gradient" % [control.name, box_name])
				else:
					for color: Color in texture.gradient.colors:
						if not _in_palette(color):
							off.append("%s/%s gradient %s" % [control.name, box_name, color])
			elif box is StyleBoxFlat:
				var flat: StyleBoxFlat = box
				if flat.draw_center and not _in_palette(flat.bg_color):
					off.append("%s/%s %s" % [control.name, box_name, flat.bg_color])
				if flat.get_border_width_min() > 0 or flat.border_width_top > 0 or flat.border_width_right > 0:
					if not _in_palette(flat.border_color):
						off.append("%s/%s border %s" % [control.name, box_name, flat.border_color])
		if control.has_theme_color_override(&"font_color") and not _in_palette(control.get_theme_color(&"font_color")):
			off.append("%s text %s" % [control.name, control.get_theme_color(&"font_color")])
		if control.has_method(&"get_fill"):
			for color: Color in control.get_fill():
				if not _in_palette(color):
					off.append("%s fill %s" % [control.name, color])
			if control.get_fill().size() > 1:
				off.append("%s gradient fill" % control.name)
		if control.get(&"color_start") is Color:
			for color: Color in [control.get(&"color_start"), control.get(&"color_end")]:
				if not _in_palette(color):
					off.append("%s title %s" % [control.name, color])
	return off


## The zone is plain green at every level (comment of 2/12): one flat color, the
## action green of the palette. No stripes, no gradient, no shader, no shimmer: the
## color does not change with time nor while the width slides. Only its edges and its
## label mark it besides the color. Only elucubration changes it: the whole bar becomes
## the HUD rumination bar (its shader), the one shader the screen ever shows.
func _test_zone_flat_green() -> void:
	var screen: Control = await _session()
	screen.size = SCREEN
	await process_frame
	var bar: Control = screen.get_node("%TimingBar")
	for level in 4:
		screen.set_tool_level(level)
		var name: String = LEVEL_NAMES[level]
		var style: Dictionary = ToolStyles.LEVELS[level]["timing"]
		_check(style[&"zone"] == Palette.BUTTON, "%s: the zone is the action green of the palette, got %s" % [name, style[&"zone"]])
		_check(not style.has(&"hatch"), "%s: the zone style has no hatch color" % name)
		_check(bar.get_zone_color() == Palette.BUTTON, "%s: the painted zone is Palette.BUTTON" % name)
		_check(_shaders_in(bar).is_empty() and bar.material == null, "%s: no material or shader on the bar" % name)
		# The color is the same along time and while the width slides.
		var colors: Array[Color] = []
		for step in 4:
			bar.advance(0.37)
			await process_frame
			colors.append(bar.get_zone_color())
		screen.set_zone(0.17 if level % 2 == 0 else 0.2)
		_check(bar.is_zone_animating(), "%s: the width slides" % name)
		for step in 3:
			await create_timer(0.05).timeout
			colors.append(bar.get_zone_color())
		var same: bool = true
		for color in colors:
			same = same and color == Palette.BUTTON
		_check(same, "%s: no shimmer, the zone stays %s over time and while sliding" % [name, Palette.BUTTON])
		# Elucubration: the HUD rumination bar over the timing bar and the progress bar.
		screen.set_elucubration_active(true)
		await _transform_settled()
		var liquid: ColorRect = bar.get_liquid()
		var progress_liquid: ColorRect = screen.get_node("%ProgressBar").get_child(0, true)
		_check(liquid != null and liquid.visible and (liquid.material as ShaderMaterial).shader == PillBarShader, "%s: elucubration lays the HUD rumination bar over the timing bar" % name)
		_check(progress_liquid.visible and (progress_liquid.material as ShaderMaterial).shader == PillBarShader, "%s: and over the progress bar" % name)
		_check((liquid.material as ShaderMaterial).get_shader_parameter(&"fill_color") == Palette.RUMINATION, "%s: with the rumination violet" % name)
		_check(Rect2(liquid.position, liquid.size).encloses(bar.get_track_rect()), "%s: the liquid covers the whole bar" % name)
		screen.set_elucubration_active(false)
		await _transform_settled()
		_check(not liquid.visible and not progress_liquid.visible and bar.get_zone_color() == Palette.BUTTON, "%s: after elucubration the zone is flat green again" % name)
	_check(_shaders_in(screen).is_empty(), "no shader on the normal computer screen")
	screen.free()


## Waits until the elucubration transform of the bar and the progress bar is over.
func _transform_settled() -> void:
	await create_timer(TimingBarScript.TRANSFORM_SECONDS + 0.15).timeout


## Every shown CanvasItem under [param node] (itself included) with a ShaderMaterial.
## The hidden rumination liquid waits for elucubration and does not count.
func _shaders_in(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for item in [node] + node.find_children("*", "CanvasItem", true, false):
		if item is CanvasItem and (item as CanvasItem).visible and (item as CanvasItem).material is ShaderMaterial:
			found.append(item)
	return found


func _test_layout() -> void:
	var cases: Array = []
	for host_size: Vector2 in [Vector2(1600, 1000), Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		cases.append([host_size, 0])
	for level in [1, 2, 3]:
		cases.append([Vector2(1920, 1080), level])
	cases.append([Vector2(2520, 1080), 1])
	cases.append([Vector2(1920, 1200), 3])
	for case: Array in cases:
		var host_size: Vector2 = case[0]
		var host := Control.new()
		host.size = host_size
		root.add_child(host)
		var screen: Control = _make()
		screen.set_tool_level(case[1])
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
	# WCAG 2.1: 3:1 for graphics (1.4.11), 4.5:1 for text (1.4.3). The figures are printed.
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	for level in 4:
		screen.set_tool_level(level)
		var name: String = LEVEL_NAMES[level]
		var dock: StyleBoxFlat = screen.get_node("%Dock").get_theme_stylebox(&"panel")
		var s: Dictionary = bar.get_style()
		_check(is_equal_approx(dock.bg_color.a, 1.0) and is_equal_approx(s[&"track"].a, 1.0), "%s: the bar sits on an opaque dock, whatever the dashboard shows" % name)
		var figures: Dictionary = {
			"zona/pista": [_contrast(s[&"zone"], s[&"track"]), 3.0],
			"borde de zona/pista": [_contrast(s[&"zone_edge"], s[&"track"]), 3.0],
			"cursor/pista": [_contrast(s[&"indicator"], s[&"track"]), 4.5],
			"contorno del cursor/zona": [_contrast(s[&"indicator_outline"], s[&"zone"]), 4.5],
			"contorno/cursor": [_contrast(s[&"indicator_outline"], s[&"indicator"]), 4.5],
			"cursor gastado/pista": [_contrast(s[&"indicator_spent"], s[&"track"]), 3.0],
			"marco de la barra/dock": [_contrast(s[&"border"], dock.bg_color), 3.0],
			"texto de la zona/dock": [_contrast(s[&"label"], dock.bg_color), 4.5],
		}
		for cue: StringName in bar.MARK_COLORS:
			figures["marca %s/dock" % cue] = [_contrast(bar.MARK_COLORS[cue], dock.bg_color), 3.0]
		var line: PackedStringArray = []
		for key: String in figures:
			var pair: Array = figures[key]
			line.append("%s %.1f" % [key, pair[0]])
			_check(pair[0] >= pair[1], "%s: %s %.2f < %.1f" % [name, key, pair[0], pair[1]])
		print("contraste barra %s: %s" % [name, ", ".join(line)])
	screen.free()


## Texts of the dashboard over their real surface, translucent cards composed over
## every stop of the background gradient.
func _test_dashboard_contrast() -> void:
	for level in 4:
		var name: String = LEVEL_NAMES[level]
		var c: Dictionary = ToolStyles.LEVELS[level]["dashboard"]
		var look: Dictionary = ToolStyles.LEVELS[level]["look"]
		var worst: Dictionary = {}
		for stop: Color in look["background"]:
			var card: Color = _over(c[&"card"], stop)
			_worst(worst, "texto/tarjeta", _contrast(c[&"ink"], card))
			_worst(worst, "texto tenue/tarjeta", _contrast(c[&"ink_muted"], card))
			_worst(worst, "positivo/tarjeta", _contrast(c[&"positive"], card))
			_worst(worst, "texto/fondo", _contrast(c[&"bg_ink"], stop))
			_worst(worst, "título/fondo", minf(_contrast(c[&"title_start"], stop), _contrast(c[&"title_end"], stop)))
			var side: Color = _over(look["sidebar"], stop)
			_worst(worst, "menú/lateral", _contrast(c[&"side_ink"], side))
			_worst(worst, "menú tenue/lateral", _contrast(c[&"side_muted"], side))
			_worst(worst, "menú elegido", _contrast(c[&"side_accent"], side))
			_worst(worst, "borde del menú elegido", _contrast(c[&"side_selected"], side))
		_worst(worst, "letra del logo", _contrast(c[&"logo_ink"], c[&"brand"]))
		_worst(worst, "insignia", _contrast(c[&"badge_ink"], c[&"badge"]))
		_worst(worst, "botón Ver", _contrast(c[&"on_button"], c[&"button"]))
		var limits: Dictionary = {"positivo/tarjeta": 3.0, "título/fondo": 3.0, "letra del logo": 3.0, "borde del menú elegido": 3.0}
		var line: PackedStringArray = []
		for key: String in worst:
			line.append("%s %.1f" % [key, worst[key]])
			_check(worst[key] >= limits.get(key, 4.5), "%s: %s %.2f" % [name, key, worst[key]])
		print("contraste tablero %s: %s" % [name, ", ".join(line)])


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
	screen.attempt_requested.connect(func(p: float, _c: int) -> void: positions.append(p))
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
	_check(positions.size() == 20 and results.size() == 20 and cues.size() == 20, "20 attempts, 20 results, 20 cues: %d/%d/%d" % [positions.size(), results.size(), cues.size()])
	var expected: Array[bool] = []
	for i in 10:
		expected.append(i % 2 == 0)
		expected.append(i % 2 == 0)
	_check(results == expected, "each result belongs to its attempt: %s" % [results])
	for i in mini(results.size(), cues.size()):
		_check(cues[i] == (&"hit" if results[i] else &"miss"), "cue %d matches its result" % i)
	_check(is_equal_approx(screen.get_progress(), stub.get_progress()), "screen paints the stub progress")
	_check(is_equal_approx(screen.get_quality(), stub.get_quality()), "screen paints the stub quality")
	playground.free()


## Level selector I-IV, and the texture of the monitor is the same object at every
## level (diegetic_screens.md invariant 2: R3 keeps it in its material).
func _test_playground_level_selector() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var screen: Control = playground.get_node("%ComputerScreen")
	var texture: Texture2D = playground.get_screen_texture()
	_check(texture is ViewportTexture, "the monitor texture comes from its SubViewport")
	var buttons: Array[Node] = playground.get_node("%LevelButtons").get_children()
	_check(buttons.size() == 4, "one button per tool level")
	var captions: Array[String] = []
	for button: Button in buttons:
		captions.append(button.text)
	_check(captions == ["I", "II", "III", "IV"], "the selector reads I-IV, got %s" % [captions])
	var progress: float = screen.get_progress()
	var contract: StringName = screen.get_contract_id()
	for level in [3, 1, 2, 0]:
		(buttons[level] as Button).pressed.emit()
		await process_frame
		_check(screen.get_tool_level() == level, "button %s selects level %d" % [captions[level], level])
		_check((buttons[level] as Button).button_pressed, "button %s shows the selected level" % captions[level])
		_check(playground.get_screen_texture() == texture, "level %d: the screen texture is the same instance" % level)
		_check(playground.get_node("%ToolName").text == ToolStyles.LEVELS[level]["name"], "the playground names the tool")
	_check(is_equal_approx(screen.get_progress(), progress) and screen.get_contract_id() == contract, "the selector only changes the look")
	playground.free()


## A new width slides from the old one to the received one; the place stays.
func _test_zone_resize_animated() -> void:
	var screen: Control = await _session()
	screen.size = SCREEN
	await process_frame
	var bar: Control = screen.get_node("%TimingBar")
	_check(screen.zone_resize_seconds > 0.0 and screen.zone_resize_seconds <= 0.5, "the resize is short (%.2f s)" % screen.zone_resize_seconds)
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.2), "the first zone is painted at once")
	screen.zone_resize_seconds = 0.4
	screen.set_zone(0.17)
	_check(is_equal_approx(_width(screen.get_zone()), 0.17), "the received width is accepted at once")
	_check(bar.get_zone_text() == "Zona de acierto: 17 %", "the label reads the new width at once, got '%s'" % bar.get_zone_text())
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.2) and bar.is_zone_animating(), "the painted width starts from the old one")
	await create_timer(0.15).timeout
	var mid: Vector2 = bar.get_painted_zone()
	_check(_width(mid) < 0.2 - 0.001 and _width(mid) > 0.17 + 0.001, "half way the painted width is between 20 and 17 %%, got %.4f" % _width(mid))
	_check(is_equal_approx((mid.x + mid.y) * 0.5, 0.5), "the zone shrinks around its place, center %.4f" % ((mid.x + mid.y) * 0.5))
	await create_timer(0.4).timeout
	var track: Rect2 = bar.get_track_rect()
	_check(not bar.is_zone_animating(), "the resize ends")
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.17), "the painted width ends on the received one, got %.4f" % _width(bar.get_painted_zone()))
	_check(absf(bar.get_zone_rect().size.x / track.size.x - 0.17) < 0.001, "the rectangle ends on 17 %% of the bar")
	_check(is_equal_approx(bar.get_zone_rect().get_center().x, track.get_center().x), "the rectangle keeps its place")
	# Wider after a miss.
	screen.set_zone(0.204)
	_check(bar.get_zone_text() == "Zona de acierto: 20 %", "a wider zone is read in the label")
	await create_timer(0.5).timeout
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.204), "grows to the received width")
	# Several widths in a row: the last one wins, from wherever the slide was.
	screen.set_zone(0.3)
	await create_timer(0.1).timeout
	screen.set_zone(0.1)
	await create_timer(0.5).timeout
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.1), "the last width wins, got %.4f" % _width(bar.get_painted_zone()))
	# Near the end of the bar the zone is still cut, never moved.
	screen.set_zone_center(0.95)
	screen.set_zone(0.2)
	await create_timer(0.5).timeout
	_check(bar.get_painted_zone().is_equal_approx(Vector2(0.85, 1.0)), "cut at the end after a resize, got %s" % bar.get_painted_zone())
	# No zone (0) and the first zone are not animated.
	screen.set_zone(0.0)
	_check(bar.get_zone_rect().size.x <= 0.0 and not bar.is_zone_animating(), "no zone is shown at once")
	screen.set_zone(0.2)
	_check(bar.get_painted_zone().is_equal_approx(Vector2(0.85, 1.0)) and not bar.is_zone_animating(), "a zone after none appears at once")
	# The slide is display only: it touches neither the session nor the indicator.
	var at: float = bar.get_indicator_position()
	screen.set_zone(0.12)
	_check(screen.is_session_running() and is_equal_approx(bar.get_indicator_position(), at), "resizing keeps the session and the indicator")
	screen.free()


func _test_zone_resize_reduce_motion() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	screen.reduce_motion = true
	screen.set_zone(0.17)
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.17) and not bar.is_zone_animating(), "reduced motion: the width jumps")
	screen.reduce_motion = false
	screen.zone_resize_seconds = 0.0
	screen.set_zone(0.3)
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.3), "0 s: the width jumps")
	screen.zone_resize_seconds = 0.4
	screen.hide()
	screen.set_zone(0.25)
	_check(is_equal_approx(_width(bar.get_painted_zone()), 0.25), "hidden: the width jumps, nobody sees the slide")
	screen.free()


## Elucubration paints the whole bar as valid, with its own color and label. The
## result is still decided by R2: Enter keeps emitting the position.
func _test_elucubration() -> void:
	var early: Control = ScreenScene.instantiate()
	early.set_elucubration_active(true)
	root.add_child(early)
	await process_frame
	_check(early.is_elucubration_active() and early.get_node("%TimingBar").is_elucubration(), "elucubration kept before ready")
	early.free()

	var screen: Control = await _session()
	screen.size = SCREEN
	await process_frame
	var bar: Control = screen.get_node("%TimingBar")
	var hint: Label = screen.get_node("%HintLabel")
	var normal_hint: String = hint.text
	var received: Vector2 = screen.get_zone()
	var attempts: Array[float] = _record(screen)
	_check(not screen.is_elucubration_active(), "no elucubration by default")
	screen.set_elucubration_active(true)
	# The zone swells into the rumination bar instead of switching at once.
	await create_timer(TimingBarScript.TRANSFORM_SECONDS * 0.4).timeout
	var blend: float = bar.get_elucubration_blend()
	var growing: ColorRect = bar.get_liquid()
	_check(blend > 0.0 and blend < 1.0, "the bar is mid-transform after a moment (blend %.2f)" % blend)
	_check(growing.size.x > 0.0 and growing.size.x < bar.get_track_rect().size.x, "the liquid is still growing out of the zone")
	await _transform_settled()
	_check(is_equal_approx(bar.get_elucubration_blend(), 1.0), "the transform ends on the rumination bar")
	_check(is_equal_approx(bar.get_liquid().value, 1.0), "the liquid is full, like the HUD bar")
	var track: Rect2 = bar.get_track_rect()
	_check(bar.get_zone_rect().is_equal_approx(track), "elucubration: the whole bar is the zone, got %s of %s" % [bar.get_zone_rect(), track])
	_check(bar.get_painted_zone().is_equal_approx(Vector2(0.0, 1.0)), "elucubration: painted 0-1")
	_check(bar.get_zone_color() == Palette.RUMINATION, "elucubration: the color of the HUD bar (Palette.RUMINATION)")
	_check(bar.get_zone_text() == "Elucubración: toda la barra vale", "elucubration is named, not only colored: '%s'" % bar.get_zone_text())
	_check(hint.text != normal_hint and hint.text.contains("toda la barra"), "the hint says that the whole bar counts: '%s'" % hint.text)
	_check(screen.get_zone().is_equal_approx(received), "the received zone is kept for later")
	var liquid: ColorRect = bar.get_liquid()
	_check(liquid.visible and Rect2(liquid.position, liquid.size).encloses(track), "the rumination liquid covers the whole bar")
	# Outside the received zone Enter still only emits the position.
	bar.advance(0.1)
	_press(KEY_ENTER)
	_check(attempts.size() == 1 and is_equal_approx(attempts[0], 0.05), "Enter emits the position, got %s" % [attempts])
	_check(screen.get_feedback() == &"pending", "the screen does not decide the hit, R2 does")
	var flash_before: float = bar.get_hit_flash()
	screen.show_attempt_result(false)
	_check(screen.get_feedback() == &"miss", "and paints what R2 answers")
	_check(bar.get_hit_flash() <= flash_before, "a miss does not flash the bar")
	# The liquid waves like the HUD bar, and a hit flashes white and fades.
	var liquid_material: ShaderMaterial = liquid.material
	var wave: float = liquid_material.get_shader_parameter(&"liquid_time")
	await process_frame
	await process_frame
	_check(liquid.motion and liquid_material.get_shader_parameter(&"liquid_time") > wave, "elucubration: the liquid surface moves")
	_press(KEY_ENTER)
	screen.show_attempt_result(true)
	_check(is_equal_approx(bar.get_hit_flash(), 1.0), "an elucubration hit flashes the bar")
	bar.advance(0.4)
	_check(bar.get_hit_flash() == 0.0, "the flash fades within a moment")
	screen.reduce_motion = true
	_press(KEY_ENTER)
	screen.show_attempt_result(true)
	var progress_liquid: ColorRect = screen.get_node("%ProgressBar").get_child(0, true)
	_check(not liquid.motion and not progress_liquid.motion and bar.get_hit_flash() == 0.0, "reduce motion: still liquids and no flash")
	screen.reduce_motion = false
	attempts.clear()
	# The received width keeps arriving and is used when it ends.
	screen.set_zone(0.15)
	_check(bar.get_painted_zone().is_equal_approx(Vector2(0.0, 1.0)), "a new width does not cut the elucubration")
	screen.set_tool_level(3)
	_check(bar.is_elucubration() and bar.get_zone_color() == Palette.RUMINATION, "a tool change keeps the elucubration")
	screen.set_elucubration_active(false)
	_check(not bar.is_elucubration() and is_equal_approx(_width(bar.get_painted_zone()), 0.15), "off: back to the received zone, got %s" % bar.get_painted_zone())
	_check(bar.get_zone_text() == "Zona de acierto: 15 %" and hint.text == normal_hint, "off: the normal texts are back")
	_check(bar.get_zone_color() == Palette.BUTTON, "off: the green of the zone is back")
	await _transform_settled()
	_check(bar.get_elucubration_blend() == 0.0 and not bar.get_liquid().visible, "off: the liquid shrinks back into the zone and hides")
	screen.free()


## Elucubration reads well at the four levels: figures printed like _test_contrast.
func _test_elucubration_styles() -> void:
	var screen: Control = await _session()
	screen.size = SCREEN
	await process_frame
	var bar: Control = screen.get_node("%TimingBar")
	screen.set_elucubration_active(true)
	var e: Dictionary = ToolStyles.TIMING_ELUCUBRATION
	_check(e[&"zone"] == Palette.RUMINATION, "the elucubration color is the one of the theme palette")
	for level in 4:
		screen.set_tool_level(level)
		var name: String = LEVEL_NAMES[level]
		var s: Dictionary = bar.get_style()
		var outline: Color = bar.get_outline_color()
		var dock: StyleBoxFlat = screen.get_node("%Dock").get_theme_stylebox(&"panel")
		_check(bar.is_elucubration() and bar.get_zone_rect().is_equal_approx(bar.get_track_rect()), "%s: whole bar valid" % name)
		var figures: Dictionary = {
			"elucubración/dock": [_contrast(e[&"zone"], dock.bg_color), 3.0],
			"cursor/elucubración (con contorno)": [maxf(_contrast(s[&"indicator"], e[&"zone"]), _contrast(outline, e[&"zone"])), 4.5],
			"contorno/cursor": [_contrast(outline, s[&"indicator"]), 4.5],
			"cursor gastado/contorno": [_contrast(s[&"indicator_spent"], outline), 3.0],
			"texto de elucubración/dock": [_contrast(e[&"label"], dock.bg_color), 4.5],
		}
		var line: PackedStringArray = []
		for key: String in figures:
			var pair: Array = figures[key]
			line.append("%s %.1f" % [key, pair[0]])
			_check(pair[0] >= pair[1], "%s: %s %.2f < %.1f" % [name, key, pair[0], pair[1]])
		print("contraste elucubración %s: %s" % [name, ", ".join(line)])
	screen.free()


## The playground stands in for R2: hits narrow the zone, misses widen it and a
## wider zone gives less work. Every factor is a PROVISIONAL export of the stub.
func _test_playground_zone_rule() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var screen: Control = playground.get_node("%ComputerScreen")
	var stub: Node = playground.get_node("%VibecodingStub")
	var bar: Control = screen.get_node("%TimingBar")
	screen.set_process(false)
	screen.reduce_motion = true
	_check(is_equal_approx(stub.zone_width, 0.2), "the stub starts at 20 % (GDD p. 17)")
	_check(stub.zone_hit_factor < 1.0 and stub.zone_miss_factor > 1.0, "hit narrows, miss widens")
	stub.work_required = 1000.0  # Long enough not to finish during the test.
	var center: Vector2 = screen.get_zone()
	var middle: float = (center.x + center.y) * 0.5
	# Indicator on the center of the zone: hit.
	bar.advance(middle * 2.0)
	_press(KEY_ENTER)
	_check(is_equal_approx(stub.zone_width, 0.2 * stub.zone_hit_factor), "a hit narrows the zone, got %.4f" % stub.zone_width)
	_check(is_equal_approx(_width(screen.get_zone()), stub.zone_width), "the screen receives the new width")
	_check(is_equal_approx((screen.get_zone().x + screen.get_zone().y) * 0.5, middle), "the zone keeps its place")
	_check(is_equal_approx((playground.get_node("%ZoneWidth") as HSlider).value, stub.zone_width), "the slider follows the zone")
	var log_text: String = playground.get_node("%IntentLog").text
	_check(log_text.contains("zona 20 % → 17 %"), "the log shows the width change: %s" % log_text)
	# Many hits: never under the minimum.
	for i in 30:
		stub.attempt(middle)
	_check(is_equal_approx(stub.zone_width, stub.zone_min), "hits stop at the minimum %.2f, got %.4f" % [stub.zone_min, stub.zone_width])
	var work_narrow: float = _work_of(stub, middle)
	# Misses widen it up to the maximum, and then a hit gives less work.
	for i in 30:
		stub.attempt(0.0 if middle > 0.5 else 1.0)
	_check(is_equal_approx(stub.zone_width, stub.zone_max), "misses stop at the maximum %.2f, got %.4f" % [stub.zone_max, stub.zone_width])
	_check(is_equal_approx(_width(screen.get_zone()), stub.zone_max), "the screen shows the widest zone")
	var work_wide: float = _work_of(stub, middle)
	_check(work_wide > 0.0 and work_wide < work_narrow, "a wide zone gives less work: %.3f < %.3f" % [work_wide, work_narrow])
	playground.free()


func _test_playground_elucubration() -> void:
	var playground: Control = PlaygroundScene.instantiate()
	root.add_child(playground)
	await process_frame
	var screen: Control = playground.get_node("%ComputerScreen")
	var stub: Node = playground.get_node("%VibecodingStub")
	var bar: Control = screen.get_node("%TimingBar")
	var toggle: CheckButton = playground.get_node("%Elucubration")
	screen.set_process(false)
	toggle.button_pressed = true
	_check(screen.is_elucubration_active() and stub.elucubration_active, "the switch turns elucubration on in the screen and the stub")
	var results: Array[bool] = []
	stub.attempt_resolved.connect(func(hit: bool, _work: float) -> void: results.append(hit))
	bar.advance(0.04)
	_press(KEY_ENTER)
	_check(results == [true], "the stub counts a press at the left end as a hit: %s" % [results])
	_check(screen.get_feedback() == &"hit", "the screen paints the hit of the stub")
	toggle.button_pressed = false
	_check(not screen.is_elucubration_active() and not stub.elucubration_active, "the switch turns it off")
	playground.free()


# --- Helpers -----------------------------------------------------------------

func _width(zone: Vector2) -> float:
	return zone.y - zone.x


## Work one hit gives with the current width of the stub.
func _work_of(stub: Node, _at: float) -> float:
	return stub.get_work_per_hit()


func _average(colors: Array) -> Color:
	var sum := Color(0, 0, 0, 0)
	for color: Color in colors:
		sum += color
	return sum / float(maxi(colors.size(), 1))


## Largest luminance difference between the stops of a gradient.
func _spread(colors: Array) -> float:
	var low: float = INF
	var high: float = -INF
	for color: Color in colors:
		low = minf(low, _luminance(color))
		high = maxf(high, _luminance(color))
	return high - low


func _saturation(colors: Array) -> float:
	var sum: float = 0.0
	for color: Color in colors:
		sum += color.s
	return sum / float(maxi(colors.size(), 1))


## [param top] (maybe translucent) composed over the opaque [param bottom].
func _over(top: Color, bottom: Color) -> Color:
	return Color(bottom.lerp(Color(top, 1.0), top.a), 1.0)


func _worst(table: Dictionary, key: String, value: float) -> void:
	table[key] = minf(table.get(key, INF), value)

func _make() -> Control:
	var screen: Control = ScreenScene.instantiate()
	screen.progress_duration = 0.0
	screen.set_process(false)  # The test owns the clock.
	return screen


## Psychosis decoy (19_state_modifiers.md): painted beside the zone, flickering,
## steady with reduce motion and removed with width 0. R2 judges it as a miss.
func _test_decoy_zone() -> void:
	var screen: Control = await _session()
	var bar: Control = screen.get_node("%TimingBar")
	_check(_width(screen.get_decoy_zone()) == 0.0, "no decoy before R2 sends one")
	screen.set_decoy_zone(0.0, NAN)
	_check(_width(screen.get_decoy_zone()) == 0.0, "width 0 with a NaN centre clears the decoy quietly")
	screen.set_decoy_zone(0.2, 0.15)
	var decoy: Vector2 = screen.get_decoy_zone()
	_check(is_equal_approx(decoy.x, 0.05) and is_equal_approx(decoy.y, 0.25), "the decoy is painted where R2 put it")
	_check(screen.get_zone().is_equal_approx(Vector2(0.4, 0.6)), "the decoy leaves the real zone alone")
	var strengths: Dictionary = {}
	for step in 60:
		bar.advance(0.05)
		strengths[bar.get_decoy_alpha()] = true
	_check(strengths.has(TimingBarScript.DECOY_ALPHA_HIGH) and strengths.has(TimingBarScript.DECOY_ALPHA_LOW), "the decoy flickers between two strengths")
	_check(bar.get_zone_text() == "Zona de acierto: 20 %", "only the real zone is named")
	screen.reduce_motion = true
	var steady: float = bar.get_decoy_alpha()
	bar.advance(0.37)
	_check(is_equal_approx(steady, TimingBarScript.DECOY_STEADY_ALPHA) and is_equal_approx(bar.get_decoy_alpha(), steady), "reduced motion toggled live: the decoy already on the bar stays steady")
	screen.reduce_motion = false
	strengths.clear()
	for step in 60:
		bar.advance(0.05)
		strengths[bar.get_decoy_alpha()] = true
	_check(strengths.size() > 1, "turning reduced motion off live brings the flicker back")
	screen.reduce_motion = true
	screen.set_decoy_zone(NAN, 0.5)
	_check(_width(screen.get_decoy_zone()) > 0.0, "a NaN width is ignored")
	screen.set_decoy_zone(0.0, 0.5)
	_check(_width(screen.get_decoy_zone()) == 0.0, "width 0 removes the decoy")
	screen.free()


## T-227: unchanged set_elucubration_active / set_tool_level calls are no-ops and
## gradient background textures are cached per tool level.
func _test_idempotent_setters() -> void:
	var screen: Control = await _session()
	screen.size = SCREEN
	await process_frame
	_check(
		screen._progress_look_tween == null or not screen._progress_look_tween.is_running(),
		"ready with default elucubration=false runs no progress-look tween",
	)
	screen.set_elucubration_active(false)
	_check(
		screen._progress_look_tween == null or not screen._progress_look_tween.is_running(),
		"repeating elucubration=false creates no tween",
	)
	screen.set_elucubration_active(true)
	var first_tween: Tween = screen._progress_look_tween
	_check(first_tween != null and first_tween.is_running(), "enabling elucubration starts a tween")
	screen.set_elucubration_active(true)
	_check(screen._progress_look_tween == first_tween, "repeating elucubration=true does not restart the tween")
	await _transform_settled()
	screen.set_elucubration_active(true)
	_check(
		screen._progress_look_tween == null or not screen._progress_look_tween.is_running(),
		"repeating elucubration=true after settle starts no new tween",
	)

	var dock: Control = screen.get_node("%Dock")
	var app: Control = screen.get_node("%ControlTowerApp")
	screen.set_tool_level(2)
	var dock_box: StyleBox = dock.get_theme_stylebox(&"panel")
	var app_box: StyleBox = app.get_theme_stylebox(&"panel")
	var grad_tex: Texture2D = (app_box as StyleBoxTexture).texture
	screen.set_tool_level(2)
	_check(dock.get_theme_stylebox(&"panel") == dock_box, "repeating set_tool_level(2) keeps the dock stylebox")
	_check(app.get_theme_stylebox(&"panel") == app_box, "repeating set_tool_level(2) keeps the dashboard stylebox")
	screen.set_tool_level(3)
	screen.set_tool_level(2)
	var reused_tex: Texture2D = (app.get_theme_stylebox(&"panel") as StyleBoxTexture).texture
	_check(reused_tex == grad_tex, "switching away and back to level 2 reuses the cached gradient texture")
	screen.free()


## T-524 (VIB-001): when more than one workable project exists, the screen lists
## them and emits project_selected without mutating state by itself.
func _test_project_choice() -> void:
	var early: Control = _make()
	var choices: Array[Dictionary] = [
		{"id": &"p1", "client": "Chispazo", "title": "Portal ventas", "deadline": "Día 4", "progress": 0.25, "late": false},
		{"id": &"p2", "client": "Ntronix", "title": "Panel stock", "deadline": "Día 2", "progress": 0.6, "late": true},
	]
	early.set_project_choices(choices)
	root.add_child(early)
	await process_frame
	_check(early.is_project_picker_visible(), "two projects set before ready show the picker")
	_check(early.get_project_choices().size() == 2, "both project choices are retained before ready")
	early.free()

	var screen: Control = _make()
	root.add_child(screen)
	await process_frame
	screen.size = SCREEN
	_check(not screen.is_project_picker_visible(), "empty project list hides the picker")
	screen.set_project_choices([choices[0]])
	_check(not screen.is_project_picker_visible(), "a single project hides the picker")

	screen.set_project_choices(choices)
	await process_frame
	_check(screen.is_project_picker_visible(), "two projects show the picker")
	var list: Node = screen.get_node("%ProjectList")
	var buttons: Array[Button] = []
	for child: Node in list.get_children():
		if child is Button:
			buttons.append(child as Button)
	_check(buttons.size() == 2, "picker renders one button per project, got %d" % buttons.size())
	if buttons.size() == 2:
		_check(buttons[0].text.contains("Chispazo") and buttons[0].text.contains("Portal ventas"), "first button names the first project")
		_check(buttons[1].text.contains("Ntronix") and buttons[1].text.contains("Panel stock") and buttons[1].text.contains("Atrasado"), "second button names the late project")
		# T-524 review: the first version used FOCUS_NONE, which left keyboard and gamepad players stuck.
		_check(buttons[0].focus_mode == Control.FOCUS_ALL and buttons[1].focus_mode == Control.FOCUS_ALL, "picker buttons are focusable")
		_check(buttons[0].has_focus(), "the first picker row holds the focus when the picker shows")
		var action_pick: Array[StringName] = []
		screen.project_selected.connect(func(id: StringName) -> void: action_pick.append(id))
		_press_action(&"ui_down")
		await process_frame
		_check(buttons[1].has_focus(), "ui_down moves the focus to the next row")
		_press_action(&"ui_accept")
		await process_frame
		_check(action_pick == [&"p2"], "ui_accept on the focused row emits its id, got %s" % [action_pick])
		screen.set_project_choices(choices)
		await process_frame
		var same_buttons: Array[Button] = []
		for child: Node in list.get_children():
			if child is Button:
				same_buttons.append(child as Button)
		_check(same_buttons == buttons, "an unchanged project list keeps its rows (no churn on clock ticks)")
		var changed: Array[Dictionary] = [choices[0].duplicate(), choices[1].duplicate()]
		changed[0]["progress"] = 0.5
		screen.set_project_choices(changed)
		await process_frame
		var refreshed: Array[Button] = []
		for child: Node in list.get_children():
			if child is Button:
				refreshed.append(child as Button)
		_check(refreshed.size() == 2 and refreshed[1].has_focus(), "a refreshed list keeps the focused project focused")
	var off: Array = _off_palette(screen.get_node("%Monitor"))
	_check(off.is_empty(), "picker uses only palette colors, off: %s" % [off])
	var monitor_rect: Rect2 = screen.get_node("%Monitor").get_global_rect()
	_check(monitor_rect.grow(0.5).encloses(screen.get_node("%ProjectPicker").get_global_rect()), "picker sits inside the monitor")

	var picked: Array[StringName] = []
	screen.project_selected.connect(func(id: StringName) -> void: picked.append(id))
	buttons.clear()
	for child: Node in list.get_children():
		if child is Button:
			buttons.append(child as Button)
	if buttons.size() == 2:
		buttons[1].pressed.emit()
	_check(picked == [&"p2"], "clicking the second project emits its id, got %s" % [picked])
	_check(screen.get_contract_id() == &"" and not screen.is_session_running(), "picking is an intent: screen changes no contract or session")

	screen.set_contract(&"p2", "Ntronix", "Panel stock", "Día 2")
	screen.set_zone(0.2)
	screen.set_session_active(true)
	_check(not screen.is_project_picker_visible(), "setting the chosen contract hides the picker")
	_check(screen.is_session_running() and screen.get_contract_id() == &"p2", "session runs on the selected project")
	screen.clear_contract()
	_check(screen.get_project_choices().is_empty() and not screen.is_project_picker_visible(), "clearing the contract clears stale choices")
	screen.free()


func _press_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event)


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
	screen.attempt_requested.connect(func(p: float, c: int) -> void:
		attempts.append(p)
		_crossings.append(c))
	return attempts


func _press(key: Key, echo: bool = false, alt: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	event.alt_pressed = alt
	root.push_input(event)


func _click(button: MouseButton) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = Vector2(2, 2)
	root.push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)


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
