extends SceneTree
## Gamepad glyphs on the keycap and the "keys · text" help line.

const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
var _failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var holder := Control.new()
	holder.theme = load("res://game/presentation/theme/vibeliving_theme.tres")
	root.add_child(holder)
	for glyph in ["✕", "○", "□", "△", "Cruceta ↑", "L3"]:
		var cap: Control = KeyCap.make(glyph, 20)
		holder.add_child(cap)
		var min_size: Vector2 = cap.get_combined_minimum_size()
		_check(is_equal_approx(min_size.x, min_size.y), "%s is a square cap" % glyph)
	var wide: Control = KeyCap.make("Options", 20)
	holder.add_child(wide)
	_check(wide.get_combined_minimum_size().x > wide.get_combined_minimum_size().y, "Options is a wide cap")
	var line: VBoxContainer = KeyCap.line("E · Usar  |  L1 / R1 · Casillas\n✕ · Saltar", 18)
	holder.add_child(line)
	_check(line.get_child_count() == 2, "one row per line")
	var first: Node = line.get_child(0)
	_check(first.get_child_count() == 2, "one hint per entry")
	_check(first.get_child(1).get_child_count() == 3, "L1 / R1 gives two caps and the text")
	_check(KeyCap.is_key_entry("□ · Abrir"), "a prompt with a key is a key entry")
	_check(not KeyCap.is_key_entry("Mando conectado"), "a notice is plain text")
	print("test_key_cap_pad: %s" % ("OK" if _failed == 0 else "%d FAIL" % _failed))
	quit(_failed)
