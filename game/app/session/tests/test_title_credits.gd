extends SceneTree
## T-544 (AST-033): the credits of the title list every contributor of the real ending script.
## SessionFlow hands `credits_entries` of `ending_admiria_d2` to the title; this checks that the
## shipped content fits the panel without losing a row.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_title_credits.gd

const TITLE: PackedScene = preload("res://game/presentation/menus/title_menu.tscn")
const ENDING: EndingScriptData = preload("res://game/content/narrative/ending_admiria_d2.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var title := TITLE.instantiate() as Control
	root.add_child(title)
	await process_frame
	title.set_save_status(&"NO_SAVE")
	title.set_credits(ENDING.credits_entries)
	title.get_node("%CreditsButton").pressed.emit()
	await process_frame
	var credits := title.get_node("%Credits")
	_check(ENDING.credits_entries.size() > 0, "the ending script has contributors")
	_check(credits.get_entry_count() == ENDING.credits_entries.size(),
		"the panel lists all %d contributors (got %d)" % [ENDING.credits_entries.size(), credits.get_entry_count()])
	var shown := ""
	for label: Label in credits.find_children("*", "Label", true, false):
		shown += label.text + "\n"
	for entry: Dictionary in ENDING.credits_entries:
		_check(shown.contains(entry["handle"]) and shown.contains(entry["role"]) and shown.contains(entry["area"]),
			"the credits show %s with role and area" % entry["handle"])
	title.free()
	if _failures.is_empty():
		print("PASS test_title_credits")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL test_title_credits: ", failure)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
