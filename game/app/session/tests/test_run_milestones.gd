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
	record.profile_name = "Ada"
	record.profile_headline = "Vibecoder"
	record.d2_stock = {"sold_units": [0, 7], "next_restock": 6}
	var saved := record.to_save()
	_check(saved["completed_scenes"] == [&"S04"] and saved["completed_help"].is_empty(), "records are unique")

	var loaded := RunMilestones.new()
	_check(loaded.from_save(saved), "a section accepts its own save")
	_check(loaded.to_save() == saved, "the round trip keeps every key")
	_check(loaded.completed_scenes.get_typed_builtin() == TYPE_STRING_NAME, "scenes stay a typed array")
	_check(loaded.get_mission_state() == record.get_mission_state(), "the mission snapshot round-trips")
	_check(loaded.profile_name == "Ada" and loaded.profile_headline == "Vibecoder", "the LinkedOut text round-trips")
	_check(loaded.d2_stock == {"sold_units": [0, 7], "next_restock": 6}, "the D2 shelves round-trip")

	var legacy := RunMilestones.new()
	var helps: Array[StringName] = [&"step_02_linkedout_crews"]
	_check(legacy.from_save({"profile_submitted": false, "completed_help": helps}), "a section from before #154 loads")
	_check(legacy.completed_scenes.is_empty() and legacy.completed_help == helps, "the legacy section restores no scene")
	_check(legacy.profile_name.is_empty() and legacy.profile_headline.is_empty(), "a legacy section has no LinkedOut text")
	_check(legacy.d2_stock.is_empty(), "a legacy section keeps full D2 shelves")

	var without_help := RunMilestones.new()
	_check(without_help.from_save({"profile_submitted": true}), "a section without completed_help loads")
	_check(without_help.profile_submitted and without_help.completed_help.is_empty(), "missing legacy help ids default to empty")
	var string_help := RunMilestones.new()
	_check(string_help.from_save({"profile_submitted": false, "completed_help": ["step_02_linkedout_crews"]}), "String help ids load")
	_check(string_help.completed_help == helps, "String help ids become StringNames")
	_check(not string_help.from_save({}), "an empty section is still rejected")

	var bad_sections: Array[Dictionary] = [
		{"completed_help": helps},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": [&"S04", &"S04"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": [&"S10"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": ["S04"]},
		{"profile_submitted": true, "completed_help": helps, "completed_scenes": &"S04"},
		{"profile_submitted": true, "completed_help": [&"tip", &"tip"]},
		{"profile_submitted": true, "completed_help": ["tip", &"tip"]},
		{"profile_submitted": true, "completed_help": [""]},
		{"profile_submitted": true, "completed_help": helps, "profile_name": 7},
		{"profile_submitted": true, "completed_help": helps, "profile_headline": &"x"},
		{"profile_submitted": true, "completed_help": helps, "d2_stock": []},
		{"profile_submitted": true, "completed_help": helps, "d2_stock": {"sold_units": [0]}},
		{"profile_submitted": true, "completed_help": helps, "d2_stock": {"sold_units": [0, 0], "next_restock": 3}},
		{"profile_submitted": true, "completed_help": helps, "d2_stock": {"sold_units": [-1], "next_restock": 3}},
		{"profile_submitted": true, "completed_help": helps, "d2_stock": {"sold_units": [1], "next_restock": 3.0}},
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
