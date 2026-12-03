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
	await _test_gdd_normal_meeting()
	await _test_gdd_recovery_meeting()
	await _test_first_letter_every_phrase()
	await _test_each_letter_evaluated_once()
	await _test_times_are_parameters()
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
	game.start_meeting(&"m1", &"project_meeting", LINES, 3, 4.0)
	_check(game.get_phase_name() == "typing" and game.get_line_index() == 0, "with no pacing the first letter is up at once")
	_check(game.get_wood_text() == "Maderas: 0/3", "counter shows Maderas: 0/3")
	_check(game.find_child("InterruptHint", true, false).visible and game.find_child("SpeechBubble", true, false).visible, "speech bubble and the interrupt hint with the timer are shown")
	_check(game.find_child("ThoughtBubble", true, false) == null, "no single thought bubble with the whole word")
	_check(game.get_shown_letters() == "N", "only the first letter is shown at first")
	_check(_sentence(game) == "Todo se guarda en la…", "the sentence ends in … without the missing word")
	_check(is_equal_approx(game.get_word_seconds(), 4.0) and is_equal_approx(game.get_time_left(), 4.0), "each phrase gets the seconds received, whatever its length")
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
	game.start_meeting(&"m2", &"daily", LINES, 3, 4.0)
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
	game.start_meeting(&"d1", &"project_meeting", one, 1, 1.0)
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
		g.start_meeting(&"same", &"project_meeting", one, 1, 1.0)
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
	game.start_meeting(&"k1", &"project_meeting", [{"speaker": "A", "text": "B", "word": "Función"}], 1, 5.0)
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
	keyed.start_meeting(&"k2", &"project_meeting", [{"speaker": "A", "text": "B", "word": "ok"}], 1, 5.0)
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
	game.start_meeting(&"c1", &"project_meeting", LINES, 3, 4.0)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await _frames(1)
	_check(_cancelled == [[&"c1", &"player"]], "ui_cancel leaves: meeting_cancelled(id, player)")
	game.start_meeting(&"c2", &"project_meeting", LINES, 3, 4.0)
	game.start_meeting(&"c3", &"project_meeting", LINES, 3, 4.0)
	_check(_cancelled.back() == [&"c2", &"system"], "starting while running cancels the old meeting with system")
	game.cancel_meeting()
	_check(_cancelled.back() == [&"c3", &"system"] and _finished.is_empty(), "cancel_meeting emits only meeting_cancelled")

	game.start_meeting(&"", &"daily", LINES, 3, 8.0)
	_check(not game.is_running(), "empty meeting_id does not start (warning)")
	game.start_meeting(&"x0", &"daily", [], 3, 8.0)
	_check(not game.is_running(), "no lines: not started (warning)")
	game.start_meeting(&"x2", &"daily", LINES, 0, 8.0)
	_check(not game.is_running(), "phrase_count < 1: not started (warning)")
	game.start_meeting(&"x3", &"daily", LINES, 3, 0.0)
	_check(not game.is_running(), "seconds_per_phrase <= 0: not started (warning); the view has no fallback time")
	game.start_meeting(&"x1", &"party", [{"speaker": "A", "text": "B", "word": "!!"}, {"speaker": "A", "text": "B", "word": "git"}], 3, 8.0)
	_check(game.is_running() and game.get_wood_text() == "Maderas: 0/1", "a line without letters is skipped; fewer lines than phrases runs what there is (warning); unknown context still runs")
	_check(_speaker(game) == "A", "speaker is shown")
	game.cancel_meeting()
	game.free()


func _test_pacing_defaults() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	_check(game.intro_seconds == 2.0 and game.speak_seconds == 1.2 and game.feedback_seconds == 1.2 and game.summary_seconds == 2.0, "provisional pacing: 2 / 1.2 / 1.2 / 2 s")
	game.start_meeting(&"p1", &"project_meeting", LINES, 3, 4.0)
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


## GDD 1.1.0, Tabla 15 / ASE-015: 3 phrases of 8 s. R1 passes them; the view only counts.
func _test_gdd_normal_meeting() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var bank: Array = LINES.duplicate()
	bank.append({"speaker": "Accionista", "text": "Sobra una", "word": "frase"})
	game.start_meeting(&"n1", &"project_meeting", bank, 3, 8.0)
	_check(game.get_wood_text() == "Maderas: 0/3", "a normal meeting presents 3 phrases (extra lines are not used)")
	var clocks: Array = []
	for i in 3:
		clocks.append(game.get_time_left())
		game.advance(7.99)
		_check(game.get_phase_name() == "typing", "phrase %d still running at 7.99 s" % i)
		game.advance(0.01)
		game.advance(0.0)
	_check(clocks == [8.0, 8.0, 8.0], "each clock starts at 8 s (%s)" % str(clocks))
	_check(_words == [[&"n1", 0, false], [&"n1", 1, false], [&"n1", 2, false]], "each phrase times out at exactly 8 s")
	_check(_finished == [[&"n1", 0, 3]], "3 phrases resolved, then meeting_finished")
	game.free()


## GDD 1.1.0, Tabla 15 / ASE-016: 5 phrases of 5 s.
func _test_gdd_recovery_meeting() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var bank: Array = []
	for w in ["dias", "deploy", "api", "nube", "bug", "merge"]:
		bank.append({"speaker": "Interlocutor comercial", "text": "Frase de", "word": w})
	game.start_meeting(&"r1", &"project_meeting", bank, 5, 5.0)
	_check(game.get_wood_text() == "Maderas: 0/5", "a recovery meeting presents 5 phrases")
	var clocks: Array = []
	for i in 5:
		clocks.append(game.get_time_left())
		if i % 2 == 0:
			_type(game, bank[i]["word"])
		else:
			game.advance(5.0)
		game.advance(0.0)
	_check(clocks == [5.0, 5.0, 5.0, 5.0, 5.0], "each clock starts at 5 s (%s)" % str(clocks))
	_check(_finished == [[&"r1", 3, 2]], "the view reports 3 hits and 2 misses; who wins is not decided here")
	game.free()


## ASE-009: every phrase starts with its first letter on screen.
func _test_first_letter_every_phrase() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	game.start_meeting(&"f1", &"daily", LINES, 3, 8.0)
	game.advance(game.intro_seconds)
	var firsts: String = ""
	for i in 3:
		game.advance(game.speak_seconds)
		firsts += game.get_shown_letters()
		game.advance(8.0)                 # miss by time
		game.advance(game.feedback_seconds)
	_check(firsts == "NDA", "each phrase starts with its first letter revealed (%s)" % firsts)
	game.free()


## ASE-011: one key press is one evaluation; a letter is never evaluated twice.
func _test_each_letter_evaluated_once() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var probe: Node = _key_probe()
	game.start_meeting(&"o1", &"project_meeting", [{"speaker": "A", "text": "B", "word": "nube"}, {"speaker": "A", "text": "B", "word": "api"}], 2, 8.0)
	_press("n")
	_press("n", true)   # echo of the held key: not a new letter
	await _frames(1)
	_check(game.get_typed_count() == 1 and _words.is_empty(), "a held key (echo) is not evaluated again")
	_press("w")
	_press("u")
	await _frames(1)
	_check(_words == [[&"o1", 0, false]] and game.get_typed_count() == 1, "the wrong letter ends the phrase; letters after it are not evaluated")
	_check(probe.get("keys") == 0, "letter keys during the meeting go only to the word (W moves nothing)")
	game.advance(0.0)
	_type(game, "a")
	_type(game, "a")
	_check(_words.back() == [&"o1", 1, false], "a correct letter counts once: repeating it is evaluated as the next letter")
	game.free()
	_press("w")
	await _frames(1)
	_check(probe.get("keys") == 1, "with no meeting the keys reach the game again")
	probe.free()


## The times arrive by parameter: no default, no per-letter formula, no constant.
func _test_times_are_parameters() -> void:
	var script: GDScript = load("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	var defaults: int = -1
	var args: Array = []
	for m in script.get_script_method_list():
		if m["name"] == "start_meeting":
			defaults = (m["default_args"] as Array).size()
			for a in m["args"]:
				args.append(a["name"])
	_check(defaults == 0 and args == ["meeting_id", "context", "lines", "phrase_count", "seconds_per_phrase"], "start_meeting(meeting_id, context, lines, phrase_count, seconds_per_phrase) with no defaults (%s)" % str(args))
	_check(not script.source_code.contains("per_letter") and not script.source_code.contains("0.45"), "no per-letter time formula left in the view")
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"t1", &"daily", LINES, 2, 3.3)
	_check(is_equal_approx(game.get_word_seconds(), 3.3) and game.get_wood_text() == "Maderas: 0/2", "any phrase count and seconds are honoured (2 x 3.3 s)")
	game.free()


func _test_playground() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(2)
	var game: Control = playground.get_node("%SawingMinigame")
	var kind: OptionButton = playground.get_node("Controls/List/MeetingType")
	var phrases: SpinBox = playground.get_node("Controls/List/Phrases")
	var seconds: SpinBox = playground.get_node("Controls/List/SecondsPerPhrase")
	_check(kind.selected == 0 and phrases.value == 3.0 and seconds.value == 8.0, "playground starts as a normal meeting: 3 phrases x 8 s")
	kind.select(1)
	kind.item_selected.emit(1)
	_check(phrases.value == 5.0 and seconds.value == 5.0, "the recovery preset is 5 phrases x 5 s")
	playground.get_node("%Start").pressed.emit()
	_check(game.is_running() and game.get_wood_text() == "Maderas: 0/5" and is_equal_approx(game.get_word_seconds(), 5.0), "playground starts a recovery meeting with 5 phrases of 5 s")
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
	game.start_meeting(&"e1", &"project_meeting", LINES, 3, 60.0)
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
	calm.start_meeting(&"e2", &"project_meeting", LINES, 3, 60.0)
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


## A node that counts the key events nobody handled (stands for the player's WASD/E).
func _key_probe() -> Node:
	var src := GDScript.new()
	src.source_code = "extends Node\nvar keys: int = 0\nfunc _unhandled_input(event: InputEvent) -> void:\n\tif event is InputEventKey and event.pressed:\n\t\tkeys += 1\n"
	src.reload()
	var probe := Node.new()
	probe.set_script(src)
	root.add_child(probe)
	return probe


func _press(ch: String, echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.echo = echo
	key.unicode = ch.unicode_at(0)
	key.keycode = OS.find_keycode_from_string(ch.to_upper())
	root.push_input(key)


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
