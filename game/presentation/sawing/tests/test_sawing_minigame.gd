extends SceneTree
## Headless tests for the sawing minigame core (#24).
## Contract: docs/contracts/presentation_sawing.md (#23, proposed).
## Run: godot --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd

const GAME_PATH := "res://game/presentation/sawing/sawing_minigame.tscn"
const PLAYGROUND_PATH := "res://game/presentation/sawing/sawing_playground.tscn"

var _failures: int = 0
var _finished: Array = []
var _cancelled: Array = []


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	await _test_idle_and_layout()
	await _test_player_wins()
	await _test_opponent_wins_and_tie()
	await _test_head_start_and_cancel()
	await _test_clamping()
	await _test_reproducible()
	await _test_countdown_and_result_delay()
	await _test_playground()
	if _failures == 0:
		print("test_sawing_minigame: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_idle_and_layout() -> void:
	var game: Control = _spawn()
	await _frames(2)
	_check(not game.is_running() and game.get_phase_name() == "idle", "opens idle, waiting for a match")
	var screen: Vector2 = root.get_visible_rect().size  # headless ignores root.size
	_check(is_equal_approx(game.size.y, screen.y * 0.4) and is_equal_approx(game.size.x, screen.x), "strip is the full-width bottom 40 % of the screen")
	_check(is_equal_approx(game.position.y, screen.y * 0.6), "strip is anchored to the bottom")
	var viewport: SubViewport = game.find_child("PixelViewport", true, false)
	var view: TextureRect = game.find_child("PixelView", true, false)
	_check(viewport.size == Vector2i(320, 72), "pixel art renders at 320x72 in a SubViewport")
	_check(view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "pixel view uses Nearest filtering")
	_check(game.get_pixel_scale() == 6 and view.size == Vector2(1920, 432), "pixel art is scaled by a whole factor (x6 at 1080p)")
	game.saw_key(true)
	game.saw_key(false)
	_check(game.get_woods(&"player") == 0.0, "strokes are ignored while idle")
	game.cancel_match()
	_check(_cancelled.is_empty(), "cancel_match while idle emits nothing")
	_cleanup(game)


func _test_player_wins() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_match(&"m1", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	_check(game.is_running() and game.get_phase_name() == "countdown", "start_match begins with the countdown")
	await _frames(2)
	_check(game.get_phase_name() == "running", "race starts after the countdown")
	_check(_counter(game, "player") == "Maderas: 0/5", "counter shows Maderas: 0/5")
	game.saw_key(true)
	game.saw_key(true)
	game.saw_key(true)
	_check(game.get_woods(&"player") == 0.0, "first press grabs the saw; repeating a side does nothing")
	_alternate(game, 8)
	_check(is_equal_approx(game.get_woods(&"player"), 1.0), "8 alternations cut one wood at power 1")
	_check(_counter(game, "player") == "Maderas: 1/5", "counter updates to Maderas: 1/5")
	_alternate(game, 32)
	_check(_finished == [[&"m1", &"player", 5, 0]], "reaching the goal emits match_finished(id, player, 5, 0)")
	_check(not game.is_running(), "match ends after the result")
	_alternate(game, 8)
	_check(_finished.size() == 1, "match_finished is emitted exactly once")
	_cleanup(game)


func _test_opponent_wins_and_tie() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_match(&"m2", &"team_meeting", "Tú", "Empleado", 0.0, 0.0, 1.0, 10.0, 5, 0.0)
	await create_timer(1.2).timeout
	_check(_finished.size() == 1 and _finished[0][0] == &"m2" and _finished[0][1] == &"opponent", "a fast opponent (pace 10) wins")
	_check(_finished[0][3] == 5, "opponent result counts whole woods")

	_finished.clear()
	game.start_match(&"m3", &"client_meeting", "Tú", "Cliente", 2.0, 2.0, 1.0, 0.0, 5, 0.3)
	await create_timer(0.8).timeout
	_check(_finished == [[&"m3", &"tie", 2, 2]], "equal whole woods at the time limit is a tie")

	_finished.clear()
	game.start_match(&"m4", &"client_meeting", "Tú", "Cliente", 2.0, 2.0, 1.0, 0.0, 5, 0.3)
	await _frames(2)
	_alternate(game, 4)  # half a wood: partial woods do not break the tie
	await create_timer(0.8).timeout
	_check(_finished.size() == 1 and _finished[0][1] == &"tie", "a partial wood does not break a tie")

	_finished.clear()
	game.start_match(&"m5", &"client_meeting", "Tú", "Cliente", 3.0, 1.0, 1.0, 0.0, 5, 0.3)
	await create_timer(0.8).timeout
	_check(_finished == [[&"m5", &"player", 3, 1]], "more whole woods at the time limit wins")
	_cleanup(game)


func _test_head_start_and_cancel() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_match(&"h1", &"client_meeting", "Tú", "Cliente", 5.0, 0.0, 1.0, 0.0, 5, 0.0)
	await _frames(3)
	_check(_finished == [[&"h1", &"player", 5, 0]], "a head start at the goal ends right after the countdown")

	game.start_match(&"c1", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	await _frames(2)
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	root.push_input(event)
	await _frames(1)
	_check(_cancelled == [[&"c1", &"player"]], "ui_cancel during the race forfeits: match_cancelled(id, player)")

	game.start_match(&"c2", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	game.start_match(&"c3", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	_check(_cancelled.back() == [&"c2", &"system"], "starting while running cancels the old match with system")
	game.cancel_match()
	_check(_cancelled.back() == [&"c3", &"system"] and not game.is_running(), "cancel_match emits match_cancelled(id, system)")
	_check(_finished.size() == 1, "a cancelled match never emits match_finished")

	game.start_match(&"k1", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	await _frames(2)
	var left := InputEventAction.new()
	left.action = &"ui_left"
	left.pressed = true
	var right := InputEventAction.new()
	right.action = &"ui_right"
	right.pressed = true
	for i in 9:
		root.push_input(left if i % 2 == 0 else right)
	await _frames(1)
	_check(is_equal_approx(game.get_woods(&"player"), 1.0), "ui_left / ui_right input events saw too")
	game.cancel_match()
	_cleanup(game)


func _test_clamping() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_match(&"", &"client_meeting", "", "", 0.0, 0.0, 1.0, 0.0, 5, 0.0)
	_check(not game.is_running(), "empty match_id does not start (warning)")
	game.start_match(&"x1", &"party", "", "  ", -3.0, -1.0, 0.0, -2.0, 0, -5.0)
	_check(game.is_running(), "invalid values still start a match")
	_check(game.get_woods(&"player") == 0.0 and game.get_woods(&"opponent") == 0.0, "negative head starts clamp to 0")
	await _frames(2)
	_check(_counter(game, "player") == "Maderas: 0/1", "wood_goal 0 clamps to 1")
	_check((game.find_child("PlayerPanel", true, false).find_child("Name", true, false) as Label).text == "—", "empty labels show —")
	_alternate(game, 81)
	_check(_finished.size() == 1 and _finished[0][1] == &"player", "power 0 clamps to 0.1 (80 strokes for one wood)")
	_cleanup(game)


func _test_reproducible() -> void:
	var results: Array[float] = []
	for run in 2:
		var game: Control = _spawn()
		await _frames(1)
		game.start_match(&"same_seed", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.5, 99, 0.0)
		await _frames(1)
		for i in 180:
			game._process(1.0 / 60.0)  # fixed steps: same inputs -> same result
		results.append(game.get_woods(&"opponent"))
		game.cancel_match()
		_cleanup(game)
	_check(is_equal_approx(results[0], results[1]) and results[0] > 0.0, "same match_id gives the same opponent progress (seeded wobble)")


func _test_countdown_and_result_delay() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	_check(game.countdown_seconds == 3.0 and game.result_seconds == 2.0 and game.strokes_per_wood == 8, "provisional defaults: 3 s countdown, 2 s result, 8 strokes")
	game.countdown_seconds = 0.2
	game.result_seconds = 0.3
	game.start_match(&"d1", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 1, 0.0)
	game.saw_key(true)
	game.saw_key(false)
	_check(game.get_woods(&"player") == 0.0, "strokes during the countdown do not count")
	await create_timer(0.35).timeout
	_check(game.get_phase_name() == "running", "race runs after the countdown")
	_alternate(game, 9)
	_check(game.get_phase_name() == "result" and _finished.is_empty(), "result is shown before the signal")
	_check((game.find_child("Banner", true, false) as Label).text == "¡Ganaste!", "result banner says ¡Ganaste!")
	await create_timer(0.5).timeout
	_check(_finished.size() == 1, "match_finished arrives after the result screen")
	game.start_match(&"d2", &"client_meeting", "Tú", "Cliente", 0.0, 0.0, 1.0, 0.0, 1, 0.0)
	await create_timer(0.35).timeout
	_alternate(game, 9)
	game.cancel_match()
	await create_timer(0.5).timeout
	_check(_finished.size() == 1 and _cancelled.back() == [&"d2", &"system"], "cancelling on the result screen emits only match_cancelled")
	_cleanup(game)


func _test_playground() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(2)
	var game: Control = playground.get_node("%SawingMinigame")
	_check(playground.get_node_or_null("Controls/List/WoodGoal") is SpinBox, "playground exposes editable parameters")
	(playground.get_node("Controls/List/WoodGoal") as SpinBox).value = 3
	playground.get_node("%Start").pressed.emit()
	_check(game.is_running(), "playground starts a match")
	playground.get_node("%Cancel").pressed.emit()
	_check(not game.is_running() and (playground.get_node("%ResultLog") as Label).text.contains("match_cancelled"), "playground cancels and logs the signal")
	playground.free()


# --- Helpers ------------------------------------------------------------------

func _spawn(fast: bool = true) -> Control:
	_finished.clear()
	_cancelled.clear()
	var game: Control = (load(GAME_PATH) as PackedScene).instantiate()
	if fast:
		game.countdown_seconds = 0.0
		game.result_seconds = 0.0
	root.add_child(game)
	game.match_finished.connect(func(id: StringName, w: StringName, p: int, o: int) -> void: _finished.append([id, w, p, o]))
	game.match_cancelled.connect(func(id: StringName, reason: StringName) -> void: _cancelled.append([id, reason]))
	return game


func _alternate(game: Control, strokes: int) -> void:
	# One extra press first so the stroke count is exact (the first press grabs the saw).
	var left: bool = true
	game.saw_key(left)
	for i in strokes:
		left = not left
		game.saw_key(left)


func _counter(game: Control, side: String) -> String:
	return (game.find_child("%sPanel" % side.capitalize(), true, false).find_child("Count", true, false) as Label).text


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _cleanup(game: Control) -> void:
	game.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
