extends SceneTree
## Headless regression test for the world-interaction prompt fallback (T-325, A04-013).
##
## A [WorldInteractable] without authored `prompt_text` must show no prompt and warn, never
## its raw `interactable_id` (`use_furniture_shower`-style snake_case reaching the HUD).
##
## Run with:
##   godot --headless --path . -s res://game/core/interaction/tests/test_world_interactable_prompt.gd

const WorldInteractableScript: GDScript = preload("res://game/core/interaction/world_interactable.gd")

const PLAYER_GROUP: StringName = &"player"
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_empty_prompt_shows_nothing()
	_test_authored_prompt_is_verbatim()
	_test_player_group_name()

	if _failures == 0:
		print("PASS test_world_interactable_prompt")
	else:
		printerr("FAIL test_world_interactable_prompt: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_empty_prompt_shows_nothing() -> void:
	var interactable: WorldInteractable = _spawn(&"use_furniture_shower", "")
	var text: String = interactable.get_prompt_text()
	_check(text.is_empty(), "an interactable without prompt text shows no prompt (got '%s')" % text)
	_check(
		not text.contains(String(interactable.interactable_id)),
		"the prompt never falls back to the raw interactable_id"
	)
	_check(
		not text.contains("_"),
		"the prompt never leaks a snake_case identifier"
	)
	# Reading it again (the controller recomputes the prompt every frame while focused)
	# must stay empty and must not fail.
	_check(interactable.get_prompt_text().is_empty(), "a repeated read stays empty")
	interactable.queue_free()


func _test_authored_prompt_is_verbatim() -> void:
	var interactable: WorldInteractable = _spawn(&"bed", "Dormir")
	_check(interactable.get_prompt_text() == "Dormir", "an authored prompt is returned verbatim")
	interactable.queue_free()


func _test_player_group_name() -> void:
	_check(
		WorldInteractable.PLAYER_GROUP == &"player",
		"the player group the world checks is 'player' (got '%s')" % WorldInteractable.PLAYER_GROUP
	)
	_check(
		WorldInteractable.PLAYER_GROUP == PLAYER_GROUP,
		"the test and the primitive agree on the player group name"
	)


func _spawn(interactable_id: StringName, prompt: String) -> WorldInteractable:
	var interactable: WorldInteractable = WorldInteractableScript.new()
	interactable.interactable_id = interactable_id
	interactable.prompt_text = prompt
	root.add_child(interactable)
	return interactable


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
