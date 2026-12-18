extends SceneTree
## The player's mood shows on the protagonist in the cinematics and the wardrobe
## (FaceMood over the bars), never in the stored look: the wardrobe keeps the
## character's own face when it applies the clothes.
## Run: godot --headless --path . -s res://game/app/session/tests/test_player_mood.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SAVE_PATH := "user://player_mood_%d.save"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var vitals: VitalsState = app.get_player_vitals()
	var own_face: Variant = flow._milestones.protagonist_look.get("face")

	for bar: StringName in VitalsState.BAR_IDS:
		vitals.set_bar_value(bar, 0.4)
	_check(flow._mood_look(flow._milestones.protagonist_look) == flow._milestones.protagonist_look, "calm bars leave the look as it is")
	vitals.set_bar_value(&"stress", 0.95)
	var moody: Dictionary = flow._mood_look(flow._milestones.protagonist_look)
	_check(moody.get("face", {}).get("mouth", "") == "grito", "high stress gives the furious face: %s" % [moody.get("face")])
	_check(flow._milestones.protagonist_look.get("face") == own_face, "the stored look keeps its own face")

	flow._create_character(true)
	await process_frame
	var wardrobe := ui.get_node("CharacterCreator") as Control
	_check(wardrobe.get_look().get("face", {}).get("mouth", "") == "grito", "the wardrobe shows the mood")
	wardrobe.confirm()
	await process_frame
	_check(flow._milestones.protagonist_look.get("face") == own_face, "applying the wardrobe keeps the own face: %s" % [flow._milestones.protagonist_look.get("face")])

	app.free()
	await process_frame
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures > 0:
		quit(1)
		return
	print("PASS test_player_mood")
	quit(0)
