extends SceneTree
## MissionManager evaluates once on the frame after a connected signal and at
## most four times a second otherwise (T-215: P01-016).
##
## Run with:
##   godot --headless --path . -s res://game/app/missions/tests/test_mission_evaluate_rate.gd

const IDLE_FRAMES := 60
const FRAME_SECONDS := 1.0 / 60.0


class CountingState extends MissionState:
	var evaluations := 0

	func evaluate(reader: Callable, now: float = 0.0, capture_future: bool = false) -> bool:
		evaluations += 1
		return super(reader, now, capture_future)


class FakeSession:
	extends Node
	signal view_changed(view: int)


## An app open for a single frame must still be seen, like a test or a quick tap.
class FakePhone:
	extends Control
	var current_app: StringName = &""

	func get_current_app() -> StringName:
		return current_app


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state := CountingState.new()
	var manager := MissionManager.new()
	manager._state = state
	root.add_child(manager)
	var task := MissionTaskData.new()
	task.id = &"walk"
	task.text = "walk"
	task.fact = &"event:walk_m"
	task.target = 100.0
	var mission := MissionData.new()
	mission.id = &"m_rate"
	mission.tasks.assign([task])
	var chain := MissionChainData.new()
	chain.missions.assign([mission])
	manager.configure_chain(chain)
	var session := FakeSession.new()
	root.add_child(session)
	var phone := FakePhone.new()
	root.add_child(phone)
	manager.bind({"session_flow": session, "phone": phone})
	manager.start_new_run()
	manager.set_process(false)

	# The bind marks the state dirty: the first frame evaluates it.
	manager._process(FRAME_SECONDS)
	var settled := state.evaluations
	for frame in IDLE_FRAMES:
		manager._process(FRAME_SECONDS)
	var idle := state.evaluations - settled
	_check(idle <= 15, "60 idle frames (1 s) evaluate at most 15 times (got %d)" % idle)
	_check(idle >= 3, "time-based facts are still read while idle (got %d)" % idle)

	var before := state.evaluations
	session.view_changed.emit(2)
	_check(state.evaluations == before, "a signal does not evaluate inside its own handler")
	manager._process(FRAME_SECONDS)
	_check(state.evaluations == before + 1, "the frame after a signal evaluates once")
	manager._process(FRAME_SECONDS)
	_check(state.evaluations == before + 1, "the next quiet frame does not evaluate again")

	before = state.evaluations
	manager.report(&"event:walk_m", 100.0)
	manager._process(FRAME_SECONDS)
	_check(state.evaluations == before + 1 and manager.get_task_current(&"walk") >= 100.0,
		"a reported event is evaluated on the next frame")

	session.view_changed.emit(3)  # the phone view
	manager._process(FRAME_SECONDS)
	manager._process(FRAME_SECONDS)
	before = state.evaluations
	phone.current_app = &"linkedout"
	manager._process(FRAME_SECONDS)
	_check(state.evaluations == before + 1, "a phone app opened for one frame is evaluated on that frame")

	manager.free()
	session.free()
	phone.free()
	if _failures == 0:
		print("PASS test_mission_evaluate_rate")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
