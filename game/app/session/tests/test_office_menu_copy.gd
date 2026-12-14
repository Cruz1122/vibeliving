extends SceneTree
## Office computer menu copy built by the session (T-315).
##
## - The tool effect line uses the es-CO decimal comma ("×2,5").
## - The admin hint and the dialog caption make the same, single promise about Operaciones.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_menu_copy.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const OFFICE_ACTIONS := preload("res://game/presentation/office/scripts/office_actions.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = "user://office_menu_copy_%d.save" % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")

	var tier := ToolTierData.new()
	tier.work_factor = 2.5
	tier.zone_factor = 1.2
	_check(flow._tool_effect_text(tier) == "Avance ×2,5 · zona +20%", "effect line uses a decimal comma (got '%s')" % flow._tool_effect_text(tier))
	tier.work_factor = 2.0
	tier.zone_factor = 1.0
	_check(flow._tool_effect_text(tier) == "Avance ×2 · zona base", "a whole factor has no decimals (got '%s')" % flow._tool_effect_text(tier))

	var admin: Dictionary = flow._employee_menu_data({"id": &"emp_1", "role": CompanyState.ROLE_ADMINISTRATIVE, "project_id": &""})
	var caption: String = OFFICE_ACTIONS.OPERATIONS_DUTY_CAPTION
	_check(String(admin.hint).contains(caption), "the admin hint repeats the dialog's Operaciones caption (got '%s')" % admin.hint)
	_check(not String(admin.hint).contains("automatiza la nómina"), "no second payroll promise in the hint")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(app.save_path))
	if _failures == 0:
		print("PASS test_office_menu_copy")
	else:
		printerr("FAIL test_office_menu_copy: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
