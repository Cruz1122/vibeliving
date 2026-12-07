extends "res://game/presentation/cinematics/tests/test_intro_cinematic.gd"
## Second half of the intro cinematic tests (#183): sets, R3 rigs, props and fallbacks.
## The checks live in test_intro_cinematic.gd; this file only picks the half.
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_intro_cinematic_stage.gd


func _init() -> void:
	_part = &"stage"
