extends SceneTree
## Contextual briefings (T-512, TUT-001..010): which task's briefing is due, and
## that reading one never completes a task that needs a real action.
##
## Run with:
##   godot --headless --path . -s res://game/app/missions/tests/test_mission_briefings.gd


class FakeMilestones:
	extends RefCounted
	var state: Dictionary = {}

	func get_mission_state() -> Dictionary:
		return state

	func set_mission_state(value: Dictionary) -> void:
		state = value


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := MissionManager.new()
	root.add_child(manager)
	await process_frame
	_check(manager.has_method(&"pending_briefing") and manager.has_method(&"acknowledge_briefing"),
		"the manager decides which briefing is due")
	if manager.has_method(&"pending_briefing"):
		await _test_rules(manager)
	manager.free()
	if _failures == 0:
		print("PASS test_mission_briefings")
	else:
		printerr("FAIL test_mission_briefings: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_rules(manager) -> void:
	var walk := _task(&"walk", false)
	var sit := _task(&"sit", false)
	var hit := _task(&"hit", true)
	var deliver := _task(&"deliver", true)
	var read := _task(&"read", true)
	read.set("briefing_only", true)
	var mission := MissionData.new()
	mission.id = &"m_test"
	mission.tasks.assign([walk, sit, hit, deliver])
	var second := MissionData.new()
	second.id = &"m_next"
	second.tasks.assign([read, _task(&"after", false)])
	var chain := MissionChainData.new()
	chain.missions.assign([mission, second])
	manager.configure_chain(chain)
	var milestones := FakeMilestones.new()
	manager.bind({"milestones": milestones})
	manager.start_new_run()

	_check(manager.pending_briefing() == null, "a briefing two tasks ahead waits")
	manager.report(&"event:walk")
	await _frames(2)
	_check(manager.pending_briefing() == hit,
		"the next task's briefing shows before the player starts it (explain the minigame before sitting)")
	manager.acknowledge_briefing(hit)
	await _frames(2)
	_check(manager.get_task_current(&"hit") == 0.0, "reading a briefing never completes a task that needs an action")
	_check(manager.pending_briefing() == null, "a read briefing does not show again")

	var reloaded = MissionManager.new()
	root.add_child(reloaded)
	await process_frame
	reloaded.configure_chain(chain)
	reloaded.bind({"milestones": milestones})
	reloaded.restore_or_bootstrap()
	_check(reloaded.pending_briefing() == null, "a read briefing stays read after saving and loading")
	reloaded.free()

	manager.report(&"event:sit")
	manager.report(&"event:hit")
	await _frames(2)
	_check(manager.pending_briefing() == deliver, "the following briefing shows when its turn comes")
	manager.acknowledge_briefing(deliver)
	manager.report(&"event:deliver")
	await create_timer(1.0).timeout
	await _frames(2)
	_check(manager.get_current_mission() == second, "the chain moves on")
	_check(manager.pending_briefing() == read, "a briefing-only task is due when its mission starts")
	manager.acknowledge_briefing(read)
	await _frames(2)
	_check(manager.get_task_current(&"read") >= 1.0, "reading a briefing-only task completes it")


func _task(id: StringName, with_briefing: bool) -> MissionTaskData:
	var task := MissionTaskData.new()
	task.id = id
	task.text = String(id)
	task.fact = StringName("event:%s" % id)
	if with_briefing:
		task.briefing_steps.assign([{"target": &"reticle", "title": "Prueba", "body": "Prueba", "accent": Color.WHITE}])
	return task


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_briefings: %s" % message)
