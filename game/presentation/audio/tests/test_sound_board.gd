extends SceneTree
## «Mesa de sonidos»: lists every audio file of the game, plays them, and keeps the review.

const SoundBoard = preload("res://game/presentation/audio/scripts/sound_board.gd")

var _failures: int = 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var files := SoundBoard.scan_audio_files("res://game/")
	var entries := SoundBoard.build_entries()
	var paths := {}
	for e: Dictionary in entries:
		paths[e["path"]] = e
	_check(files.size() > 70, "finds the game's audio files (%d)" % files.size())
	for f in files:
		_check(paths.has(f), "every file is listed: %s" % f)
	_check(paths.size() == entries.size(), "no file is listed twice")
	var groups := {}
	for e: Dictionary in entries:
		groups[e["group"]] = true
	for g in ["Interfaz", "Puertas", "Stopify", "Waste Station · arcade", "Acciones en primera persona"]:
		_check(groups.has(g), "group %s present" % g)
	_check(not groups.has("Otros"), "no file falls into Otros")

	var board: Control = load("res://game/presentation/audio/sound_board.tscn").instantiate()
	root.add_child(board)
	await process_frame
	_check(board.get_selected() == board.get_visible_rows()[0], "the first sound is selected")
	_check(board.play(board.get_selected()), "it plays the selected sound")
	_check(not groups.has("Voces"), "no character voices any more")
	var before: String = board.get_verdict(0)
	board.set_verdict(0, "change")
	board.set_note(0, "muy agudo")
	_check(board.get_verdict(0) == "change" and board.get_note(0) == "muy agudo", "verdict and note are kept")
	_check(board.build_report().contains("muy agudo") and board.build_report().contains("## Interfaz"), "the report has the note and groups")
	board.set_filter(3)
	_check(board.get_visible_rows().has(0), "the Cambiar filter shows it")
	board.set_search("zzzz-nothing")
	_check(board.get_visible_rows().is_empty(), "the search filters")
	board.set_search("")
	board.set_filter(0)
	var usage: PackedStringArray = board.find_usage(entries.size() - 1)
	_check(usage.size() > 0, "it finds where a file is used")
	# The line above depends on which file sorts last; the first cue is always defined in the catalog.
	var first_usage: PackedStringArray = board.find_usage(0)
	var in_catalog := false
	for place in first_usage:
		in_catalog = in_catalog or place.begins_with("game/presentation/audio/scripts/audio_catalog.gd:")
	_check(in_catalog, "it points at the catalog that defines a cue (%s)" % [first_usage])
	_check(board.find_usage(-1).is_empty() and board.find_usage(entries.size()).is_empty(), "an index out of range has no usage")
	board.set_verdict(0, before)
	board.set_note(0, "")
	board.free()
	print("test_sound_board: %s" % ("all checks passed" if _failures == 0 else "%d FAILED" % _failures))
	quit(1 if _failures > 0 else 0)
