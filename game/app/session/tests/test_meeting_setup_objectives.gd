extends SceneTree
## The m07 setup objectives are state goals: they follow the furniture, not the
## order in which it was moved. A fake furniture set drives the same
## MissionState the session uses, through the live-fact reader shape that
## MissionManager provides.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_meeting_setup_objectives.gd

const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")
const MISSION := &"m07_home_showroom"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Each order ends with the same furniture, so every order must end the same way.
	for order: Array in [
		["chair", "chair", "table"],
		["table", "chair", "chair"],
		["chair", "table", "chair"],
		["desk", "chair", "chair"],
	]:
		_check_order(order)
	_check_goals_are_state_not_events()
	if _failures == 0:
		print("PASS test_meeting_setup_objectives")
	else:
		printerr("FAIL test_meeting_setup_objectives: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_order(order: Array) -> void:
	var label := " -> ".join(order)
	var state := _state_at_meeting_setup()
	var furniture := {"table": false, "chairs": 0}
	var reader := func(fact: StringName) -> float:
		var has_table: bool = furniture["table"]
		var chairs: int = furniture["chairs"] if has_table else 0
		if fact == &"state:meeting_chairs":
			return float(chairs)
		if fact == &"state:meeting_ready":
			return 1.0 if has_table and chairs >= 2 else 0.0
		return 0.0
	var now := 10.0
	for step: String in order:
		if step == "chair":
			furniture["chairs"] += 1
		else:
			furniture["table"] = true
		now += 1.0
		state.evaluate(reader, now)
		var ready: bool = furniture["table"] and furniture["chairs"] >= 2
		_check((state.get_task_current(&"meeting_ready") >= 1.0) == ready,
			"%s: the ready task follows the shared predicate after '%s'" % [label, step])
	_check(state.get_task_current(&"meeting_chairs") == 2.0,
		"%s: both chairs are counted whatever moved last" % label)
	_check(state.get_task_current(&"meeting_ready") == 1.0, "%s: the setup is complete" % label)
	furniture["chairs"] = 0
	state.evaluate(reader, now + 1.0)
	_check(state.get_task_current(&"meeting_chairs") == 2.0, "%s: completed goals are not undone" % label)


func _check_goals_are_state_not_events() -> void:
	for mission: MissionData in CHAIN.missions:
		if mission.id != MISSION:
			continue
		for task: MissionTaskData in mission.tasks:
			_check(task.fact not in [&"event:meeting_first_chair_placed", &"event:meeting_second_chair_placed",
					&"event:meeting_table_placed"], "m07 task %s has no meeting placement event" % task.id)


func _state_at_meeting_setup() -> MissionState:
	var state := MissionState.new()
	state.configure(CHAIN)
	var completed: Array[StringName] = []
	for mission: MissionData in CHAIN.missions:
		if mission.id == MISSION:
			break
		completed.append(mission.id)
	state.bootstrap(completed.size(), completed, 0.0)
	return state


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
