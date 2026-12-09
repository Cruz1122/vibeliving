extends "res://game/app/app_root.gd"

const ORIGINAL_CONSOLE := preload("res://game/world/environment/playtest_assets/waste_station.glb")
const Flow := preload("res://game/app/session/session_flow.gd")
const PHONES := [&"phone_tier1", &"phone_tier2", &"phone_tier3"]

@export var show_title_menu := false

var _playtest_flow: Node
var _playtest_started := false


## Playtest scenes that extend this one override [method _save_file] and
## [method _after_play_start] instead of copying the seeding below.
func _save_file() -> String:
	return "user://model_playtest.save"


## Runs once the world is mounted and the intro is skipped, before the player
## gets control. Subclasses use it to set up their own scenario.
func _after_play_start() -> void:
	pass


func _ready() -> void:
	save_path = _save_file()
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
	if show_title_menu:
		_playtest_flow.view_changed.connect(_on_playtest_view_changed)
	else:
		_start_playtest()


func _start_playtest() -> void:
	_playtest_flow._begin_play()
	if is_instance_valid(_playtest_flow._cinematic):
		_playtest_flow._finish_story(&"")
	_after_play_start()


func _on_playtest_view_changed(view: int) -> void:
	if view != Flow.View.WORLD or _playtest_started:
		return
	_playtest_started = true
	_after_play_start()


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
