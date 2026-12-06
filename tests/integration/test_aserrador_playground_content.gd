extends SceneTree
## Headless integration test: the app launcher injects the authored El Aserrador
## phrase bank into the sawing playground and a meeting can be typed to completion.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_aserrador_playground_content.gd

const LAUNCHER_PATH: String = "res://game/app/aserrador_playground.tscn"
const PLAYGROUND_PATH: String = "res://game/presentation/sawing/sawing_playground.tscn"
const LAUNCHER_SCRIPT: GDScript = preload("res://game/app/aserrador_playground.gd")
const BANK_PATH: String = "res://game/content/aserrador/aserrador_phrases.tres"
const MINIGAME_SCRIPT: GDScript = preload("res://game/presentation/sawing/scripts/sawing_minigame.gd")

const EXPECTED_LABELS: PackedStringArray = [
	"Tomar proyecto · adquisición",
	"Recuperación de retraso",
	"Cambio de alcance",
	"Daily · normal",
]
## Literal ASCII, unaccented and uppercase, for the ASE-013 examples.
const ACCENT_TYPING: Dictionary = {
	"días": "DIAS",
	"código": "CODIGO",
	"solución": "SOLUCION",
}

var _failures: int = 0
var _words: Array = []
var _finished: Array = []


func _initialize() -> void:
	await _test_launcher_plays_authored_meetings()
	await _test_bank_applied_after_ready()
	if _failures == 0:
		print("PASS test_aserrador_playground_content")
	else:
		printerr("FAIL test_aserrador_playground_content: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_launcher_plays_authored_meetings() -> void:
	var launcher: Node = (load(LAUNCHER_PATH) as PackedScene).instantiate()
	root.add_child(launcher)
	await _frames(2)
	var playground: Control = launcher.get_node("SawingPlayground")
	var game: Control = playground.get_node("%SawingMinigame")
	var kind: OptionButton = playground.get_node("Controls/List/MeetingType")
	_connect_game(game)
	_prepare_fast(game)

	_check(kind.item_count == EXPECTED_LABELS.size(), "launcher exposes %d authored meeting types (found %d)" % [EXPECTED_LABELS.size(), kind.item_count])
	for i: int in EXPECTED_LABELS.size():
		_check(kind.get_item_text(i) == EXPECTED_LABELS[i], "meeting type %d is '%s' (got '%s')" % [i, EXPECTED_LABELS[i], kind.get_item_text(i)])
	_check(kind.get_item_text(0) != "Tomar proyecto · normal", "fallback acquisition label was replaced before _ready")

	var bank: AserradorPhraseBankData = load(BANK_PATH) as AserradorPhraseBankData
	_check(bank != null, "authored phrase bank loads")
	var authored: Dictionary = {}
	if bank != null:
		for phrase: AserradorPhraseData in bank.phrases:
			authored["%s\n%s" % [phrase.text, phrase.keyword]] = true
	var placeholder_only: Dictionary = _placeholder_only_pairs(playground, authored)

	for index: int in EXPECTED_LABELS.size():
		_play_preset(playground, game, index, authored, placeholder_only)

	_play_accent_examples(playground, game)
	launcher.free()


func _test_bank_applied_after_ready() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(2)
	var kind: OptionButton = playground.get_node("Controls/List/MeetingType")
	_check(kind.get_item_text(0) == "Tomar proyecto · normal", "playground still opens on the placeholder preset")
	_check(kind.item_count == 3, "placeholder list has the three fallback meetings (found %d)" % kind.item_count)
	playground.set_phrase_banks({})
	_check(kind.item_count == 3 and kind.get_item_text(0) == "Tomar proyecto · normal", "set_phrase_banks({}) keeps the current placeholder presets")

	var bank: AserradorPhraseBankData = load(BANK_PATH) as AserradorPhraseBankData
	playground.set_phrase_banks(LAUNCHER_SCRIPT.build_phrase_banks(bank))
	_check(kind.item_count == EXPECTED_LABELS.size(), "set_phrase_banks after _ready rebuilds the meeting list")
	_check(kind.get_item_text(0) == EXPECTED_LABELS[0], "set_phrase_banks after _ready selects acquisition")
	_check(kind.get_item_text(2) == "Cambio de alcance", "set_phrase_banks after _ready adds scope change")
	var phrases: SpinBox = playground.get_node("Controls/List/Phrases")
	var seconds: SpinBox = playground.get_node("Controls/List/SecondsPerPhrase")
	_check(is_equal_approx(phrases.value, 3.0) and is_equal_approx(seconds.value, 8.0), "current preset refreshes to the acquisition timing")

	playground.set_phrase_banks({&"acquisition": []})
	var game: Control = playground.get_node("%SawingMinigame")
	playground.start()
	_check(not game.is_running(), "empty authored subcontext does not start a broken meeting")
	playground.free()


func _play_preset(
	playground: Control,
	game: Control,
	index: int,
	authored: Dictionary,
	placeholder_only: Dictionary
) -> void:
	var kind: OptionButton = playground.get_node("Controls/List/MeetingType")
	kind.select(index)
	kind.item_selected.emit(index)
	_words.clear()
	_finished.clear()
	_prepare_fast(game)
	var before: int = playground._count
	playground.get_node("%Start").pressed.emit()
	var spec: Array = playground._meeting_types[index]
	var lines: Array[Dictionary] = spec[2]
	var shuffled: Array = playground.pick_lines(lines, lines.size(), playground._count)
	var phrase_count: int = int((playground.get_node("Controls/List/Phrases") as SpinBox).value)
	var label: String = EXPECTED_LABELS[index]
	_check(playground._count == before + 1, "%s start increments the meeting counter" % label)
	_check(phrase_count == int(spec[3]), "%s plays %d phrases (spin box %d)" % [label, int(spec[3]), phrase_count])
	_check(is_equal_approx(game.get_word_seconds(), float(spec[4])), "%s uses %.1f s per phrase" % [label, float(spec[4])])
	_check(game.is_running() and game.get_phase_name() == "typing", "%s starts in the typing phase" % label)

	for i: int in phrase_count:
		var line: Dictionary = shuffled[i]
		var pair: String = "%s\n%s" % [String(line["text"]), String(line["word"])]
		_check(authored.has(pair), "%s phrase %d is an authored line ('%s')" % [label, i, line["word"]])
		_check(not placeholder_only.has(pair), "%s phrase %d is not a placeholder fallback ('%s')" % [label, i, line["word"]])
		var sentence: String = game.get_subtitle_text()
		_check(
			sentence.begins_with(String(line["text"])),
			"%s subtitle is the authored sentence (got '%s')" % [label, sentence]
		)
		var typed: String = MINIGAME_SCRIPT.normalize(String(line["word"])).to_upper()
		for ch: String in typed:
			game.type_letter(ch)
		_check(
			_words.size() == i + 1 and bool(_words[i][2]),
			"%s word_resolved hit for '%s' typed as '%s'" % [label, line["word"], typed]
		)
		game.advance(0.0)

	_check(
		_finished.size() == 1 and int(_finished[0][1]) == phrase_count and int(_finished[0][2]) == 0,
		"%s meeting_finished with %d hits and 0 misses (got %s)" % [label, phrase_count, str(_finished)]
	)
	_check(not game.is_running(), "%s meeting ended" % label)


func _play_accent_examples(playground: Control, game: Control) -> void:
	var chosen: Array[Dictionary] = []
	for word: String in ["días", "código", "solución"]:
		var found: Dictionary = _find_line(playground, word)
		_check(not found.is_empty(), "authored bank exposes '%s'" % word)
		if not found.is_empty():
			chosen.append(found)
	if chosen.size() != 3:
		return
	_check(String(chosen[0]["speaker"]) == "Cliente" and String(chosen[0]["blurt"]) == "mañana", "días keeps the ASE-022 speaker and blurt")
	_words.clear()
	_finished.clear()
	_prepare_fast(game)
	game.start_meeting(&"accents", &"project_meeting", chosen, 3, 8.0)
	_check(game.get_subtitle_text().begins_with("El software estará listo dentro de cinco"), "accent meeting opens on the ASE-022 días line")
	for i: int in chosen.size():
		var word: String = String(chosen[i]["word"])
		var typed: String = String(ACCENT_TYPING[word])
		for ch: String in typed:
			game.type_letter(ch)
		_check(
			_words.size() == i + 1 and bool(_words[i][2]) and _words[i][0] == &"accents",
			"typing '%s' resolves authored '%s'" % [typed, word]
		)
		game.advance(0.0)
	_check(
		_finished.size() == 1 and _finished[0] == [&"accents", 3, 0],
		"accent meeting_finished(&\"accents\", 3, 0) (got %s)" % str(_finished)
	)


func _find_line(playground: Control, word: String) -> Dictionary:
	for meeting: Array in playground._meeting_types:
		var lines: Array[Dictionary] = meeting[2]
		for line: Dictionary in lines:
			if String(line["word"]) == word:
				return line
	return {}


func _placeholder_only_pairs(playground: Control, authored: Dictionary) -> Dictionary:
	var script: GDScript = playground.get_script()
	var pairs: Dictionary = {}
	for bank: Array in [script.PROJECT_LINES, script.DAILY_LINES, script.RECOVERY_LINES]:
		for line: Dictionary in bank:
			var pair: String = "%s\n%s" % [String(line["text"]), String(line["word"])]
			if not authored.has(pair):
				pairs[pair] = true
	return pairs


func _prepare_fast(game: Control) -> void:
	game.intro_seconds = 0.0
	game.speak_seconds = 0.0
	game.feedback_seconds = 0.0
	game.summary_seconds = 0.0
	game.set_process(false)


func _connect_game(game: Control) -> void:
	game.word_resolved.connect(func(id: StringName, i: int, hit: bool) -> void: _words.append([id, i, hit]))
	game.meeting_finished.connect(func(id: StringName, hits: int, misses: int) -> void: _finished.append([id, hits, misses]))


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
