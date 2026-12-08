extends SceneTree
## The phone flashlight (L): only with a phone equipped, a spot light under the
## player camera, off again when the phone is swapped or put away.
## Drives the real SessionFlow, HUD and viewmodel.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_phone_flashlight.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures: int = 0
var _save_path := "user://phone_flashlight_%d.save" % OS.get_process_id()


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
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var hud: Control = ui.get_node("Hud")
	var view: CanvasLayer = flow._viewmodel
	var camera: Camera3D = flow._player_camera
	view.show()

	var light: SpotLight3D = view.get_flashlight()
	_check(light != null and camera.is_ancestor_of(light), "the light lives under the player camera")
	_check(not light.is_visible_in_tree(), "the light starts off")

	_check(view.get_equipped_item() == &"hands", "hands are equipped")
	_press_l(flow)
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(), "L with empty hands does nothing")

	hud.quick_slot_select_requested.emit(&"phone")
	_check(view.get_equipped_item().begins_with("phone_"), "the phone slot equips a phone")
	_check(not view.is_flashlight_on(), "equipping a phone leaves the light off")
	_press_l(flow)
	_check(view.is_flashlight_on() and light.is_visible_in_tree() and light.light_energy > 0.0,
		"L with a phone turns the light on")
	_check(light.spot_range >= 15.0 and light.spot_angle >= 35.0, "the beam is a wide, phone-torch reach")
	_press_l(flow)
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(), "L again turns it off")

	_press_l(flow)
	_check(view.is_flashlight_on(), "on again")
	hud.quick_slot_select_requested.emit(&"phone")
	_check(view.get_equipped_item() == &"hands" and not view.is_flashlight_on()
		and not light.is_visible_in_tree(), "putting the phone away turns the light off")

	view.equip(&"phone_tier1")
	view.set_flashlight(true)
	view.equip(&"phone_tier2")
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(),
		"swapping to another phone keeps the light off")
	_press_l(flow)
	_check(view.is_flashlight_on(), "L works again on the new phone")
	view.equip(&"speedmin")
	_check(not view.is_flashlight_on(), "swapping to a non-phone item turns it off")
	_press_l(flow)
	_check(not view.is_flashlight_on(), "L with a non-phone item does nothing")

	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_phone_flashlight: L toggles a camera spot light only while a phone is equipped")
	quit(0 if _failures == 0 else 1)


func _press_l(flow: Node) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_L
	event.pressed = true
	flow._input(event)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
