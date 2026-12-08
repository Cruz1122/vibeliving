extends "res://game/app/app_root.gd"

const ORIGINAL_CONSOLE := preload("res://game/world/environment/playtest_assets/waste_station.glb")
const Flow := preload("res://game/app/session/session_flow.gd")
const PHONES := [&"phone_tier1", &"phone_tier2", &"phone_tier3"]

var _playtest_flow: Node
var _controls: Label


func _ready() -> void:
	save_path = "user://model_playtest.save"
	super._ready()
	_playtest_flow = get_node("SessionFlow")
	_playtest_flow.preview_all_shop_items = true
	_playtest_flow.waste_station_model = ORIGINAL_CONSOLE
	_playtest_flow.economy.credit(30000, &"model_playtest")
	for item in [&"vaper_nivel_1", &"vaper_nivel_2", &"vaper_nivel_3"]:
		_playtest_flow._inventory.purchase(&"ntronix", item, &"freelancer")
	for item in [&"papas", &"speedmin"]:
		for package in 4:
			_playtest_flow._inventory.purchase(&"d2", item, &"freelancer")
	_playtest_flow._begin_play()
	if is_instance_valid(_playtest_flow._cinematic):
		_playtest_flow._finish_story(&"")
	_playtest_flow._help.hide_help()
	_controls = Label.new()
	_controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_controls.offset_left = -580
	_controls.offset_right = -26
	_controls.offset_top = 88
	_controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_controls.add_theme_font_size_override(&"font_size", 24)
	_controls.add_theme_color_override(&"font_outline_color", Color("182126"))
	_controls.add_theme_constant_override(&"outline_size", 6)
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.text = "WASD · Recorrer  |  Shift · Correr  |  E · Interactuar\nMantén E · Guardar mueble  |  I · Inventario  |  Tab · Celular\n0 · Manos libres  |  F · Usar  |  6–8 · Celulares  |  L · Linterna  |  B · Caja\nT · Pantalla  |  J/K · Vestuario  |  R · Volver a la rotonda  |  | · Consola"
	presentation_mount.add_child(_controls)


func _process(_delta: float) -> void:
	if is_instance_valid(_playtest_flow) and is_instance_valid(_controls):
		_controls.visible = _playtest_flow._view == Flow.View.WORLD


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_instance_valid(_playtest_flow) or _playtest_flow._view != Flow.View.WORLD:
		return
	var console: DebugConsole = _playtest_flow.get_debug_console()
	if is_instance_valid(console) and console.is_open():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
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
