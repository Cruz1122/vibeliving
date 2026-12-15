class_name MissionState
extends RefCounted
## Pure mission-chain state: which mission is active, how far each task is and
## which one-shot events the run has seen. It knows no nodes, no UI and no save
## service, so it can be tested with a fake fact reader.
##
## Facts: `event:*` counters live here (report()); `state:*` facts are read live
## from the session through the reader passed to evaluate().

signal mission_started(mission: MissionData)
signal task_changed(mission_id: StringName, task_id: StringName, current: float, target: float, completed: bool)
signal mission_finished(mission_id: StringName)
signal chain_finished

const MIN_VISIBLE_SECONDS: float = 0.8
const KEY_ACTIVE: StringName = &"active_mission"
const KEY_COMPLETED: StringName = &"completed_missions"
const KEY_PROGRESS: StringName = &"task_progress"
const KEY_COUNTERS: StringName = &"counters"
const EPSILON: float = 0.0001

var _chain: MissionChainData = null
var _active_index: int = -1
var _completed: Array[StringName] = []
var _progress: Dictionary[StringName, float] = {}
var _counters: Dictionary[StringName, float] = {}
var _started_at: float = 0.0


## Installs the chain. Returns false when it has no usable mission.
func configure(chain: MissionChainData) -> bool:
	_chain = chain
	return _is_configured()


func is_configured() -> bool:
	return _is_configured()


## Starts a fresh run at the first mission.
func start_new(now: float = 0.0) -> bool:
	if not _is_configured():
		return false
	_completed.clear()
	_progress.clear()
	_counters.clear()
	_active_index = 0
	_started_at = now
	mission_started.emit(_chain.missions[0])
	return true


## Restores a state produced by to_save(). Returns false without touching the
## current state when the data is not a valid chain snapshot.
func restore(data: Dictionary, now: float = 0.0) -> bool:
	if not _is_configured() or data == null:
		return false
	var active: Variant = data.get(KEY_ACTIVE)
	var completed_raw: Variant = data.get(KEY_COMPLETED)
	var progress_raw: Variant = data.get(KEY_PROGRESS)
	var counters_raw: Variant = data.get(KEY_COUNTERS)
	if not (active is StringName) or not (completed_raw is Array) \
			or not (progress_raw is Dictionary) or not (counters_raw is Dictionary):
		return false
	var completed: Array[StringName] = []
	for id: Variant in completed_raw:
		if not (id is StringName) or (id as StringName).is_empty() or completed.has(id):
			return false
		if _mission_index(id) < 0:
			return false
		completed.append(id)
	var progress: Dictionary[StringName, float] = {}
	for key: Variant in progress_raw:
		if not (key is StringName) or not _is_number(progress_raw[key]):
			return false
		var value: float = float(progress_raw[key])
		if value < 0.0 or not is_finite(value):
			return false
		progress[key] = value
	var counters: Dictionary[StringName, float] = {}
	for key: Variant in counters_raw:
		if not (key is StringName) or not _is_number(counters_raw[key]):
			return false
		var value: float = float(counters_raw[key])
		if value < 0.0 or not is_finite(value):
			return false
		counters[key] = value
	var active_index: int = -1
	if active != &"":
		active_index = _mission_index(active)
		if active_index < 0:
			return false
	elif completed.size() != _chain.missions.size():
		return false
	else:
		active_index = _chain.missions.size()
	_completed = completed
	_progress = progress
	_counters = counters
	_active_index = active_index
	_started_at = now - MIN_VISIBLE_SECONDS
	return true


## Starts at [param index] for an old save without mission state, marking the
## missions before it as already completed.
func bootstrap(index: int, completed_ids: Array[StringName], now: float = 0.0) -> bool:
	if not _is_configured() or index < 0 or index > _chain.missions.size():
		return false
	_completed.clear()
	for id: StringName in completed_ids:
		if _mission_index(id) >= 0 and not _completed.has(id):
			_completed.append(id)
	_progress.clear()
	_counters.clear()
	_active_index = index
	_started_at = now - MIN_VISIBLE_SECONDS
	if index < _chain.missions.size():
		mission_started.emit(_chain.missions[index])
	return true


## Advances only the active mission. In a real run, also records progress for
## later missions so short-lived facts survive until those missions start.
## Returns true when any task, mission or the chain changed.
func evaluate(reader: Callable, now: float = 0.0, capture_future: bool = false) -> bool:
	var mission := get_active_mission()
	if mission == null:
		return false
	var changed := _capture_tasks(mission, reader, true)
	if capture_future:
		for index in range(_active_index + 1, _chain.missions.size()):
			if _capture_tasks(_chain.missions[index], reader, false):
				changed = true
	if _all_tasks_done(mission) and now - _started_at >= MIN_VISIBLE_SECONDS:
		_finish_active(now)
		return true
	return changed


## Seconds until a completed active mission can advance, or -1 while it still
## has unfinished tasks. The manager uses this to schedule its next poll at the
## visibility deadline instead of waiting for the next general poll interval.
func completion_delay(now: float) -> float:
	var mission := get_active_mission()
	if mission == null or not _all_tasks_done(mission):
		return -1.0
	return maxf(0.0, MIN_VISIBLE_SECONDS - (now - _started_at))


func _capture_tasks(mission: MissionData, reader: Callable, announce: bool) -> bool:
	var changed := false
	for task: MissionTaskData in mission.tasks:
		# A non-latching task follows a live value, so recording it ahead of its
		# mission would complete it from a state the player has already left.
		if not task.latch and not announce:
			continue
		var key := task_key(mission.id, task.id)
		var previous: float = float(_progress.get(key, 0.0))
		if previous >= task.target - EPSILON:
			continue
		# Clamped at 0: a debt must not reach the save, whose restore rejects negatives.
		var value := clampf(_value_of(task.fact, reader), 0.0, task.target)
		if task.latch and value <= previous:
			continue
		if not task.latch and is_equal_approx(value, previous):
			continue
		_progress[key] = value
		changed = true
		if announce:
			task_changed.emit(mission.id, task.id, value, task.target, value >= task.target - EPSILON)
	return changed


## Records a one-shot event (`event:*`). Negative amounts are ignored.
func report(event: StringName, amount: float = 1.0) -> void:
	if event.is_empty() or amount <= 0.0 or not is_finite(amount):
		return
	_counters[event] = _counters.get(event, 0.0) + amount


func get_active_mission() -> MissionData:
	if not _is_configured() or _active_index < 0 or _active_index >= _chain.missions.size():
		return null
	return _chain.missions[_active_index]


func get_active_index() -> int:
	return _active_index


func is_chain_finished() -> bool:
	return _is_configured() and _active_index >= _chain.missions.size()


func get_completed_missions() -> Array[StringName]:
	return _completed.duplicate()


func get_active_mission_id() -> StringName:
	var mission := get_active_mission()
	return mission.id if mission != null else &""


## Current value of one task of the active mission (0 when unknown).
func get_task_current(task_id: StringName) -> float:
	var mission := get_active_mission()
	if mission == null:
		return 0.0
	return _progress.get(task_key(mission.id, task_id), 0.0)


func get_task_progress(mission_id: StringName, task_id: StringName) -> float:
	return _progress.get(task_key(mission_id, task_id), 0.0)


func has_counter(event: StringName) -> bool:
	return _counters.has(event)


func get_counter(event: StringName) -> float:
	return _counters.get(event, 0.0)


## Save shape stored inside the run's `milestones` section.
func to_save() -> Dictionary:
	var active := get_active_mission()
	return {
		KEY_ACTIVE: active.id if active != null else &"",
		KEY_COMPLETED: _completed.duplicate(),
		KEY_PROGRESS: _progress.duplicate(),
		KEY_COUNTERS: _counters.duplicate(),
	}


static func task_key(mission_id: StringName, task_id: StringName) -> StringName:
	return StringName("%s/%s" % [mission_id, task_id])


func _finish_active(now: float) -> void:
	var mission: MissionData = _chain.missions[_active_index]
	var finished_id := mission.id
	if not _completed.has(finished_id):
		_completed.append(finished_id)
	mission_finished.emit(finished_id)
	_active_index += 1
	if _active_index >= _chain.missions.size():
		chain_finished.emit()
		return
	_started_at = now
	mission_started.emit(_chain.missions[_active_index])


func _all_tasks_done(mission: MissionData) -> bool:
	for task: MissionTaskData in mission.tasks:
		if _progress.get(task_key(mission.id, task.id), 0.0) < task.target - EPSILON:
			return false
	return true


func _value_of(fact: StringName, reader: Callable) -> float:
	var value: float = _counters.get(fact, 0.0)
	if reader.is_valid():
		value = maxf(value, float(reader.call(fact)))
	return value


func _mission_index(id: StringName) -> int:
	for i in _chain.missions.size():
		if _chain.missions[i].id == id:
			return i
	return -1


func _is_configured() -> bool:
	if _chain == null or _chain.missions.is_empty():
		return false
	for mission: MissionData in _chain.missions:
		if mission == null or mission.id.is_empty() or mission.tasks.is_empty():
			return false
	return true


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT
