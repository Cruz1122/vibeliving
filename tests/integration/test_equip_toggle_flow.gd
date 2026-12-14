extends SceneTree
## Pressing the equipped quick slot again puts the item away (empty hands).
## Drives the real SessionFlow, HUD and viewmodel.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_equip_toggle_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures: int = 0
var _save_path := "user://equip_toggle_%d.save" % OS.get_process_id()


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
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	flow.economy.credit(50000, &"equip_toggle_fixture")
	_check(flow._inventory.purchase(&"d2", &"papas", &"freelancer") == &"", "buy a chips packet")
	_check(flow._inventory.purchase(&"ntronix", &"sofa_tres_puestos", &"freelancer") == &"", "buy a sofa")
	var hud: Control = ui.get_node("Hud")
	# New games start with an empty hotbar, so each slot the test presses gets its item first.
	_check(hud.get_quick_slot_ids() == [&"phone", &"vaper", &"papas", &"speedmin"], "the quick slots keep their order")
	flow._assign_quick_item(0, &"phone")
	flow._assign_quick_item(2, &"papas")
	flow._assign_quick_item(3, &"sofa_tres_puestos")
	flow._refresh_quick_inventory()
	var view: CanvasLayer = flow._viewmodel

	hud.quick_slot_select_requested.emit(&"papas")
	_check(view.get_equipped_item() == &"potato_chips", "a slot press equips its item")
	hud.quick_slot_select_requested.emit(&"papas")
	_check(view.get_equipped_item() == &"hands", "the same slot again returns to hands")
	_check(hud.get_selected_quick_slot() == &"", "the HUD selection follows to none")
	_check(flow._inventory.count_owned(&"papas") == 1, "putting the packet away keeps it")
	hud.quick_slot_select_requested.emit(&"papas")
	_check(view.get_equipped_item() == &"potato_chips", "a third press equips it again")
	hud.quick_slot_select_requested.emit(&"phone")
	_check(view.get_equipped_item().begins_with("phone_") and hud.get_selected_quick_slot() == &"phone",
		"a different slot swaps to the phone")
	hud.quick_slot_select_requested.emit(&"phone")
	_check(view.get_equipped_item() == &"hands" and hud.get_selected_quick_slot() == &"",
		"the phone slot toggles back to hands")
	_check(not view.is_phone_ready(), "the raised phone state is reset")

	hud.quick_slot_select_requested.emit(&"speedmin")
	_check(view.get_equipped_item() == &"furniture_box", "the furniture slot carries the box")
	var owned: int = flow._inventory.count_owned(&"sofa_tres_puestos")
	var available: int = flow._inventory.available_units(&"sofa_tres_puestos").size()
	hud.quick_slot_select_requested.emit(&"speedmin")
	_check(view.get_equipped_item() == &"hands", "the furniture slot again puts the box away")
	_check(not flow._is_furnishing(), "placement is cancelled")
	_check(flow._inventory.count_owned(&"sofa_tres_puestos") == owned
		and flow._inventory.available_units(&"sofa_tres_puestos").size() == available,
		"furniture counts are unchanged")

	# Hands slot key (0) never toggles back on.
	hud.quick_slot_select_requested.emit(&"")
	_check(view.get_equipped_item() == &"hands", "the empty selection stays in hands")

	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_equip_toggle_flow: pressing the equipped slot again returns to hands")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
