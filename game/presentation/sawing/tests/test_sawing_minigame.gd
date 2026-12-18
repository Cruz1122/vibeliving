extends SceneTree
## Headless tests for "El Aserrador" (#24, #140, #180).
## Contract: docs/contracts/presentation_sawing.md (#23, proposed).
## Run: godot --headless --path . -s res://game/presentation/sawing/tests/test_sawing_minigame.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const GAME_PATH := "res://game/presentation/sawing/sawing_minigame.tscn"
const PLAYGROUND_PATH := "res://game/presentation/sawing/sawing_playground.tscn"
const STUB_PATH := "res://game/presentation/sawing/scripts/sawing_reaction_stub.gd"
## Lowest supported resolution: no requirement fixes it, so 1280x720 is assumed. With
## stretch canvas_items + aspect expand it shows the 1920x1080 layout at 2/3 scale.
const MIN_SCALE := 720.0 / 1080.0
## Smallest readable text on that screen, in physical pixels. # PROVISIONAL (R5)
const MIN_TEXT_PX := 18.0
const LINES: Array[Dictionary] = [
	{"speaker": "Accionista", "text": "Todo se guarda en la", "word": "nube", "blurt": "¡Carpeta local!"},
	{"speaker": "Accionista", "text": "Y luego hacemos un...", "word": "Deploy", "blurt": "¿Trampolín?"},
	{"speaker": "", "text": "", "word": "API"},
]

var _failures: int = 0
var _words: Array = []
var _finished: Array = []
var _cancelled: Array = []


func _initialize() -> void:
	await _test_idle_and_layout()
	await _test_idle_does_not_process()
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
	await _test_screen_elements()
	await _test_readable_at_min_resolution()
	await _test_spoken_lines_have_subtitles()
	await _test_pause_and_reaction_after_each_answer()
	await _test_reaction_stub()
	await _test_view_does_not_decide()
	await _test_playground()
	await _test_no_regional_words()
	await _test_strip_shows_hit_and_miss()
	await _test_strip_reactions_reduce_motion_and_determinism()
	await _test_short_palette()
	await _test_minimal_screen()
	await _test_no_hit_time_bonus()
	await _test_meeting_swallows_all_keys_and_leave_toggle()
	await _test_deterministic_letter_spot_and_blurt_hash()
	await _test_first_time_prompt_timer_and_idle_counter()
	await _test_per_phrase_length_tier_seconds()
	await _test_escape_blocked_by_default_per_ase_002()
	await _test_miss_shows_blurt_and_failure_response()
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
	_check(viewport.size.x == 480 and viewport.size.y >= 72, "pixel art drawn at 480 px wide; the viewport grows to fill the strip (headless root is %s)" % screen)
	_check(strip.get_title() == "El Aserrador", "the strip says «Minijuego: El Aserrador»")
	_check(not strip.read_keyboard and not strip.cancel_with_escape, "the strip's arrows and Esc are off; this script reads the typing")
	game.type_letter("n")
	_check(game.get_typed_count() == 0, "typing is ignored while idle")
	game.cancel_meeting()
	_check(_cancelled.is_empty(), "cancel_meeting while idle emits nothing")
	game.free()


func _test_idle_does_not_process() -> void:
	var game: Control = _spawn()
	await _frames(2)
	var strip: Control = game.get_node("Strip")
	strip.set_progress(0.7)
	game._process(0.016)
	_check(is_equal_approx(strip.get_progress(), 0.7), "an idle minigame leaves the strip alone every frame (A15-005)")
	game.start_meeting(&"idle1", &"project_meeting", LINES, 3, 4.0)
	strip.set_progress(0.7)
	game._process(0.016)
	_check(not is_equal_approx(strip.get_progress(), 0.7), "a running meeting still refreshes the strip every frame")
	game.set_player_can_leave(true)
	game.cancel_meeting()
	strip.set_progress(0.7)
	game._process(0.016)
	_check(is_equal_approx(strip.get_progress(), 0.7), "a cancelled meeting goes back to idle")
	game.free()


func _test_all_hits() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"m1", &"project_meeting", LINES, 3, 4.0)
	_check(game.get_phase_name() == "typing" and game.get_line_index() == 0, "with no pacing the first letter is up at once")
	_check(game.get_wood_text() == "Maderas: 0/3", "counter shows Maderas: 0/3")
	_check(game.find_child("WordTimer", true, false).visible and game.find_child("SpeechBubble", true, false).visible, "the subtitle and its thin time bar are shown")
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
	_check(game.get_reaction_text() == "¿Trampolín?", "the line's own blurt is used when given")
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
	_check(game.is_running() and _cancelled.is_empty(), "ui_cancel is blocked by default (ASE-002 / GDD-D2)")
	game.set_player_can_leave(true)
	root.push_input(esc)
	await _frames(1)
	_check(_cancelled == [[&"c1", &"player"]], "ui_cancel leaves when enabled: meeting_cancelled(id, player)")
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
	_check(game.intro_seconds == 2.0 and game.speak_seconds == 1.2 and game.feedback_seconds == 2.0 and game.summary_seconds == 2.0, "provisional pacing: 2 / 1.2 / 2 / 2 s")
	game.start_meeting(&"p1", &"project_meeting", LINES, 3, 4.0)
	_check(game.get_phase_name() == "intro" and not game.find_child("Banner", true, false).visible, "intro pause first, without a banner (minimal screen)")
	game.advance(2.0)
	_check(game.get_phase_name() == "speak" and not game.find_child("WordTimer", true, false).visible and game.get_shown_letters().is_empty(), "the sentence appears before any letter (no time bar yet)")
	_type(game, "nube")
	_check(game.get_typed_count() == 0, "typing during the sentence does not count")
	game.advance(1.2)
	_check(game.get_phase_name() == "typing" and game.get_shown_letters() == "N", "the first letter after the sentence")
	_check(is_equal_approx(game.letter_fade_seconds, 0.3), "provisional letter fade: 0.3 s")
	var token: Control = game.find_child("Letter0", true, false)
	_check(token != null and token.modulate.a < 0.5, "a new letter starts faded out and fades in")
	_type(game, "nube")
	_check(game.get_phase_name() == "feedback" and game.find_child("SpeechBubble", true, false).visible and not game.find_child("WordTimer", true, false).visible, "after a word the subtitle stays and the time bar hides")
	game.advance(2.0)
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


## #180 / ASE-006 with the team decision of 1/12: no boxes; the word's letters are
## scattered one at a time. Minimal screen (user decision of 2/12): the subtitle with
## the unfinished sentence and the typed letters, one thin time bar under it and the
## letters. The interlocutors are the 3D characters; R1 still reads them as data.
func _test_screen_elements() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var lines: Array = [
		{"speaker": "Accionista · Fondo Buitre", "text": "Todo se guarda en la", "word": "nube"},
		{"speaker": "Accionista · Inversiones Horizonte", "text": "Y luego hacemos un", "word": "deploy"},
		{"speaker": "Accionista · Fondo Buitre", "text": "Con nuestra", "word": "API"},
	]
	game.start_meeting(&"s1", &"project_meeting", lines, 3, 8.0)
	_check(game.find_child("SpeechBubble", true, false).visible and _speaker(game) == "Accionista · Fondo Buitre" and _sentence(game) == "Todo se guarda en la…", "subtitle: who speaks and the unfinished sentence")
	_check(game.get_shown_letters() == "N" and game.find_child("Letter0", true, false).visible, "letters: the first one is up, scattered (no boxes, decision of 1/12)")
	_type(game, "nu")
	_check(_sentence(game) == "Todo se guarda en la nu…", "typed letters: they complete the subtitle as they are typed")
	var timer: ProgressBar = game.find_child("WordTimer", true, false)
	_check(timer.visible and is_equal_approx(timer.value, 1.0), "time bar full at the start of the phrase")
	game.advance(3.0)
	_check(is_equal_approx(timer.value, 5.0 / 8.0), "the time bar runs down (5 s of 8 left)")
	await _frames(2)
	var speech: Rect2 = _rect(game.find_child("SpeechBubble", true, false))
	var bar: Rect2 = _rect(timer)
	_check(bar.position.y >= speech.end.y and bar.size.y <= 12.0 and bar.size.x > 0.5 * speech.size.x, "one thin time bar right under the subtitle (%s under %s)" % [bar, speech])
	_check(game.find_child("TimeLeft", true, false) == null, "no seconds counter: the bar alone shows the time")
	_check(game.get_interlocutors() == PackedStringArray(["Accionista · Fondo Buitre", "Accionista · Inversiones Horizonte", "Tú"]), "interlocutors are still read by R1: everyone at the table, once, and the player (%s)" % str(game.get_interlocutors()))
	_check(game.get_active_speaker() == "Accionista · Fondo Buitre", "the speaker of the sentence is the active one (the 3D figure that talks)")
	game.free()


## #180: the elements (subtitle, time bar, letters) fit and read at the lowest
## supported resolution, and the layout holds at 2520x1080 and 1920x1200.
func _test_readable_at_min_resolution() -> void:
	var long_lines: Array = [
		{"speaker": "Accionista · Inversiones Horizonte", "text": "La app tiene que verse bien en el teléfono y en la tableta del gerente, o sea", "word": "responsive"},
		{"speaker": "Accionista · Fondo Buitre", "text": "B", "word": "deploy"},
		{"speaker": "Empleada con café", "text": "C", "word": "microservicios"},
	]
	for host_size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var mounted: Array = _spawn_in(host_size)
		var game: Control = mounted[1]
		await _frames(1)
		game.start_meeting(&"min", &"project_meeting", long_lines, 3, 8.0)
		_type(game, "respon")
		await _frames(2)
		var screen := Rect2(Vector2.ZERO, host_size)
		var strip: Rect2 = _rect(game.get_node("Strip"))
		var parts: Dictionary = {
			"subtitle": game.find_child("SpeechBubble", true, false),
			"time": game.find_child("WordTimer", true, false),
		}
		for i in 7:
			var token: Control = game.find_child("Letter%d" % i, true, false)
			if token:
				parts["letter %d" % i] = token
		var ok: bool = true
		var why: String = ""
		var names: Array = parts.keys()
		for a in names.size():
			var node: Control = parts[names[a]]
			var r: Rect2 = _rect(node)
			if not node.is_visible_in_tree() or not screen.encloses(r) or r.intersects(strip):
				ok = false
				why += " %s off-screen, hidden or over the strip %s;" % [names[a], r]
			for b in a:
				if r.intersects(_rect(parts[names[b]])):
					ok = false
					why += " %s overlaps %s;" % [names[a], names[b]]
		_check(ok, "%s: subtitle, time bar and letters are on screen, apart and off the strip%s" % [host_size, why])
		var smallest: float = 999.0
		for node in game.find_children("*", "Control", true, false):
			if not (node as Control).is_visible_in_tree() or game.get_node("Strip").is_ancestor_of(node):
				continue
			var size: int = 0
			if node is Label:
				size = (node as Label).get_theme_font_size(&"font_size")
			elif node is RichTextLabel:
				size = mini((node as RichTextLabel).get_theme_font_size(&"normal_font_size"), (node as RichTextLabel).get_theme_font_size(&"bold_font_size"))
			if size > 0:
				smallest = minf(smallest, size)
		var strip_font: int = (game.get_node("Strip/Overlay/RightPanel/WoodLabel") as Label).get_theme_font_size(&"font_size")
		_check(smallest * MIN_SCALE >= MIN_TEXT_PX and strip_font * MIN_SCALE >= MIN_TEXT_PX, "%s: every text is at least %d px at 1280x720 (smallest %.1f px, strip %.1f px)" % [host_size, MIN_TEXT_PX, smallest * MIN_SCALE, strip_font * MIN_SCALE])
		var speech: Control = parts["subtitle"]
		_check(_rect(speech).size.y <= 0.25 * host_size.y, "%s: a long sentence wraps inside the subtitle (%.0f px tall)" % [host_size, _rect(speech).size.y])
		mounted[0].free()


## ASE-005: every spoken line shows a subtitle: the sentence and the interlocutor's
## reaction, each with who says it. The player's answer is data only (minimal screen,
## 2/12): the sentence completes itself on a hit and the 3D characters react.
func _test_spoken_lines_have_subtitles() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	game.start_meeting(&"sub", &"daily", LINES, 3, 8.0)
	game.advance(game.intro_seconds + 0.1)
	_check(game.get_phase_name() == "speak" and game.find_child("SpeechBubble", true, false).visible and _speaker(game) == "Accionista", "while the sentence is said its subtitle is up with the speaker")
	game.advance(game.speak_seconds)
	_type(game, "nube")
	_check(game.find_child("ReactionBubble", true, false) == null and game.get_reaction_speaker() == "Tú" and game.get_reaction_text() == "¡Nube!", "no «Tú: ¡Nube!» box; the answer is still readable as data")
	_check(_sentence(game) == "Todo se guarda en la nube" and game.get_active_speaker() == "Tú", "a hit completes the sentence; the player is the one speaking")
	game.show_reaction(&"sub", 0, &"question", "¿Y eso cuánto cuesta?")
	_check(_sentence(game) == "Todo se guarda en la nube", "the reaction waits a moment so the answer can be read")
	game.advance(game.reaction_delay_seconds)
	_check(_speaker(game) == "Accionista" and _sentence(game) == "¿Y eso cuánto cuesta?" and game.get_active_speaker() == "Accionista", "the interlocutor's reaction has its subtitle")
	game.advance(game.feedback_seconds)
	game.advance(game.speak_seconds)
	_type(game, "x")
	game.show_reaction(&"sub", 1, &"awkward_silence")
	game.advance(game.reaction_delay_seconds)
	_check(game.get_reaction_text() == "¿Trampolín?" and _sentence(game) == "(Silencio incómodo)", "a reaction without words is captioned: «(Silencio incómodo)»")
	game.free()


## ART-009 / #180: after each answer there is a pause, and the view asks for a
## reaction (#173 plays it on the 3D characters; stub until then).
func _test_pause_and_reaction_after_each_answer() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	var order: Array = []
	game.word_resolved.connect(func(id: StringName, i: int, hit: bool) -> void: order.append([&"word", id, i, hit]))
	game.reaction_requested.connect(func(id: StringName, i: int, hit: bool) -> void: order.append([&"reaction", id, i, hit]))
	game.start_meeting(&"pz", &"project_meeting", LINES, 3, 8.0)
	game.advance(game.intro_seconds + game.speak_seconds)
	_type(game, "nube")
	_check(order == [[&"word", &"pz", 0, true], [&"reaction", &"pz", 0, true]], "each answer asks for one reaction, right after word_resolved (%s)" % str(order))
	game.advance(game.feedback_seconds - 0.01)
	_check(game.get_phase_name() == "feedback" and game.get_line_index() == 0, "the pause lasts feedback_seconds before the next sentence")
	game.advance(0.01)
	_check(game.get_phase_name() == "speak" and game.get_line_index() == 1, "then the next sentence starts")
	game.advance(game.speak_seconds)
	game.advance(8.0)
	_check(order.back() == [&"reaction", &"pz", 1, false], "a timeout also asks for a reaction")
	game.show_reaction(&"other", 1, &"looks")
	game.show_reaction(&"pz", 0, &"looks")
	game.advance(game.reaction_delay_seconds)
	_check(game.get_subtitle_speaker() != "Accionista" or _sentence(game) != "(Se miran entre ellos)", "a reaction for another meeting or line is ignored")
	game.free()


## Stand-in for #173 (play_reaction on the 3D characters). Four reactions; two
## misses in a row get different ones.
func _test_reaction_stub() -> void:
	var stub: Node = (load(STUB_PATH) as GDScript).new()
	root.add_child(stub)
	var ids: Array = []
	for i in 4:
		ids.append(stub.pick_reaction(false))
	_check(ids.size() == 4 and ids[0] != ids[1] and ids[1] != ids[2] and ids[2] != ids[3], "two misses in a row get different reactions (%s)" % str(ids))
	var distinct: Dictionary = {}
	for id in ids:
		distinct[id] = true
	_check(distinct.size() == 4 and stub.REACTIONS.size() == 4, "four distinct reactions: silence, looks, question, indifferent")
	stub.play_reaction(&"looks")
	_check(stub.get_last_played() == &"looks", "play_reaction(reaction_id) as #173 will expose it")
	stub.free()


## The view reports hits and misses; it never says who won.
func _test_view_does_not_decide() -> void:
	var script: GDScript = load("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	var src: String = script.source_code.to_lower()
	_check(not src.contains("victoria") and not src.contains("derrota") and not src.contains("wins_with"), "no victory rule in the view")
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"v1", &"project_meeting", LINES, 3, 8.0)
	_type(game, "nube")
	game.advance(0.0)
	_type(game, "deploy")
	game.advance(0.0)
	game.summary_seconds = 1.0
	_type(game, "x")
	game.advance(0.0)
	_check(game.get_phase_name() == "summary" and not (game.find_child("Banner", true, false) as Label).visible and _visible_texts(game).is_empty(), "the summary shows nothing (no «Aciertos / Fallos»): %s" % str(_visible_texts(game)))
	game.advance(1.0)
	_check(_finished == [[&"v1", 2, 1]], "meeting_finished(id, hits, misses): R2 decides what 2 of 3 means")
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
	_check(not (playground.get_node("Controls") as CanvasItem).visible and playground.get_node_or_null("PlayHint") == null, "the form hides during the meeting so the whole screen is visible; no hint text on top")
	game.set_process(false)
	game.advance(game.intro_seconds)
	game.advance(game.speak_seconds)
	game.type_letter("#")
	game.advance(game.get_word_seconds())
	game.advance(game.reaction_delay_seconds)
	var stub: Node = playground.get_node("ReactionStub")
	_check(stub.get_last_played() == &"awkward_silence" and not game.get_subtitle_text().is_empty() and game.get_subtitle_text() == game.get_interlocutor_reaction_text(), "playground: each answer asks the #173 stub for a reaction and shows the phrase failure response subtitle")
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


# --- Team feedback on the demo (1/12) ---------------------------------------------

## «Palabras no tan colombianas»: regional words (food, slang, local terms) that
## must not appear in any placeholder text of the folder. Lower case.
const REGIONAL_WORDS: PackedStringArray = [
	"arepa", "arepas", "lentejas", "papaya", "mermelada", "croqueta", "ñame", "celular",
	"móvil", "chévere", "bacano", "parce", "parcero", "lucas", "tinto", "guayabo", "chimba",
	"berraco", "guaro", "empanada", "buñuelo", "sancocho", "ajiaco", "patacón", "arequipe",
	"guayaba", "pola", "vaina", "camello", "chamba", "guagua", "ordenador",
]


## No regional word is left in the placeholder texts: phrase banks, blurts, reaction
## captions, the #173 stub, scenes and docs of the folder, and this test's lines.
func _test_no_regional_words() -> void:
	var dir := "res://game/presentation/sawing/"
	var sources: Dictionary = {}
	for sub in ["", "scripts/"]:
		for file in DirAccess.get_files_at(dir + sub):
			if file.ends_with(".gd") or file.ends_with(".tscn") or file.ends_with(".md"):
				sources[sub + file] = FileAccess.get_file_as_string(dir + sub + file)
	var game_script: GDScript = load(dir + "scripts/sawing_minigame.gd")
	var pg_script: GDScript = load(dir + "scripts/sawing_playground.gd")
	var texts := PackedStringArray()
	for caption: String in game_script.REACTION_CAPTIONS.values():
		texts.append(caption)
	texts.append_array((load(STUB_PATH) as GDScript).QUESTIONS)
	for bank in [pg_script.PROJECT_LINES, pg_script.DAILY_LINES, pg_script.RECOVERY_LINES, LINES]:
		for line: Dictionary in bank:
			texts.append("%s %s %s %s %s" % [line.get("speaker", ""), line.get("text", ""), line.get("word", ""), line.get("blurt", ""), line.get("failure_response", "")])
	sources["(runtime texts)"] = " | ".join(texts)
	var found := PackedStringArray()
	for name: String in sources:
		for word in REGIONAL_WORDS:
			if _has_word(String(sources[name]).to_lower(), word):
				found.append("%s: %s" % [name, word])
	_check(sources.size() > 5 and found.is_empty(), "no regional words in the placeholder texts (%s)" % ", ".join(found))
	_check(not String(sources["scripts/sawing_minigame.gd"]).contains("const BLURTS"), "random fallback BLURTS list removed (ASE-007 / T-530)")
	var blurt_is_word := false
	var all_have_blurt_and_response := true
	for bank in [pg_script.PROJECT_LINES, pg_script.DAILY_LINES, pg_script.RECOVERY_LINES]:
		for line: Dictionary in bank:
			var b: String = String(line.get("blurt", "")).strip_edges()
			var fr: String = String(line.get("failure_response", "")).strip_edges()
			all_have_blurt_and_response = all_have_blurt_and_response and not b.is_empty() and not fr.is_empty()
			blurt_is_word = blurt_is_word or game_script.normalize(b) == game_script.normalize(line["word"])
	_check(all_have_blurt_and_response, "every playground line carries its own blurt and failure_response")
	_check(not blurt_is_word, "a blurt is never the missing software word")
	_check(String(sources["scripts/sawing_playground.gd"]).contains("PROVISIONAL (R5: meeting lines)"), "playground texts are still marked as placeholders for R5")


## [param word] appears in [param text] as a whole word (not inside another word).
func _has_word(text: String, word: String) -> bool:
	var from := text.find(word)
	while from != -1:
		var end := from + word.length()
		var before_ok := from == 0 or not _is_letter(text[from - 1])
		var after_ok := end >= text.length() or not _is_letter(text[end])
		if before_ok and after_ok:
			return true
		from = text.find(word, from + 1)
	return false


func _is_letter(ch: String) -> bool:
	return ch.to_lower() != ch.to_upper()


## «Que se muestre ahí, con el tronco»: a hit splits the log and brings a new one;
## a miss jams the saw. Both inside the pause, driven by advance().
func _test_strip_shows_hit_and_miss() -> void:
	var game: Control = _spawn()
	game.feedback_seconds = 2.0
	await _frames(1)
	var strip: Control = game.get_node("Strip")
	_check(not strip.reaction_self_timed, "the minigame drives the log reactions with advance(), like everything else")
	game.start_meeting(&"lg", &"project_meeting", LINES, 3, 8.0)
	_check(strip.get_log_state() == &"whole", "the meeting starts with a whole log")
	_type(game, "nube")
	var states: Array = _log_states_during_pause(game, strip)
	_check(states.size() >= 3 and states[0] == &"split" and states.has(&"entering") and states.back() == &"whole", "hit: the log splits, a new log comes in and it is whole before the pause ends (%s)" % str(states))
	_type(game, "x")
	_check(strip.is_saw_jammed() and strip.get_saw_tint().g < 0.6, "miss: the saw jams, blade in red")
	states = _log_states_during_pause(game, strip)
	_check(states.size() >= 2 and states[0] == &"jammed" and states.back() == &"cracked", "miss: the saw jams and comes free inside the pause; the crack stays (%s)" % str(states))
	_check(not strip.is_saw_jammed() and strip.get_saw_tint() == Color.WHITE, "the next phrase saws with the normal blade")
	game.advance(8.0)   # timeout: a miss too
	_check(strip.is_saw_jammed(), "a timeout also jams the saw")
	game.start_meeting(&"lg2", &"project_meeting", LINES, 3, 8.0)
	_check(strip.get_log_state() == &"whole" and not strip.is_saw_jammed(), "a new meeting starts with a clean log")
	game.cancel_meeting()
	game.free()


## The log's pose depends only on the time of the pause (not on frames), and with
## reduce_motion nothing moves but both reactions still read.
func _test_strip_reactions_reduce_motion_and_determinism() -> void:
	var poses: Array = []
	for steps in [[0.3], [0.1, 0.1, 0.1], [0.05, 0.05, 0.05, 0.05, 0.05, 0.05]]:
		var g: Control = _spawn()
		g.feedback_seconds = 2.0
		await _frames(1)
		g.start_meeting(&"same", &"project_meeting", LINES, 3, 8.0)
		_type(g, "nube")
		for dt: float in steps:
			g.advance(dt)
		var s: Control = g.get_node("Strip")
		var half: Node2D = s.get_node("PixelViewport/LogHalves/HalfLeft")
		poses.append([s.get_log_state(), half.position, snappedf(half.rotation, 0.0001)])
		g.free()
	_check(poses[0] == poses[1] and poses[1] == poses[2] and poses[0][0] == &"split", "frame partitioning never changes the log's pose (%s)" % str(poses))

	var calm: Control = _spawn()
	calm.feedback_seconds = 2.0
	calm.reduce_motion = true
	await _frames(1)
	var strip: Control = calm.get_node("Strip")
	calm.start_meeting(&"calm", &"project_meeting", LINES, 3, 8.0)
	_type(calm, "nube")
	var left: Node2D = strip.get_node("PixelViewport/LogHalves/HalfLeft")
	var start: Vector2 = left.position
	calm.advance(0.3)
	_check(strip.reduce_motion and strip.get_log_state() == &"split" and left.position == start and left.rotation == 0.0, "reduce_motion: the split log shows, still")
	_check(not (strip.get_node("PixelViewport/Splinters") as CPUParticles2D).emitting, "reduce_motion: no splinters")
	calm.advance(2.0)
	_type(calm, "x")
	var rig: Node2D = strip.get_node("PixelViewport/SawRig")
	var still := true
	for i in 10:
		calm.advance(0.1)
		still = still and rig.position == Vector2.ZERO
	_check(still and (strip.get_node("PixelViewport/LogCrack") as CanvasItem).visible, "reduce_motion: on a miss the saw does not bounce, the crack shows")
	calm.free()


func _log_states_during_pause(game: Control, strip: Control) -> Array:
	var states: Array = [strip.get_log_state()]
	while game.get_phase_name() == "feedback":
		game.advance(0.05)
		if game.get_phase_name() == "feedback" and states.back() != strip.get_log_state():
			states.append(strip.get_log_state())
	return states


# --- Helpers ------------------------------------------------------------------

## The letters are scattered: inside the allowed area, above the bubbles, out of the
## HUD corner and apart from each other.
func _check_spots(game: Control, count: int) -> void:
	var spots: Array[Vector2] = game.get_letter_spots()
	var bottom: float = 1.0 - game.strip_height_ratio - 0.30
	var ok: bool = spots.size() == count
	for i in spots.size():
		var p: Vector2 = spots[i]
		ok = ok and p.x >= 0.06 and p.x <= 0.94 and p.y >= 0.07 and p.y <= bottom + 0.0001
		ok = ok and not (p.x < 0.34 and p.y < 0.26)
		for j in i:
			ok = ok and (absf(p.x - spots[j].x) >= 0.09 or absf(p.y - spots[j].y) >= 0.12)
	_check(ok, "letters are scattered over the screen, apart, above the bubbles and out of the HUD corner (%s)" % str(spots))

## Palette decision of 2/12 (Camilo: too many colors, too much contrast): the
## subtitle and the time bar use the short UI palette. Purple panels with thin
## borders, one green, TEXT / TEXT_MUTED; no yellow, no red, no thick outlines.
## The scattered letters keep the design decided on 1/12.
func _test_short_palette() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	game.start_meeting(&"pal", &"project_meeting", LINES, 3, 8.0)
	_check(_label_ok(game.find_child("Banner", true, false)), "banner: TEXT, no yellow and no thick outline")
	game.advance(game.intro_seconds + game.speak_seconds)
	for panel_name in ["SpeechBubble"]:
		var panel: PanelContainer = game.find_child(panel_name, true, false)
		_check(_box_ok(panel.get_theme_stylebox(&"panel"), Palette.PANEL, Palette.PANEL_BORDER), "%s: PANEL with a thin PANEL_BORDER, no hard shadow" % panel_name)
		var labels_ok: bool = true
		for label in panel.find_children("*", "Label", true, false):
			labels_ok = labels_ok and _label_ok(label)
		_check(labels_ok, "%s: text in TEXT / TEXT_MUTED, no thick outline" % panel_name)
	var sentence: RichTextLabel = game.find_child("Sentence", true, false)
	_check(sentence.get_theme_color(&"default_color") == Palette.TEXT, "subtitle sentence in TEXT")
	var timer: ProgressBar = game.find_child("WordTimer", true, false)
	_check(_box_ok(timer.get_theme_stylebox(&"fill"), Palette.ACCENT, Palette.ACCENT), "time bar: the one green fill")
	_check(_box_ok(timer.get_theme_stylebox(&"background"), Palette.BACKGROUND, Palette.PANEL_BORDER), "time bar: purple track with a thin border")
	game.free()


## User decision of 2/12 («entre menos información ahí en pantalla mejor»): during a
## phrase only the subtitle, one thin time bar and the scattered letters are on
## screen (plus the strip). No chips of the interlocutors, no «¡Interrumpe!» hint or
## seconds counter, no «Tú: …» answer box, no «Aciertos / Fallos» summary.
func _test_minimal_screen() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	game.start_meeting(&"min2", &"project_meeting", LINES, 3, 8.0)
	game.advance(game.intro_seconds + game.speak_seconds + 1.0)
	_type(game, "nu")
	_check(game.get_phase_name() == "typing", "a phrase is in its typing phase")
	for gone in ["Interlocutors", "InterruptHint", "TimeLeft", "ReactionBubble"]:
		_check(game.find_child(gone, true, false) == null, "no %s on the screen" % gone)
	var bars: int = 0
	for node in game.find_children("*", "ProgressBar", true, false):
		if (node as Control).is_visible_in_tree() and not game.get_node("Strip").is_ancestor_of(node):
			bars += 1
	_check(bars == 1 and game.find_child("WordTimer", true, false).is_visible_in_tree(), "one time bar only (%d)" % bars)
	_check(game.find_child("SpeechBubble", true, false).is_visible_in_tree() and game.get_shown_letters().ends_with("B"), "the subtitle and the scattered letters are up")
	var texts: PackedStringArray = _visible_texts(game)
	var expected := PackedStringArray([_speaker(game), _sentence(game)])
	_check(texts == expected, "the only texts outside the strip and the letters are the subtitle's speaker and sentence (%s)" % str(texts))
	_type(game, "x")
	game.advance(game.reaction_delay_seconds + 0.1)
	texts = _visible_texts(game)
	_check(game.get_phase_name() == "feedback" and texts.size() == 2 and not " ".join(texts).contains("Tú") and not game.find_child("WordTimer", true, false).is_visible_in_tree(), "after the answer: only the subtitle, no «Tú: …» and no time bar (%s)" % str(texts))
	game.advance(game.feedback_seconds)
	game.cancel_meeting()
	game.free()


## BUG-D1 / X-D4 / #140: correct letters never extend the phrase clock.
func _test_no_hit_time_bonus() -> void:
	var script: GDScript = load("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	_check(not script.source_code.contains("HIT_TIME_BONUS"), "no HIT_TIME_BONUS constant left in the view")
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"nb1", &"project_meeting", LINES, 3, 8.0)
	_check(is_equal_approx(game.get_time_left(), 8.0), "clock starts at seconds_per_phrase (8.0 s)")
	_type(game, "nub")
	_check(is_equal_approx(game.get_time_left(), 8.0), "correct letters add no time bonus (still 8.0 s)")
	game.advance(3.0)
	_check(is_equal_approx(game.get_time_left(), 5.0), "after 3.0 s elapsed, exactly 5.0 s remain")
	game.advance(5.0)
	_check(_words == [[&"nb1", 0, false]], "phrase still times out at exactly 8.0 s even after 3 correct letters")
	game.free()


## A15-006 / A15-004: Space, Enter, Tab and every other key event are swallowed
## during a meeting; set_player_can_leave gates ui_cancel without letting it leak.
func _test_meeting_swallows_all_keys_and_leave_toggle() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var probe: Node = _key_probe()
	game.set_player_can_leave(false)
	game.start_meeting(&"sw1", &"project_meeting", LINES, 3, 8.0)
	for spec: Array in [[KEY_SPACE, 32], [KEY_ENTER, 13], [KEY_ENTER, 0], [KEY_TAB, 9], [KEY_TAB, 0]]:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = spec[0]
		ev.physical_keycode = spec[0]
		ev.unicode = spec[1]
		root.push_input(ev)
	await _frames(1)
	_check(probe.get("keys") == 0, "Space, Enter and Tab are swallowed during a meeting (leaked: %d)" % probe.get("keys"))
	_check(game.get_typed_count() == 0 and _words.is_empty(), "swallowed control/whitespace keys do not type or miss")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await _frames(1)
	_check(game.is_running() and _cancelled.is_empty(), "set_player_can_leave(false) blocks ui_cancel from cancelling")
	game.set_player_can_leave(true)
	root.push_input(esc)
	await _frames(1)
	_check(not game.is_running() and _cancelled == [[&"sw1", &"player"]], "set_player_can_leave(true) re-enables ui_cancel")
	game.free()
	var after_space := InputEventKey.new()
	after_space.pressed = true
	after_space.keycode = KEY_SPACE
	after_space.physical_keycode = KEY_SPACE
	after_space.unicode = 32
	root.push_input(after_space)
	await _frames(1)
	_check(probe.get("keys") == 1, "after the meeting ends, Space reaches the game again")
	probe.free()


## A15-010: letter spots and fallback blurts use a stable cross-run FNV-1a hash.
func _test_deterministic_letter_spot_and_blurt_hash() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"pin", &"project_meeting", [{"speaker": "A", "text": "B", "word": "nube"}], 1, 8.0)
	var spots: Array[Vector2] = game.get_letter_spots()
	var expected_spot := Vector2(0.28373, 0.40673006)
	_check(spots.size() == 1 and spots[0].is_equal_approx(expected_spot),
		"_letter_spot for pinned meeting/line/letter equals %s (got %s)" % [expected_spot, spots[0] if not spots.is_empty() else Vector2.ZERO])
	_type(game, "x")
	_check(game.get_reaction_text() == "…",
		"line without authored blurt uses neutral ellipsis, never a random word (got %s)" % game.get_reaction_text())
	game.free()


## A15-008 / A15-003 / A15-014 (T-307): first-time typing prompt with word length,
## monotonic honest time bar, and hidden wood counter when idle.
func _test_first_time_prompt_timer_and_idle_counter() -> void:
	var game: Control = _spawn(false)
	await _frames(1)
	var right_panel: Control = game.get_node("Strip/Overlay/RightPanel")
	_check(not right_panel.visible, "idle minigame hides wood counter (no 'Maderas: 0/5')")
	_check(game.has_method(&"set_first_time_hint"), "minigame exposes set_first_time_hint")
	if not game.has_method(&"set_first_time_hint"):
		game.free()
		return
	game.call(&"set_first_time_hint", true)
	game.start_meeting(&"ft1", &"project_meeting", LINES, 3, 8.0)
	_check(right_panel.visible and game.get_wood_text() == "Maderas: 0/3", "wood counter appears once a meeting starts")
	game.advance(game.intro_seconds)
	var prompt: Label = game.find_child("TypingPrompt", true, false) as Label
	_check(prompt != null and not prompt.is_visible_in_tree(), "prompt stays hidden during speak phase")
	game.advance(game.speak_seconds)
	_check(prompt != null and prompt.is_visible_in_tree(), "first-time prompt is visible during typing")
	if prompt != null:
		_check(prompt.text.contains("Escribe la palabra que falta") and prompt.text.contains("4"),
			"prompt shows 'Escribe la palabra que falta' and missing word length 4 (got '%s')" % prompt.text)
	var timer: ProgressBar = game.find_child("WordTimer", true, false) as ProgressBar
	var prev_val: float = timer.value
	_check(is_equal_approx(prev_val, 1.0), "time bar starts at 1.0")
	game.advance(2.0)
	var after_2s: float = timer.value
	_check(after_2s < prev_val and after_2s <= 1.0, "time bar decreases strictly before typing")
	_type(game, "nu")
	_check(timer.value <= after_2s and timer.value <= 1.0, "typing correct letters never refills the time bar above its current level")
	_type(game, "be")
	_check(prompt != null and not prompt.is_visible_in_tree(), "prompt hides during feedback")
	game.advance(game.feedback_seconds + game.speak_seconds)
	if prompt != null:
		_check(prompt.is_visible_in_tree() and prompt.text.contains("Escribe la palabra que falta") and prompt.text.contains("6"),
			"second phrase updates prompt to word length 6 (got '%s')" % prompt.text)
	_type(game, "deploy")
	game.advance(game.feedback_seconds + game.speak_seconds)
	_check(prompt != null and not prompt.is_visible_in_tree(), "prompt hides automatically after 2 successful phrases")
	_type(game, "api")
	game.advance(game.feedback_seconds + game.summary_seconds)
	_check(not game.is_running() and not right_panel.visible, "wood counter hides again once the meeting returns to idle")
	game.call(&"set_first_time_hint", false)
	game.start_meeting(&"ft2", &"project_meeting", LINES, 3, 8.0)
	game.advance(game.intro_seconds + game.speak_seconds)
	_check(prompt != null and not prompt.is_visible_in_tree(), "returning player (first_time_hint=false) does not see the typing prompt")
	game.cancel_meeting()
	_check(not right_panel.visible, "cancelling hides the wood counter again")
	game.free()


## T-411 / X-D4: when R2/R1 passes per-line 'seconds' (length tier: 8 s <= 8 letters,
## 10 s > 8 letters), the view obeys that exact phrase timer with no formula of its own.
func _test_per_phrase_length_tier_seconds() -> void:
	var game: Control = _spawn()
	await _frames(1)
	var tiered_lines: Array[Dictionary] = [
		{"speaker": "Cliente", "text": "Guardemos los", "word": "datos", "seconds": 8.0},
		{"speaker": "Directora", "text": "La expansión exige", "word": "internacionalización", "seconds": 10.0},
		{"speaker": "Cliente", "text": "Falta la", "word": "firma"},
	]
	game.start_meeting(&"tier1", &"project_meeting", tiered_lines, 3, 8.0)
	_check(is_equal_approx(game.get_word_seconds(), 8.0) and is_equal_approx(game.get_time_left(), 8.0),
		"short phrase starts at 8.0 s")
	_type(game, "datos")
	game.advance(0.0)
	_check(is_equal_approx(game.get_word_seconds(), 10.0) and is_equal_approx(game.get_time_left(), 10.0),
		"long phrase (> 8 letters) obeys R2's 10.0 s tier timer (got %.2f)" % game.get_word_seconds())
	var timer: ProgressBar = game.find_child("WordTimer", true, false) as ProgressBar
	game.advance(5.0)
	_check(is_equal_approx(game.get_time_left(), 5.0) and is_equal_approx(timer.value, 0.5),
		"long phrase time bar normalizes against 10.0 s (5 s left -> 0.5, got %.2f)" % timer.value)
	game.advance(4.9)
	_check(game.get_phase_name() == "typing" and game.get_line_index() == 1,
		"long phrase is still active at 9.9 s")
	game.advance(0.1)
	_check(_words.back() == [&"tier1", 1, false], "long phrase times out at exactly 10.0 s")
	game.advance(0.0)
	_check(is_equal_approx(game.get_word_seconds(), 8.0),
		"phrase without per-line seconds falls back to seconds_per_phrase (8.0 s)")
	game.cancel_meeting()
	game.free()


## T-517 / A15-007 / ASE-002 / GDD-D2: Escape does not leave a meeting by default;
## R1 enables leaving explicitly with set_player_can_leave(true).
func _test_escape_blocked_by_default_per_ase_002() -> void:
	var game: Control = _spawn()
	await _frames(1)
	game.start_meeting(&"ase002", &"project_meeting", LINES, 3, 8.0)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await _frames(1)
	_check(game.is_running() and _cancelled.is_empty(),
		"ASE-002 default: Escape does not leave the meeting when player_can_leave is not enabled")
	game.set_player_can_leave(true)
	root.push_input(esc)
	await _frames(1)
	_check(not game.is_running() and _cancelled == [[&"ase002", &"player"]],
		"ASE-002 opt-in: set_player_can_leave(true) lets Escape cancel with reason player")
	game.free()


## T-530 / A15-009 / A15-015 / ASE-007 / ASE-010: every miss shows the phrase's own
## contextual blurt and its team-written failure response, never a random word from BLURTS.
func _test_miss_shows_blurt_and_failure_response() -> void:
	var script: GDScript = load("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	_check(not script.source_code.contains("const BLURTS"), "random fallback BLURTS list is deleted from sawing_minigame.gd")
	var game: Control = _spawn(false)
	await _frames(1)
	var authored: Array[Dictionary] = [
		{
			"speaker": "Cliente",
			"text": "El software estará listo dentro de cinco",
			"word": "días",
			"blurt": "mañana",
			"failure_response": "¿Mañana? Perfecto, entonces agendamos la entrega a primera hora.",
		},
	]
	game.start_meeting(&"t530", &"project_meeting", authored, 1, 8.0)
	game.advance(game.intro_seconds + game.speak_seconds)
	_type(game, "x")
	_check(game.get_phase_name() == "feedback", "wrong letter enters feedback")
	_check(game.get_reaction_text() == "mañana", "miss records phrase's own blurt")
	_check(_speaker(game) == "Tú" and _sentence(game) == "mañana",
		"miss shows player's blurt subtitle before reaction delay (got %s: %s)" % [_speaker(game), _sentence(game)])
	game.show_reaction(&"t530", 0, &"awkward_silence")
	game.advance(game.reaction_delay_seconds)
	_check(_speaker(game) == "Cliente" and _sentence(game) == "¿Mañana? Perfecto, entonces agendamos la entrega a primera hora.",
		"miss shows phrase's own team-written failure_response (got %s: %s)" % [_speaker(game), _sentence(game)])
	_check(game.has_method(&"get_interlocutor_reaction_text") and game.call(&"get_interlocutor_reaction_text") == "¿Mañana? Perfecto, entonces agendamos la entrega a primera hora.",
		"interlocutor reaction text is readable for audio/logging (A17-002)")
	game.free()


## Visible texts of the minigame outside the strip and the scattered letters.
func _visible_texts(game: Control) -> PackedStringArray:
	var out := PackedStringArray()
	var skip: Array[Node] = [game.get_node("Strip"), game.get_node("LetterField")]
	for node in game.find_children("*", "Control", true, false):
		if not (node as Control).is_visible_in_tree() or skip.any(func(n: Node) -> bool: return n.is_ancestor_of(node)):
			continue
		var text: String = ""
		if node is Label:
			text = (node as Label).text
		elif node is RichTextLabel:
			text = (node as RichTextLabel).get_parsed_text()
		if not text.strip_edges().is_empty():
			out.append(text)
	return out


func _box_ok(box: StyleBox, bg: Color, border: Color) -> bool:
	var flat := box as StyleBoxFlat
	if flat == null:
		return false
	var widths: Array[int] = [flat.border_width_left, flat.border_width_top, flat.border_width_right, flat.border_width_bottom]
	return flat.bg_color.is_equal_approx(bg) and flat.border_color.is_equal_approx(border) and widths.max() <= 2 and widths.min() >= 1 and flat.shadow_size <= 4


func _label_ok(label: Label) -> bool:
	var color: Color = label.get_theme_color(&"font_color")
	return (color == Palette.TEXT or color == Palette.TEXT_MUTED) and label.get_theme_constant(&"outline_size") <= 4


func _spawn(fast: bool = true, parent: Node = null) -> Control:
	_words.clear()
	_finished.clear()
	_cancelled.clear()
	var game: Control = (load(GAME_PATH) as PackedScene).instantiate()
	if fast:
		game.intro_seconds = 0.0
		game.speak_seconds = 0.0
		game.feedback_seconds = 0.0
		game.summary_seconds = 0.0
	(parent if parent else root).add_child(game)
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
	return game.get_subtitle_text()


func _speaker(game: Control) -> String:
	return game.get_subtitle_speaker()


## The game inside a fixed host (headless ignores root.size).
func _spawn_in(host_size: Vector2, fast: bool = true) -> Array:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	var game: Control = _spawn(fast, host)
	return [host, game]


func _rect(node: Control) -> Rect2:
	return node.get_global_rect()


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
