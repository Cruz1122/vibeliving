extends SceneTree
## Content test for the full mission chain. Run:
##   godot --headless --path . -s res://game/content/missions/tests/test_mission_chain.gd

const CHAIN_PATH := "res://game/content/missions/mission_chain.tres"
const EXPECTED_MISSIONS := 12
## The chain follows the real play order: intro loop, first meeting, phone,
## Startup and Enterprise. The ids kept their old names where the save needed it.
const EXPECTED_ORDER: Array[StringName] = [
	&"m01_first_steps", &"m02_phone_unemployment", &"m04_dashboard_nobody_asked",
	&"m05_sleep_for_the_weak", &"m03_basic_consumerism", &"m07_home_showroom",
	&"m06_boss_does_not_love_you", &"m08_dopamine_express", &"m09_startup_pretend",
	&"m10_people_pretending", &"m12_better_tools_same_vices",
	&"m13_enterprise_top_floor",
]
const SPOILERS: PackedStringArray = [
	"admiria", "14 días", "14 dias", "catorce", "epílogo", "epilogo",
	"créditos", "creditos", "cuenta regresiva",
]

var _failures := 0


func _initialize() -> void:
	var chain: MissionChainData = load(CHAIN_PATH) as MissionChainData
	_check(chain != null, "the mission chain loads")
	if chain == null:
		_finish()
		return
	_check(chain.missions.size() == EXPECTED_MISSIONS,
		"the chain has %d missions (got %d)" % [EXPECTED_MISSIONS, chain.missions.size()])
	var ids: Dictionary[StringName, bool] = {}
	for mission: MissionData in chain.missions:
		_check(mission != null, "every mission is a MissionData")
		if mission == null:
			continue
		_check(not mission.id.is_empty(), "mission id is not empty")
		_check(not ids.has(mission.id), "mission id '%s' is unique" % mission.id)
		ids[mission.id] = true
		_check(not mission.title.is_empty(), "%s has a title" % mission.id)
		_check(not mission.tasks.is_empty(), "%s has tasks" % mission.id)
		_check(not _has_spoiler(mission.title), "%s title has no ending spoiler" % mission.id)
		var task_ids: Dictionary[StringName, bool] = {}
		for task: MissionTaskData in mission.tasks:
			_check(task != null and not task.id.is_empty(), "%s: every task has an id" % mission.id)
			if task == null:
				continue
			_check(not task_ids.has(task.id), "%s: task id '%s' is unique" % [mission.id, task.id])
			task_ids[task.id] = true
			_check(not task.text.is_empty(), "%s/%s has text" % [mission.id, task.id])
			_check(not task.fact.is_empty(), "%s/%s has a fact" % [mission.id, task.id])
			_check(task.target > 0.0, "%s/%s target is positive" % [mission.id, task.id])
			_check(not _has_spoiler(task.text), "%s/%s has no ending spoiler" % [mission.id, task.id])
			for action: StringName in task.key_actions:
				_check(InputMap.has_action(action), "%s/%s uses real InputMap action '%s'" % [mission.id, task.id, action])
	var order: Array[StringName] = []
	for mission: MissionData in chain.missions:
		order.append(mission.id)
	_check(order == EXPECTED_ORDER, "the chain follows the play order")
	_check(ids.has(&"m01_first_steps") and ids.has(&"m03_basic_consumerism")
		and ids.has(&"m13_enterprise_top_floor"),
		"the tutorial, consumable and final missions are present")
	_check(_task_fact(chain, &"m02_phone_unemployment", &"messages") == &"state:app:chateo",
		"the first offer lives in Mensajes, not Crews")
	_check(_task_fact(chain, &"m10_people_pretending", &"team") == &"state:app:crews",
		"the team view lives in Crews")
	_check(_task_fact(chain, &"m07_home_showroom", &"offer") == &"state:contract_negotiation",
		"the second offer waits for its meeting")
	_check(_task_facts(chain, &"m03_basic_consumerism") == [
			&"event:read_vitals_bars",
			&"state:focus_product:speedmin", &"state:inventory:speedmin", &"state:view_inventory",
			&"state:quick_item:speedmin", &"state:selected_quick_item:speedmin",
			&"event:consumable:speedmin",
		], "M03 explains the bars, then buys, assigns, selects and consumes Speedmin in order")
	_check(_task_keys(chain, &"m03_basic_consumerism", &"open_inventory") == [&"inventory"],
		"opening the inventory shows the inventory keycap")
	_check(_task_fact(chain, &"m05_sleep_for_the_weak", &"sleep_after_delivery") == &"event:tutorial_sleep",
		"the tutorial sleep task waits for the bed action")
	_check(_task_fact(chain, &"m07_home_showroom", &"sleep_before_meeting") == &"event:meeting_prep_sleep",
		"the booked meeting sleep task waits for the bed action")
	_check(_task_fact(chain, &"m07_home_showroom", &"meeting_chairs") == &"state:meeting_chairs"
		and _task_target(chain, &"m07_home_showroom", &"meeting_chairs") == 2.0,
		"the chair task counts chairs that serve the best table, out of two")
	_check(_task_fact(chain, &"m07_home_showroom", &"meeting_ready") == &"state:meeting_ready",
		"the setup task waits for the shared meeting-ready predicate")
	_check(_task_keys(chain, &"m07_home_showroom", &"meeting_chairs") == [&"interact", &"use_item"],
		"the chair task shows the pick up and place keys")
	for gone: StringName in [&"chair_one", &"chair_two", &"table"]:
		_check(_task_fact(chain, &"m07_home_showroom", gone) == &"",
			"the v1.0 task id %s is retired so latched v1.0 progress cannot complete the new goals" % gone)
	_check(not _task_text(chain, &"m07_home_showroom", &"meeting_chairs").contains("(")
		and _task_text(chain, &"m07_home_showroom", &"meeting_chairs").contains("sillas"),
		"the chair copy names the furniture and leaves the counter to the tracker")
	_check(_task_fact(chain, &"m06_boss_does_not_love_you", &"start") == &"event:meeting_started",
		"sitting down starts the client meeting")
	_check(_task_fact(chain, &"m06_boss_does_not_love_you", &"win") == &"event:meeting_won",
		"the client meeting ends when the negotiation is won")
	_check(chain.missions[6].tasks.size() == 2, "m06 only asks for the meeting and its result")
	for forbidden: StringName in [&"state:inventory:pouf", &"state:placed:wastestation",
			&"state:inventory:vaper_nivel_1", &"event:vaper", &"event:arcade_play"]:
		for mission: MissionData in chain.missions:
			for task: MissionTaskData in mission.tasks:
				_check(task.fact != forbidden, "%s does not block on optional leisure '%s'" % [mission.id, forbidden])
	_check(chain.missions[0].tasks[0].text == "Muévete con", "the UTF-8 copy survives the .tres")
	_finish()


func _task_fact(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> StringName:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.fact
	return &""


func _task_target(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> float:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.target
	return 0.0


func _task_text(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> String:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.text
	return ""


func _task_facts(chain: MissionChainData, mission_id: StringName) -> Array[StringName]:
	var facts: Array[StringName] = []
	for mission: MissionData in chain.missions:
		if mission.id == mission_id:
			for task: MissionTaskData in mission.tasks:
				facts.append(task.fact)
	return facts


func _task_keys(chain: MissionChainData, mission_id: StringName, task_id: StringName) -> Array[StringName]:
	for mission: MissionData in chain.missions:
		if mission.id != mission_id:
			continue
		for task: MissionTaskData in mission.tasks:
			if task.id == task_id:
				return task.key_actions
	return []


func _has_spoiler(text: String) -> bool:
	var lower := text.to_lower()
	for word: String in SPOILERS:
		if lower.contains(word):
			return true
	return false


func _finish() -> void:
	if _failures == 0:
		print("PASS test_mission_chain")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_chain: %s" % message)
