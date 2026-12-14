extends SceneTree
## Regression test for stale control and menu copy (T-327: A04-011, A14-014).
##
## `interact` is bound to a key and a pad button only, so no player-facing text or harness may
## say "clic derecho" for it, the title and the character creator use one spelling per term.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_control_copy.gd

const CharacterCreatorScript: GDScript = preload("res://game/presentation/character_creator/scripts/character_creator.gd")

## Files that describe or print the interact control. Right click is a real control elsewhere
## (inventory, Waste Station arena), so only these are scanned.
const INTERACT_COPY_FILES: PackedStringArray = [
	"res://game/app/player/fps_controller_test.gd",
	"res://game/app/README.md",
	"res://game/world/first_person/README.md",
	"res://game/presentation/shop/README.md",
	"res://game/presentation/computer/computer_screen.tscn",
]
const STALE_RIGHT_CLICK: PackedStringArray = ["clic derecho", "right click", "rmb", "botón derecho"]
const TITLE_FILES: PackedStringArray = [
	"res://game/presentation/menus/title_menu.tscn",
	"res://game/presentation/theme/theme_gallery.tscn",
]
const OUTFIT_TERMS: Dictionary[String, String] = {"bottom": "Pantalón", "shoes": "Zapatos", "glasses": "Gafas"}
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_interact_has_no_mouse_button()
	_test_hold_button_has_no_dead_right_click()
	_test_interact_copy_never_says_right_click()
	_test_title_spelling()
	_test_character_creator_terms()

	if _failures == 0:
		print("PASS test_control_copy")
	else:
		printerr("FAIL test_control_copy: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_interact_has_no_mouse_button() -> void:
	for event: InputEvent in InputMap.action_get_events(&"interact"):
		_check(not event is InputEventMouseButton, "interact has no mouse button bound")


func _test_hold_button_has_no_dead_right_click() -> void:
	var source: String = _read("res://game/presentation/shop/scripts/hold_button.gd")
	_check(not source.contains("MOUSE_BUTTON_RIGHT"), "hold_button has no right-click branch (interact is never a mouse button)")


func _test_interact_copy_never_says_right_click() -> void:
	for path: String in INTERACT_COPY_FILES:
		var text: String = _read(path).to_lower()
		for stale: String in STALE_RIGHT_CLICK:
			_check(not text.contains(stale), "%s does not mention '%s'" % [path, stale])


func _test_title_spelling() -> void:
	for path: String in TITLE_FILES:
		var text: String = _read(path)
		_check(not text.contains("click"), "%s spells the start prompt 'clic'" % path)
		_check(text.contains("Haz clic para comenzar"), "%s says 'Haz clic para comenzar'" % path)


func _test_character_creator_terms() -> void:
	var outfit: Dictionary = CharacterCreatorScript.OUTFIT_FIELDS
	var wardrobe: Dictionary = CharacterCreatorScript.WARDROBE_ROWS
	for field: String in OUTFIT_TERMS:
		var expected: String = OUTFIT_TERMS[field]
		_check(outfit.get(field, "") == expected, "the creator calls %s '%s' (got '%s')" % [field, expected, outfit.get(field, "")])
		_check(wardrobe.get(field, "") == expected, "the wardrobe calls %s '%s' (got '%s')" % [field, expected, wardrobe.get(field, "")])


func _read(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		_failures += 1
		printerr("FAIL: cannot read ", path)
		return ""
	return file.get_as_text()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
