extends SceneTree
## Headless test of the mission playground: every mission can be stepped through
## without the session. Run:
##   godot --headless --path . -s res://game/app/missions/tests/test_mission_playground.gd

const SCENE: PackedScene = preload("res://game/app/missions/mission_playground.tscn")

var _failures := 0


func _initialize() -> void:
	var playground: Control = SCENE.instantiate()
	root.add_child(playground)
	await process_frame
	await process_frame
	var manager: MissionManager = playground.get_node("PreviewManager")
	var tracker: MissionTracker = playground.get_node("MissionTracker")
	var info: Label = playground.get_node("Panel/Box/Info")
	_check(manager != null and manager.is_preview(), "the playground enables preview mode")
	_check(tracker.get_title_text() == "Primeros pasos (o eso dicen)", "the playground starts at M01")
	_check(manager.preview_mission_count() == 12, "all 12 missions are available")
	_check(info.text.contains("Misión 1/12"), "the panel shows the mission index (%s)" % info.text)

	manager.preview_task_fraction(0.5)
	await process_frame
	_check(manager.get_task_current(&"move") >= 4.0, "the +25/50%% path fills a task before completing it")
	_check(manager.get_current_mission().id == &"m01_first_steps", "partial progress does not skip the mission")

	manager.preview_complete_mission()
	await create_timer(0.6).timeout
	_check(manager.get_current_mission().id == &"m02_phone_unemployment", "completing a mission advances the chain")
	_check(tracker.get_title_text() == "El teléfono del desempleo", "the tracker follows the next mission")

	manager.preview_goto(11)
	await create_timer(0.6).timeout
	_check(manager.get_current_mission().id == &"m13_enterprise_top_floor", "a direct jump opens the final mission")
	_check(tracker.get_title_text() == "Enterprise: el último piso de la ilusión", "the final mission is visible")
	manager.preview_complete_mission()
	await create_timer(0.6).timeout
	_check(manager.is_chain_finished(), "completing the last mission finishes the chain")
	_check(info.text.begins_with("Cadena completa"), "the panel reports the finished chain")

	manager.preview_reset()
	await create_timer(0.6).timeout
	_check(manager.get_current_mission().id == &"m01_first_steps", "reset returns to M01")
	_check(tracker.get_title_text() == "Primeros pasos (o eso dicen)", "the tracker returns to M01")
	playground.free()
	if _failures == 0:
		print("PASS test_mission_playground")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_playground: %s" % message)
