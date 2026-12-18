extends SceneTree
## Pure mission-chain state test. Run:
##   godot --headless --path . -s res://game/app/missions/tests/test_mission_state.gd

const CHAIN_PATH := "res://game/content/missions/mission_chain.tres"

var _failures := 0
var _started: Array[StringName] = []
var _finished: Array[StringName] = []
var _tasks: Array[String] = []


func _initialize() -> void:
	var chain: MissionChainData = load(CHAIN_PATH) as MissionChainData
	_check(chain != null, "the chain loads")
	if chain == null:
		_finish()
		return
	var state := MissionState.new()
	_check(state.configure(chain), "the state accepts the chain")
	state.mission_started.connect(_on_started)
	state.mission_finished.connect(_on_finished)
	state.task_changed.connect(_on_task)
	state.start_new(0.0)
	_check(state.get_active_mission_id() == &"m01_first_steps", "a new run starts at the first mission")
	_check(_started == [&"m01_first_steps"], "starting emits mission_started once")

	var values: Dictionary[StringName, float] = {}
	var reader := func(fact: StringName) -> float: return float(values.get(fact, 0.0))
	state.report(&"event:walk_m", 8.0)
	state.report(&"event:look_deg", 120.0)
	state.report(&"event:run_m", 4.0)
	state.report(&"event:jump", 1.0)
	state.report(&"event:interact", 1.0)
	values[&"state:view_inventory"] = 1.0
	state.evaluate(reader, 0.1)
	_check(state.get_task_current(&"move") >= 8.0, "movement progress reaches its target")
	_check(state.get_active_mission_id() == &"m01_first_steps", "a mission stays visible for the minimum time")
	state.evaluate(reader, 1.0)
	_check(state.get_active_mission_id() == &"m02_phone_unemployment", "M01 advances to M02 after the hold")
	_check(_finished == [&"m01_first_steps"], "finishing emits once")
	_check(_started.has(&"m02_phone_unemployment"), "the next mission starts by itself")
	_check(_tasks.size() >= 5, "task progress is reported")
	values[&"state:view_inventory"] = 0.0

	values[&"state:view_phone"] = 1.0
	values[&"state:app:linkedout"] = 1.0
	values[&"state:profile"] = 1.0
	values[&"state:app:chateo"] = 1.0
	values[&"state:contract_active"] = 1.0
	state.evaluate(reader, 2.0)
	_check(state.get_active_mission_id() == &"m04_dashboard_nobody_asked", "M02 advances to the first dashboard")

	values[&"state:view_computer"] = 1.0
	state.report(&"event:work_hit", 3.0)
	state.report(&"event:dashboard_complete")
	state.report(&"event:delivery")
	state.evaluate(reader, 3.0)
	_check(state.get_active_mission_id() == &"m05_sleep_for_the_weak", "the first delivery advances to the night")

	state.report(&"event:tutorial_sleep")
	state.evaluate(reader, 4.0)
	_check(state.get_active_mission_id() == &"m03_basic_consumerism", "day two advances to the consumable")
	_check(state.get_active_mission().tasks[0].id == &"read_bars"
		and state.get_task_current(&"read_bars") == 0.0, "the briefing precedes the Speedmin objectives")
	state.report(&"event:read_vitals_bars")

	values[&"state:focus_product:speedmin"] = 1.0
	state.evaluate(reader, 5.0)
	_check(state.get_task_current(&"read_bars") == 1.0, "acknowledging the briefing completes its task")
	_check(state.get_task_current(&"focus") >= 1.0, "the product focus is latched")
	values[&"state:focus_product:speedmin"] = 0.0
	state.evaluate(reader, 5.1)
	_check(state.get_task_current(&"focus") >= 1.0, "a completed task never goes backwards")
	_check(state.get_active_mission_id() == &"m03_basic_consumerism", "M03 waits for its other tasks")

	values[&"state:inventory:speedmin"] = 1.0
	values[&"state:view_inventory"] = 1.0
	values[&"state:quick_item:speedmin"] = 1.0
	state.report(&"event:consumable:speedmin")
	state.evaluate(reader, 5.5)
	_check(state.get_task_current(&"assign") >= 1.0 and state.get_task_current(&"select") < 1.0,
		"assigning Speedmin to a slot does not count as selecting it")
	_check(state.get_active_mission_id() == &"m03_basic_consumerism", "M03 waits for the slot selection")
	values[&"state:selected_quick_item:speedmin"] = 1.0
	state.evaluate(reader, 6.0)
	_check(state.get_active_mission_id() == &"m07_home_showroom", "the consumable advances to the meeting setup")

	values[&"state:meeting_chairs"] = 1.0
	state.evaluate(reader, 6.5)
	_check(state.get_task_current(&"meeting_chairs") == 1.0 and state.get_task_current(&"meeting_ready") < 1.0,
		"one chair beside the table is half of the chair goal and not a ready table")
	values[&"state:meeting_chairs"] = 2.0
	values[&"state:meeting_ready"] = 1.0
	values[&"state:contract_negotiation"] = 1.0
	state.evaluate(reader, 7.0)
	_check(state.get_active_mission_id() == &"m07_home_showroom", "the meeting setup still waits for sleep")

	values[&"state:view_computer"] = 0.0
	state.report(&"event:meeting_prep_sleep")
	state.evaluate(reader, 8.0)
	_check(state.get_active_mission_id() == &"m06_boss_does_not_love_you", "sleep advances to the booked meeting")
	state.report(&"event:meeting_started")
	state.report(&"event:meeting_finished")
	state.evaluate(reader, 9.0)
	_check(state.get_active_mission_id() == &"m08_dopamine_express", "the finished meeting advances to the phone")

	var saved := state.to_save()
	var restored := MissionState.new()
	_check(restored.configure(chain), "a fresh state accepts the chain")
	_check(restored.restore(saved, 9.0), "the saved mission state restores")
	_check(restored.get_active_mission_id() == &"m08_dopamine_express", "restore keeps the active mission")
	_check(restored.get_task_progress(&"m03_basic_consumerism", &"focus") >= 1.0, "restore keeps task progress")

	var boot := MissionState.new()
	boot.configure(chain)
	var completed: Array[StringName] = []
	for i in 8:
		completed.append(chain.missions[i].id)
	_check(boot.bootstrap(8, completed, 5.0), "an old save bootstraps at a later mission")
	_check(boot.get_active_mission_id() == &"m09_startup_pretend", "bootstrap marks earlier missions done")
	_check(boot.get_completed_missions().size() == 8, "bootstrap keeps the completed list")

	var finished := MissionState.new()
	finished.configure(chain)
	var all_done: Array[StringName] = []
	for mission: MissionData in chain.missions:
		all_done.append(mission.id)
	_check(finished.bootstrap(chain.missions.size(), all_done, 5.0),
		"a finished run bootstraps past the last mission")
	_check(finished.is_chain_finished(), "the finished bootstrap closes the chain")

	var bad := state.to_save()
	bad[MissionState.KEY_ACTIVE] = &"not_a_mission"
	_check(not restored.restore(bad, 6.0), "an unknown active mission is rejected")
	_check(restored.get_active_mission_id() == &"m08_dopamine_express", "a rejected restore changes nothing")
	_check_early_progress(chain)
	_check_v1_0_meeting_setup_snapshot(chain)
	_check_v1_0_mid_m10_snapshot(chain)
	_check_v1_0_future_captured_stage(chain)
	_check_v1_0_finished_chain(chain)
	_finish()


func _missions_before(chain: MissionChainData, id: StringName) -> Array[StringName]:
	var completed: Array[StringName] = []
	for mission: MissionData in chain.missions:
		if mission.id == id:
			break
		completed.append(mission.id)
	return completed


## A v1.0.0 run saved in the middle of M10, with the progress v1.0 latched for
## its tasks and captured ahead for M12/M13 (state:stage read 2 in Startup).
func _check_v1_0_mid_m10_snapshot(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	var snapshot := {
		MissionState.KEY_ACTIVE: &"m10_people_pretending",
		MissionState.KEY_COMPLETED: _missions_before(chain, &"m10_people_pretending"),
		MissionState.KEY_PROGRESS: {
			MissionState.task_key(&"m10_people_pretending", &"assign"): 1.0,
			MissionState.task_key(&"m10_people_pretending", &"daily_table"): 1.0,
			MissionState.task_key(&"m10_people_pretending", &"team"): 1.0,
			MissionState.task_key(&"m12_better_tools_same_vices", &"tool"): 1.0,
			MissionState.task_key(&"m13_enterprise_top_floor", &"enterprise"): 2.0,
		},
		MissionState.KEY_COUNTERS: {&"event:walk_m": 40.0, &"event:delivery": 3.0},
	}
	_check(state.restore(snapshot, 1.0), "a v1.0.0 snapshot taken in the middle of M10 restores")
	var facts: Dictionary[StringName, float] = {}
	var reader := func(fact: StringName) -> float: return facts.get(fact, 0.0)
	state.evaluate(reader, 5.0, true)
	_check(state.get_active_mission_id() == &"m10_people_pretending", "the restored run stays in M10")
	_check(state.get_task_current(&"daily_table") == 1.0 and state.get_task_current(&"assign") == 1.0,
		"unchanged task ids keep their v1.0 progress")
	_check(state.get_task_current(&"team_view") == 0.0 and state.get_task_current(&"seat") == 0.0
		and state.get_task_current(&"project") == 0.0,
		"the latched v1.0 'team' progress does not complete the new team view task")
	_check(state.get_task_progress(&"m13_enterprise_top_floor", &"buy_enterprise") == 0.0,
		"the v1.0 stage index captured for Enterprise does not complete the new purchase task")


## v1.0 captured `state:stage` = 1 for the Startup task while still Freelancer.
func _check_v1_0_future_captured_stage(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	var snapshot := {
		MissionState.KEY_ACTIVE: &"m08_dopamine_express",
		MissionState.KEY_COMPLETED: _missions_before(chain, &"m08_dopamine_express"),
		MissionState.KEY_PROGRESS: {MissionState.task_key(&"m09_startup_pretend", &"startup"): 1.0},
		MissionState.KEY_COUNTERS: {},
	}
	_check(state.restore(snapshot, 1.0), "a v1.0.0 snapshot with future-captured stage progress restores")
	var facts: Dictionary[StringName, float] = {&"state:stage_funds:startup": 1200.0}
	var reader := func(fact: StringName) -> float: return facts.get(fact, 0.0)
	for event: StringName in [&"event:scroll_swipe", &"event:stopify_play"]:
		state.report(event)
	facts[&"state:app:scrolltok"] = 1.0
	facts[&"state:app:stopify"] = 1.0
	state.evaluate(reader, 5.0, true)
	state.evaluate(reader, 7.0, true)
	_check(state.get_active_mission_id() == &"m09_startup_pretend", "the restored run reaches M09")
	_check(state.get_task_current(&"buy_startup") == 0.0, "a Freelancer still has to buy Startup")
	_check(state.get_task_current(&"save_startup") == 1200.0, "the savings task shows the live lucas")


func _check_v1_0_finished_chain(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	var all_done: Array[StringName] = []
	for mission: MissionData in chain.missions:
		all_done.append(mission.id)
	var snapshot := {
		MissionState.KEY_ACTIVE: &"",
		MissionState.KEY_COMPLETED: all_done,
		MissionState.KEY_PROGRESS: {
			MissionState.task_key(&"m06_boss_does_not_love_you", &"win"): 1.0,
			MissionState.task_key(&"m13_enterprise_top_floor", &"delegate"): 1.0,
		},
		MissionState.KEY_COUNTERS: {&"event:ending": 1.0},
	}
	_check(state.restore(snapshot, 1.0) and state.is_chain_finished(), "a finished v1.0.0 chain restores finished")


func _check_early_progress(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	state.start_new()
	var facts: Dictionary[StringName, float] = {
		&"state:view_phone": 1.0, &"state:app:linkedout": 1.0, &"state:profile": 1.0,
		&"state:view_inventory": 1.0,
	}
	var reader := func(fact: StringName) -> float: return facts.get(fact, 0.0)
	state.report(&"event:walk_m", 8.0)
	state.report(&"event:look_deg", 120.0)
	state.report(&"event:run_m", 4.0)
	state.report(&"event:interact")
	state.evaluate(reader, 0.5, true)
	facts.erase(&"state:app:linkedout")
	facts[&"state:app:chateo"] = 1.0
	facts[&"state:contract_active"] = 1.0
	state.evaluate(reader, 1.0, true)
	_check(state.get_active_mission_id() == &"m01_first_steps", "early phone tasks cannot skip the missing jump")
	var saved := state.to_save()
	state.start_new()
	_check(state.restore(saved, 2.0), "early progress survives saving and reloading")
	facts.clear()
	state.report(&"event:jump")
	state.evaluate(reader, 2.0, true)
	_check(state.get_active_mission_id() == &"m02_phone_unemployment"
		and state.get_task_current(&"contract") == 1.0, "the next mission opens with the accepted contract credited")
	state.evaluate(reader, 3.0, true)
	_check(state.get_active_mission_id() == &"m04_dashboard_nobody_asked",
		"the closed phone and previously visited apps do not block the next mission")


## A v1.0.0 run saved in the middle of the meeting setup carries progress keys of
## the retired chair/table tasks. It must restore, and those keys must not
## complete the state goals that replaced them.
func _check_v1_0_meeting_setup_snapshot(chain: MissionChainData) -> void:
	var state := MissionState.new()
	state.configure(chain)
	var completed: Array[StringName] = []
	for mission: MissionData in chain.missions:
		if mission.id == &"m07_home_showroom":
			break
		completed.append(mission.id)
	var snapshot := {
		MissionState.KEY_ACTIVE: &"m07_home_showroom",
		MissionState.KEY_COMPLETED: completed,
		MissionState.KEY_PROGRESS: {
			MissionState.task_key(&"m07_home_showroom", &"chair_one"): 1.0,
			MissionState.task_key(&"m07_home_showroom", &"chair_two"): 1.0,
			MissionState.task_key(&"m07_home_showroom", &"table"): 1.0,
		},
		MissionState.KEY_COUNTERS: {
			&"event:meeting_first_chair_placed": 1.0,
			&"event:meeting_second_chair_placed": 1.0,
			&"event:meeting_table_placed": 1.0,
		},
	}
	_check(state.restore(snapshot, 1.0), "a v1.0.0 snapshot taken during the meeting setup restores")
	var facts: Dictionary[StringName, float] = {}
	var reader := func(fact: StringName) -> float: return facts.get(fact, 0.0)
	state.evaluate(reader, 5.0)
	_check(state.get_active_mission_id() == &"m07_home_showroom"
		and state.get_task_current(&"meeting_chairs") == 0.0 and state.get_task_current(&"meeting_ready") == 0.0,
		"latched v1.0 chair progress does not complete the new goals")
	facts[&"state:meeting_chairs"] = 2.0
	facts[&"state:meeting_ready"] = 1.0
	state.evaluate(reader, 6.0)
	_check(state.get_task_current(&"meeting_chairs") == 2.0 and state.get_task_current(&"meeting_ready") == 1.0,
		"the live furniture completes the goals after loading")


func _on_started(mission: MissionData) -> void:
	_started.append(mission.id)


func _on_finished(mission_id: StringName) -> void:
	_finished.append(mission_id)


func _on_task(mission_id: StringName, task_id: StringName, current: float, target: float, completed: bool) -> void:
	_tasks.append("%s/%s %.0f/%.0f %s" % [mission_id, task_id, current, target, completed])


func _finish() -> void:
	if _failures == 0:
		print("PASS test_mission_state")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_state: %s" % message)
