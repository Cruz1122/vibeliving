extends "res://game/app/app_root.gd"

const ORIGINAL_CONSOLE := preload("res://game/world/environment/playtest_assets/waste_station.glb")
const Flow := preload("res://game/app/session/session_flow.gd")
const PHONES := [&"phone_tier1", &"phone_tier2", &"phone_tier3"]

var _playtest_flow: Node


func _ready() -> void:
	save_path = "user://model_playtest.save"
	super._ready()
	_playtest_flow = get_node("SessionFlow")
	_playtest_flow.preview_all_shop_items = true
	_playtest_flow.skip_intro_after_creation = true
	_playtest_flow.waste_station_model = ORIGINAL_CONSOLE
	_playtest_flow.economy.credit(30000, &"model_playtest")
	for item in [&"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3"]:
		_playtest_flow._inventory.purchase(&"ntronix", item, &"freelancer")
	# Every rotatable variant, so the item wheel shows them all (vaper and phone 3 are
	# Startup items in the shop; the playtest buys them as such).
	for item in [&"vaper_nivel_3", &"celular_nivel_2", &"celular_nivel_3"]:
		_playtest_flow._inventory.purchase(&"ntronix", item, &"startup")
	for item in [&"papas", &"speedmin"]:
		for package in 4:
			_playtest_flow._inventory.purchase(&"d2", item, &"freelancer")
	_playtest_flow._begin_play()
	if is_instance_valid(_playtest_flow._cinematic):
		_playtest_flow._finish_story(&"")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_instance_valid(_playtest_flow) or _playtest_flow._view != Flow.View.WORLD:
		return
	var console: DebugConsole = _playtest_flow.get_debug_console()
	if is_instance_valid(console) and console.is_open():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_C:
		_playtest_flow._create_character(true)
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode == KEY_R:
		_playtest_flow.reset_player_position(true)
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode in [KEY_J, KEY_K]:
		_playtest_flow._world.cycle_wardrobe(1 if event.physical_keycode == KEY_K else -1)
		get_viewport().set_input_as_handled()
		return
	var model: CanvasLayer = _playtest_flow._viewmodel
	if event.physical_keycode in [KEY_6, KEY_7, KEY_8]:
		model.toggle_equip(PHONES[event.physical_keycode - KEY_6])
	elif event.physical_keycode == KEY_B:
		model.toggle_equip(&"furniture_box")
	else:
		return
	model.show()
	get_viewport().set_input_as_handled()
