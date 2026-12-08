extends SceneTree
## Headless proof that SessionFlow connects the graphics intents to the embedded
## OptionsMenu of the title and the pause, not to the menu roots.
## Run: godot --headless --path . -s res://tests/integration/test_options_session_wiring.gd

const MAIN_SCENE_PATH := "res://game/app/app_root.tscn"
const GRAPHICS_INTENTS: Array[StringName] = [
	&"quality_preset_change_requested",
	&"msaa_change_requested",
	&"shadow_distance_change_requested",
	&"shadow_quality_change_requested",
]
const GRAPHICS_SETTERS: Array[StringName] = [
	&"set_quality_preset",
	&"set_msaa",
	&"set_shadow_distance",
	&"set_shadow_quality",
]
const MENU_ROOTS: Array[String] = ["TitleMenu", "PauseMenu"]

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	_check(packed != null, "app_root.tscn loads")
	if packed == null:
		quit(1)
		return
	var app := packed.instantiate()
	root.add_child(app)
	for i in 8:
		await process_frame
	var embedded: Array[Node] = app.find_children("OptionsMenu", "Control", true, false)
	_check(embedded.size() == 2, "the title and the pause embed one OptionsMenu each")
	for root_name: String in MENU_ROOTS:
		var menu_root := app.find_child(root_name, true, false) as Control
		_check(menu_root != null, "SessionFlow mounted %s" % root_name)
		if menu_root == null:
			continue
		var options := menu_root.get_node_or_null("OptionsMenu") as Control
		_check(options != null, "%s keeps its embedded OptionsMenu" % root_name)
		if options == null:
			continue
		for intent: StringName in GRAPHICS_INTENTS:
			_check(not menu_root.has_signal(intent), "%s does not grow %s" % [root_name, intent])
			_check(options.get_signal_connection_list(intent).size() == 1, "SessionFlow connects %s on %s's options" % [intent, root_name])
		for setter: StringName in GRAPHICS_SETTERS:
			_check(options.has_method(setter), "%s's options expose %s" % [root_name, setter])
	app.free()
	await process_frame
	if _failures == 0:
		print("test_options_session_wiring: all checks passed")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
