extends SceneTree

const MAIN := preload("res://game/app/main.tscn")
const MANNEQUIN := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	root.add_child(app)
	await process_frame

	var flow: Node = app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	_check(title.is_visible_in_tree() and flow._view == flow.View.TITLE,
		"the playtest entry scene opens on the title screen")
	_check(flow._player == null and flow._world == null,
		"the playtest waits at the menu before mounting its world")
	_check(flow.preview_all_shop_items, "the menu did not replace the model playtest")

	title.set_save_status(&"NO_SAVE")
	title.set_reduce_motion(true)
	(title.get_node(^"%StartButton") as Button).pressed.emit()
	await create_timer(0.35).timeout
	_check(flow._view == flow.View.CINEMATIC and flow._creator != null,
		"starting from the menu enters the playtest character creator")
	if flow._creator != null:
		flow._confirm_look(MANNEQUIN.normalize(
			{"sex": "female", "top": 2, "bottom": 1, "hair": 2, "skin": 3}
		))
		await process_frame
	_check(flow._view == flow.View.WORLD and flow._player != null,
		"confirming the character starts the playtest world")

	app.free()
	await process_frame
	if _failures == 0:
		print("PASS test_main_title_startup")
	else:
		printerr("FAIL test_main_title_startup: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
