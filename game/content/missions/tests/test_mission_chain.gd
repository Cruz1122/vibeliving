extends SceneTree
## Content test for the full mission chain. Run:
##   godot --headless --path . -s res://game/content/missions/tests/test_mission_chain.gd

const CHAIN_PATH := "res://game/content/missions/mission_chain.tres"
const EXPECTED_MISSIONS := 14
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
	_check(ids.has(&"m01_first_steps") and ids.has(&"m03_basic_consumerism")
		and ids.has(&"m11_wastestation_dream") and ids.has(&"m14_normality"),
		"the tutorial, shop, arcade and final missions are present")
	_check(chain.missions[0].tasks[0].text == "Muévete con", "the UTF-8 copy survives the .tres")
	_finish()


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
