extends SceneTree
## Regression test: the D2 shelf price prompt follows the company stage (T-416).
##
## Promoting charges the fee (which relabels the shelves) before the stage changes, so the
## shelves must be relabelled once the new stage is configured. Otherwise Startup prompts the
## Freelancer Speedmin price while the purchase charges the Startup one.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_stage_shop_labels.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _save_path := "user://stage_shop_labels_%d.save" % OS.get_process_id()
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	if intro != null:
		intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.economy.credit(50000, &"stage_shop_labels_test")

	var shelf := _shelf(flow._world, &"speedmin")
	_check(shelf != null, "the D2 Speedmin shelf is interactable")
	if shelf != null:
		_check(shelf.prompt_price == 70, "Freelancer prompts the Freelancer price (got %d)" % shelf.prompt_price)
		flow._open_office(&"startup")
		_check(flow.progression.get_stage() == &"startup", "the company reached Startup")
		_check(shelf.prompt_price == 240, "Startup prompts the Startup price (got %d)" % shelf.prompt_price)

	app.queue_free()
	await process_frame
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if _failures == 0:
		print("PASS test_stage_shop_labels")
	else:
		printerr("FAIL test_stage_shop_labels: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _shelf(world: Node, product: StringName) -> WorldInteractable:
	for target: Node in world.get_tree().get_nodes_in_group(&"playtest_shop_product"):
		if world.is_ancestor_of(target) and target.get_meta(&"shop_id", &"") == &"d2" \
				and target.get_meta(&"product_id", &"") == product:
			return target as WorldInteractable
	return null


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
