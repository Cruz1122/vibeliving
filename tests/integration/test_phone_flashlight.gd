extends SceneTree
## The phone flashlight, now driven by the Linterna app: a spot light under the player
## camera, off again when the phone is swapped or put away. Drives the real SessionFlow,
## HUD, phone and viewmodel.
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
	# New games start with an empty hotbar, so the phone slot gets its item first.
	_check(hud.get_quick_slot_ids()[0] == &"phone", "the first quick slot is the phone slot")
	flow._assign_quick_item(0, &"phone")
	flow._refresh_quick_inventory()

	var light: SpotLight3D = view.get_flashlight()
	_check(light != null and camera.is_ancestor_of(light), "the light lives under the player camera")
	_check(not light.is_visible_in_tree(), "the light starts off")

	# The API keeps the guard: no phone equipped means no light.
	view.equip(&"hands")
	view.set_flashlight(true)
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(),
		"the light does nothing with empty hands")

	# The app is the only switch now.
	hud.quick_slot_select_requested.emit(&"phone")
	_check(view.get_equipped_item().begins_with("phone_"), "the phone slot equips a phone")
	_toggle_app(flow, true)
	_check(view.is_flashlight_on() and light.is_visible_in_tree() and light.light_energy > 0.0,
		"the Linterna app turns the light on")
	_check(light.spot_range >= 15.0 and light.spot_angle >= 35.0, "the beam is a wide, phone-torch reach")
	_toggle_app(flow, false)
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(), "the app turns it off")

	# The phone state survives closing the phone; putting the phone away turns it off.
	_toggle_app(flow, true)
	_check(view.is_flashlight_on(), "on again")
	_close_phone(flow)
	hud.quick_slot_select_requested.emit(&"phone")
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(),
		"putting the phone away turns the light off")

	# Swapping to another phone keeps it off; the app can turn it on again.
	view.equip(&"phone_tier1")
	view.set_flashlight(true)
	view.equip(&"phone_tier2")
	_check(not view.is_flashlight_on() and not light.is_visible_in_tree(),
		"swapping phones keeps the light off")
	_toggle_app(flow, true)
	_check(view.is_flashlight_on(), "the app works on the new phone")
	_close_phone(flow)
	view.equip(&"speedmin")
	_check(not view.is_flashlight_on(), "swapping to a non-phone item turns it off")
	view.set_flashlight(true)
	_check(not view.is_flashlight_on(), "the API does nothing with a non-phone item")

	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_phone_flashlight: the Linterna app toggles a camera spot light only with a phone")
	quit(0 if _failures == 0 else 1)


func _toggle_app(flow: Node, on: bool) -> void:
	if flow._view != flow.View.PHONE:
		flow._open_phone()
	flow._phone.open_app(&"linterna")
	var app_node: Node = flow._phone._app_node
	if app_node != null and app_node.has_signal(&"flashlight_change_requested"):
		app_node.emit_signal(&"flashlight_change_requested", on)


func _close_phone(flow: Node) -> void:
	if flow._view == flow.View.PHONE:
		flow._phone.request_close()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
