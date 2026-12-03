extends SceneTree
## Headless tests for "El Aserrador" (#24).
## Contract: docs/contracts/presentation_sawing.md (#23, proposed).
## Run: godot --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd

const GAME_PATH := "res://game/presentation/sawing/sawing_minigame.tscn"
const PLAYGROUND_PATH := "res://game/presentation/sawing/sawing_playground.tscn"
const LINES: Array[Dictionary] = [
	{"speaker": "Accionista", "text": "Todo se guarda en la", "word": "nube"},
	{"speaker": "Accionista", "text": "Y luego hacemos un...", "word": "Deploy", "blurt": "¿Arepa?"},
	{"speaker": "", "text": "", "word": "API"},
]

var _failures: int = 0
var _words: Array = []
var _finished: Array = []
var _cancelled: Array = []


func _initialize() -> void:
	await _test_idle_and_layout()
	await _test_all_hits()
	await _test_misses()
	await _test_deadline_and_determinism()
	await _test_letters_are_erased()
	await _test_normalize_and_input()
	await _test_cancel_and_invalid()
	await _test_pacing_defaults()
	await _test_playground()
	if _failures == 0:
		print("test_sawing_minigame: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_idle_and_layout() -> void:
	var game: Control = _spawn()
	await _frames(2)
	_check(not game.is_running() and game.get_phase_name() == "idle", "opens idle, waiting for a meeting")
	var screen: Vector2 = root.get_visible_rect().size   # headless ignores root.size
	var strip: Control = game.get_node("Strip")
	_check(absf(strip.size.y - screen.y * 0.267) < 1.0 and is_equal_approx(strip.size.x, screen.x), "strip is the full-width bottom 26.7 % of the screen (mockup)")
	_check(absf(strip.global_position.y + strip.size.y - screen.y) < 1.0, "strip is anchored to the bottom")
	_check(game.mouse_filter == Control.MOUSE_FILTER_IGNORE and strip.mouse_filter == Control.MOUSE_FILTER_STOP, "only the strip blocks the mouse; the 3D view stays usable")
	_check(strip.scene_file_path == "res://game/presentation/sawing/sawing_strip.tscn", "the strip is the pixel-art view of the mockup (#107)")
	var viewport: SubViewport = strip.get_node("PixelViewport")
	_check(viewport.size == Vector2i(480, 72), "pixel art drawn at 480x72")
	_check(strip.get_title() == "El Aserrador", "the strip says «Minijuego: El Aserrador»")
	_check(not strip.read_keyboard and not strip.cancel_with_escape, "the strip's arrows and Esc are off; this script reads the typing")
	game.type_letter("n")
	_check(game.get_typed_count() == 0, "typing is ignored while idle")
	game.cancel_meeting()
	_check(_cancelled.is_empty(), "cancel_meeting while idle emits nothing")
	game.free()


func _test_all_hits() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"m1", &"project_meeting", LINES, 2.0, 0.5)
	_check(game.get_phase_name() == "typing" and game.get_line_index() == 0, "with no pacing the first letter is up at once")
	_check(game.get_wood_text() == "Maderas: 0/3", "counter shows Maderas: 0/3")
	_check(game.find_child("InterruptHint", true, false).visible and game.find_child("SpeechBubble", true, false).visible, "speech bubble and the interrupt hint with the timer are shown")
	_check(game.find_child("ThoughtBubble", true, false) == null, "no single thought bubble with the whole word")
	_check(game.get_shown_letters() == "N", "only the first letter is shown at first")
	_check(_sentence(game) == "Todo se guarda en la…", "the sentence ends in … without the missing word")
	_check(is_equal_approx(game.get_word_seconds(), 4.0), "time per word = base + per letter x letters (2 + 0.5 x 4)")
	_type(game, "nub")
	_check(game.get_typed_count() == 3 and is_equal_approx(_bar(game), 0.75), "each correct letter advances the cut bar")
	_check(is_equal_approx(game.get_node("Strip").get_progress(), 0.75), "the strip's bar shows the typed part of the word")
	_check(game.get_shown_letters() == "NUBE", "each typed letter reveals the next one")
	_check_spots(game, 4)
	var first_spots: Array[Vector2] = game.get_letter_spots()
	_type(game, "e")
	_check(game.get_letter_spots() == first_spots, "the letters do not move during the reaction")
	_check(_words == [[&"m1", 0, true]], "typing the whole word is a hit")
	_check(game.get_reaction_text() == "¡Nube!", "the player interrupts with the word")
	_check(game.get_wood_text() == "Maderas: 1/3", "a hit cuts one wood")
	_check(game.get_node("Strip").get_visible_loose_logs() == 1, "the cut wood appears next to the pile")
	game.advance(0.0)
	_check(_sentence(game) == "Y luego hacemos un…", "a trailing ... in the text is replaced by a single …")
	_check(game.get_shown_letters() == "D", "the next line starts again with one letter")

	_type(game, "DEPLOY")
	game.advance(0.0)
	_type(game, "api")
	game.advance(0.0)
	_check(_finished == [[&"m1", 3, 0]], "three hits: meeting_finished(id, 3, 0)")
	_check(not game.is_running(), "meeting ends after the summary")
	game.free()


func _test_misses() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"m2", &"daily", LINES, 2.0, 0.5)
	_type(game, "nx")
	_check(_words == [[&"m2", 0, false]], "a wrong letter is an immediate miss")
	_check(game.get_shown_letters() == "NU", "on a miss the letter that was expected stays shown (marked wrong)")
	_check(game.get_reaction_text() != "¡Nube!" and not game.get_reaction_text().is_empty(), "the player blurts an unrelated word")
	_type(game, "e")
	_check(_words.size() == 1, "letters during the reaction do not count")
	game.advance(0.0)
	_type(game, "q")
	_check(game.get_reaction_text() == "¿Arepa?", "the line's own blurt is used when given")
	game.advance(0.0)
	game.advance(10.0)
	_check(_words.back() == [&"m2", 2, false], "letting the time run out is a miss")
	_check(_finished == [[&"m2", 0, 3]], "meeting_finished counts the misses")
	game.free()


func _test_deadline_and_determinism() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var one: Array[Dictionary] = [{"speaker": "A", "text": "B", "word": "deploy"}]
	game.start_meeting(&"d1", &"project_meeting", one, 1.0, 0.0)
	game.advance(0.6)
	_type(game, "dep")
	game.advance(0.5)   # crosses the 1.0 s deadline
	_type(game, "loy")
	_check(_words == [[&"d1", 0, false]], "letters after the deadline do not count")

	# Same inputs at the same moments, different frame partitions -> same result.
	var results: Array = []
	for steps in [[1.0], [0.25, 0.25, 0.25, 0.25], [0.01]]:
		var g: Control = _spawn()
		await _frames(1)
		g.intro_seconds = 0.5
		g.speak_seconds = 0.5
		g.start_meeting(&"same", &"project_meeting", one, 1.0, 0.0)
		var elapsed: float = 0.0
		while elapsed < 1.6 - 0.0001:   # intro 0.5 + speak 0.5 + 0.6 into typing
			var dt: float = steps[0] if steps.size() == 1 else steps[int(elapsed * 4.0) % steps.size()]
			dt = minf(dt, 1.6 - elapsed)
			g.advance(dt)
			elapsed += dt
		_type(g, "deplo")
		g.advance(0.5)   # past the deadline (1.0 s of typing)
		_type(g, "y")
		results.append([g.get_phase_name(), g.get_hits(), g.get_misses()])
		g.free()
	_check(results[0] == results[1] and results[1] == results[2] and results[0][2] == 1, "frame partitioning never changes the result (%s)" % str(results))
	game.free()


func _test_normalize_and_input() -> void:
	var script: GDScript = load("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	_check(script.normalize("Compilación") == "compilacion" and script.normalize("Back-end 2") == "backend2", "matching ignores case, accents and punctuation")
	_check(script.normalize("Ñandú") == "ñandu", "ñ stays a letter")
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"k1", &"project_meeting", [{"speaker": "A", "text": "B", "word": "Función"}], 5.0, 0.0)
	_type(game, "FUNCI")
	game.type_letter("-")
	game.type_letter(" ")
	_check(game.get_typed_count() == 5 and _words.is_empty(), "keys that are not letters are ignored")
	_check(game.get_shown_letters() == "FUNCIÓ", "letters are shown as written (accent kept), typed plain")
	game.type_letter("ó")
	game.type_letter("n")
	_check(_words == [[&"k1", 0, true]], "accented letters match their plain form")
	game.free()

	var keyed: Control = _spawn()
	await _frames(1)
	keyed.start_meeting(&"k2", &"project_meeting", [{"speaker": "A", "text": "B", "word": "ok"}], 5.0, 0.0)
	for ch in ["o", "k"]:
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = ch.unicode_at(0)
		key.keycode = OS.find_keycode_from_string(ch.to_upper())
		root.push_input(key)
	await _frames(1)
	_check(_words == [[&"k2", 0, true]], "real key events type the letters")
	keyed.free()


func _test_cancel_and_invalid() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"c1", &"project_meeting", LINES, 2.0, 0.5)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await _frames(1)
	_check(_cancelled == [[&"c1", &"player"]], "ui_cancel leaves: meeting_cancelled(id, player)")
	game.start_meeting(&"c2", &"project_meeting", LINES, 2.0, 0.5)
	game.start_meeting(&"c3", &"project_meeting", LINES, 2.0, 0.5)
	_check(_cancelled.back() == [&"c2", &"system"], "starting while running cancels the old meeting with system")
	game.cancel_meeting()
	_check(_cancelled.back() == [&"c3", &"system"] and _finished.is_empty(), "cancel_meeting emits only meeting_cancelled")

	game.start_meeting(&"", &"daily", LINES, 1.0, 1.0)
	_check(not game.is_running(), "empty meeting_id does not start (warning)")
	game.start_meeting(&"x0", &"daily", [], 1.0, 1.0)
	_check(not game.is_running(), "no lines: not started (warning)")
	game.start_meeting(&"x1", &"party", [{"speaker": "A", "text": "B", "word": "!!"}, {"speaker": "A", "text": "B", "word": "git"}], -1.0, -1.0)
	_check(game.is_running() and game.get_wood_text() == "Maderas: 0/1", "a line without letters is skipped; unknown context still runs")
	_check(is_equal_approx(game.get_word_seconds(), 0.5), "negative times clamp, and 0 + 0 gives 0.5 s")
	_check(_speaker(game) == "A", "speaker is shown")
	game.cancel_meeting()
	game.free()


func _test_pacing_defaults() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	_check(game.intro_seconds == 2.0 and game.speak_seconds == 1.2 and game.feedback_seconds == 1.2 and game.summary_seconds == 2.0, "provisional pacing: 2 / 1.2 / 1.2 / 2 s")
	game.start_meeting(&"p1", &"project_meeting", LINES, 2.0, 0.5)
	_check(game.get_phase_name() == "intro" and game.find_child("Banner", true, false).visible, "intro banner first")
	game.advance(2.0)
	_check(game.get_phase_name() == "speak" and not game.find_child("InterruptHint", true, false).visible and game.get_shown_letters().is_empty(), "the sentence appears before any letter")
	_type(game, "nube")
	_check(game.get_typed_count() == 0, "typing during the sentence does not count")
	game.advance(1.2)
	_check(game.get_phase_name() == "typing" and game.get_shown_letters() == "N", "the first letter after the sentence")
	_check(is_equal_approx(game.letter_fade_seconds, 0.3), "provisional letter fade: 0.3 s")
	var token: Control = game.find_child("Letter0", true, false)
	_check(token != null and token.modulate.a < 0.5, "a new letter starts faded out and fades in")
	_type(game, "nube")
	_check(game.get_phase_name() == "feedback" and game.find_child("ReactionBubble", true, false).visible, "reaction bubble after a word")
	game.advance(1.2)
	_check(game.get_phase_name() == "speak" and game.get_line_index() == 1, "next line after the reaction")
	game.cancel_meeting()
	game.free()


func _test_playground() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(2)
	var game: Control = playground.get_node("%SawingMinigame")
	_check(playground.get_node_or_null("Controls/List/SecondsPerLetter") is SpinBox, "playground exposes editable times")
	var words: SpinBox = playground.get_node("Controls/List/Words")
	_check(words.value == 8.0 and words.max_value >= 12.0, "playground picks how many words (8 by default, up to 12)")
	words.value = 10
	playground.get_node("%Start").pressed.emit()
	_check(game.is_running() and game.get_wood_text() == "Maderas: 0/10", "playground starts a meeting with 10 words")
	_check(not (playground.get_node("Controls") as CanvasItem).visible and (playground.get_node("PlayHint") as CanvasItem).visible, "the form hides during the meeting so the whole screen is visible")
	playground.get_node("%Cancel").pressed.emit()
	_check(not game.is_running() and (playground.get_node("%ResultLog") as Label).text.contains("meeting_cancelled"), "playground cancels and logs the signal")
	_check((playground.get_node("Controls") as CanvasItem).visible, "the form comes back after the meeting")
	var script: GDScript = playground.get_script()
	var a: Array = script.pick_lines(script.PROJECT_LINES, 5, 7)
	_check(a.size() == 5 and a == script.pick_lines(script.PROJECT_LINES, 5, 7) and a != script.pick_lines(script.PROJECT_LINES, 5, 8), "lines are shuffled per meeting, reproducibly")
	_check(script.pick_lines(script.DAILY_LINES, 99, 1).size() == script.DAILY_LINES.size(), "asking for more words than the bank gives the whole bank")
	playground.free()


func _test_letters_are_erased() -> void:
	var game: Control = _spawn()
	game.letter_fade_seconds = 0.0
	game.letter_erase_seconds = 0.05
	await _frames(1)
	game.start_meeting(&"e1", &"project_meeting", LINES, 60.0, 0.0)
	_type(game, "n")
	_check(game.get_shown_letters() == "NU", "a typed letter starts fading, it is not cut off")
	await create_timer(0.3).timeout
	_check(game.get_shown_letters() == "U", "a typed letter disappears, the next one stays")
	_type(game, "b")   # wrong: U was expected
	await create_timer(0.3).timeout
	_check(_words == [[&"e1", 0, false]], "the erased letter does not change the rules: wrong letter is a miss")
	game.free()
	var calm: Control = _spawn()
	calm.reduce_motion = true
	await _frames(1)
	calm.start_meeting(&"e2", &"project_meeting", LINES, 60.0, 0.0)
	_type(calm, "nu")
	_check(calm.get_shown_letters() == "B", "with reduce_motion a typed letter disappears at once")
	calm.free()


# --- Helpers ------------------------------------------------------------------

## The letters are scattered: inside the allowed area, above the bubbles, out of the
## HUD corner and apart from each other.
func _check_spots(game: Control, count: int) -> void:
	var spots: Array[Vector2] = game.get_letter_spots()
	var bottom: float = 1.0 - game.strip_height_ratio - 0.22
	var ok: bool = spots.size() == count
	for i in spots.size():
		var p: Vector2 = spots[i]
		ok = ok and p.x >= 0.06 and p.x <= 0.94 and p.y >= 0.07 and p.y <= bottom + 0.0001
		ok = ok and not (p.x < 0.34 and p.y < 0.26)
		for j in i:
			ok = ok and (absf(p.x - spots[j].x) >= 0.09 or absf(p.y - spots[j].y) >= 0.12)
	_check(ok, "letters are scattered over the screen, apart, above the bubbles and out of the HUD corner (%s)" % str(spots))

func _spawn(fast: bool = true) -> Control:
	_words.clear()
	_finished.clear()
	_cancelled.clear()
	var game: Control = (load(GAME_PATH) as PackedScene).instantiate()
	if fast:
		game.intro_seconds = 0.0
		game.speak_seconds = 0.0
		game.feedback_seconds = 0.0
		game.summary_seconds = 0.0
	root.add_child(game)
	game.set_process(false)   # tests drive time with advance()
	game.word_resolved.connect(func(id: StringName, i: int, hit: bool) -> void: _words.append([id, i, hit]))
	game.meeting_finished.connect(func(id: StringName, h: int, m: int) -> void: _finished.append([id, h, m]))
	game.meeting_cancelled.connect(func(id: StringName, reason: StringName) -> void: _cancelled.append([id, reason]))
	return game


func _type(game: Control, text: String) -> void:
	for ch in text:
		game.type_letter(ch)


func _sentence(game: Control) -> String:
	return (game.find_child("SpeechBubble", true, false).get_child(0).get_child(1) as Label).text


func _speaker(game: Control) -> String:
	return (game.find_child("SpeechBubble", true, false).get_child(0).get_child(0) as Label).text


func _bar(game: Control) -> float:
	return game.get_cut_progress()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
