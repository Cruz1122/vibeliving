extends SceneTree
## Validation of the `milestones` save section (#154): both shapes load, scenes
## record once, and malformed sections are rejected without changing the state.
##
##   godot --headless --path . -s res://game/app/session/tests/test_run_milestones.gd

const RunMilestones := preload("res://game/app/session/run_milestones.gd")

var _failures := 0


func _initialize() -> void:
	var record := RunMilestones.new()
	_check(record.mark_scene(&"S04"), "the first S04 is recorded")
	_check(not record.mark_scene(&"S04"), "a repeated S04 is not recorded again")
	_check(record.is_aserrador_unlocked(), "S04 unlocks El Aserrador")
	record.profile_submitted = true
	record.set_mission_state({
		"active_mission": &"m03_basic_consumerism",
		"completed_missions": [&"m01_first_steps"],
		"task_progress": {&"m03_basic_consumerism/focus": 1.0},
		"counters": {&"event:walk_m": 8.0},
	})
	var saved := record.to_save()
	_check(saved["completed_scenes"] == [&"S04"] and saved["completed_help"].is_empty(), "records are unique")

	var loaded := RunMilestones.new()
	_check(loaded.from_save(saved), "a section accepts its own save")
	_check(loaded.to_save() == saved, "the round trip keeps every key")
	_check(loaded.completed_scenes.get_typed_builtin() == TYPE_STRING_NAME, "scenes stay a typed array")
	_check(loaded.get_mission_state() == record.get_mission_state(), "the mission snapshot round-trips")

	var legacy := RunMilestones.new()
	var helps: Array[StringName] = [&"step_02_linkedout_crews"]
	_check(legacy.from_save({"profile_submitted": false, "completed_help": helps}), "a section from before #154 loads")
	_check(legacy.completed_scenes.is_empty() and legacy.completed_help == helps, "the legacy section restores no scene")

	var bad_sections: Array[Dictionary] = [
		{"completed_help": helps},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": [&"S04", &"S04"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": [&"S10"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": ["S04"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": &"S04"},
		{"profile_submitted": true, "completed_help": [&"tip", &"tip"]},
	]
	for section: Dictionary in bad_sections:
		_check(not loaded.from_save(section), "a malformed section is rejected: %s" % section)
		_check(loaded.to_save() == saved, "a rejected section changes nothing: %s" % section)

	if _failures == 0:
		print("PASS test_run_milestones")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_run_milestones: %s" % message)
