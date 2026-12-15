class_name MissionManager
extends Node
## Composition-side owner of the objective chain. It binds the real session
## objects to MissionState, translates their signals/state into mission facts and
## mirrors the mutable state into the run's `milestones` save section. It never
## draws and never reads presentation internals: SessionFlow injects every node.
##
## It is a regular child of SessionFlow, not an autoload (ADR-0001).

signal mission_started(mission: MissionData)
signal task_changed(mission_id: StringName, task_id: StringName, current: float, target: float, completed: bool)
signal mission_finished(mission_id: StringName)
signal chain_finished
## The long-term goal shown after the chain appeared, moved to a new day, or
## ended ([param goal] is null). See [method get_long_term_goal].
signal goal_changed(goal: MissionData)

const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")
## Kept in sync with SessionFlow.View. The manager only needs the few views it
## observes; adding a view there does not change these numbers.
const VIEW_WORLD: int = 2
const VIEW_PHONE: int = 3
const VIEW_COMPUTER: int = 4
const VIEW_INVENTORY: int = 10
const VIEW_MEETING: int = 9
## Kinds of parametric facts cached in [member _fact_args].
const FACT_ARG_NONE: int = 0
const FACT_ARG_STAGE: int = 1
const FACT_ARG_TIER: int = 2
const FACT_ARG_FUNDS: int = 3
const STAGE_AT_LEAST_PREFIX := "state:stage_at_least:"
const STAGE_FUNDS_PREFIX := "state:stage_funds:"
const TOOL_TIER_AT_LEAST_PREFIX := "state:tool_tier_at_least:"
## Runtime goal of the Enterprise stretch (A30-015). It counts the days held and
## names no ending or countdown (TUT-010, TUT-012).
## Polled `state:*` facts change without a signal; they are read at most this often (P01-016).
const EVALUATE_INTERVAL := 0.25
const ENTERPRISE_GOAL_ID: StringName = &"enterprise_goal"
const ENTERPRISE_GOAL_TITLE := "Enterprise: sostener la empresa"
const ENTERPRISE_GOAL_TEXT := "Día %d en Enterprise. Paga la nómina en la Caja de nómina y entrega los proyectos"

var _state := MissionState.new()
## Set by every connected signal and public mutator: the next frame evaluates.
var _dirty := true
var _since_evaluate := 0.0
var _last_volatile: Array = []
var _chain: MissionChainData = CHAIN
var _connections: Array[Dictionary] = []
var _current_view: int = -1
## Playground mode: facts are simulated here instead of read from the session.
var _preview := false
var _preview_facts: Dictionary[StringName, float] = {}
## Unknown `state:*` names already warned, so a content typo logs once, not per frame.
var _warned_facts: Dictionary[StringName, bool] = {}
## Parsed `(kind, value)` of each fact name seen, so polling a parametric fact such
## as `state:stage_at_least:startup` builds no strings after the first read.
var _fact_args: Dictionary[StringName, Vector2i] = {}
var _briefing_keys: Dictionary[MissionTaskData, StringName] = {}
## Built on first use; never part of the chain, so it is never saved and a
## finished v1.0 save restores without a new mission id.
var _goal: MissionData = null

var _session_flow: Object = null
var _player: FpsController = null
var _hud: Control = null
var _phone: Control = null
var _inventory: ShopInventory = null
var _economy: EconomyState = null
var _consumables: ConsumablesInventory = null
var _contracts: ContractsState = null
var _appointments: Appointments = null
var _vibecoding: VibecodingSession = null
var _company: CompanyState = null
var _progression: CompanyProgression = null
var _clock: GameClock = null
var _attributes: ProtagonistAttributes = null
var _milestones: Object = null
var _daily_meetings: DailyMeetings = null
var _policies: EnterprisePolicies = null
var _wellbeing: WellbeingCycle = null
var _waste_screen: Control = null


func _ready() -> void:
	_state.mission_started.connect(_on_state_mission_started)
	_state.task_changed.connect(_on_state_task_changed)
	_state.mission_finished.connect(_on_state_mission_finished)
	_state.chain_finished.connect(_on_state_chain_finished)
	if not _state.is_configured():
		_state.configure(_chain)


## Replaces the chain (tests and the playground).
func configure_chain(chain: MissionChainData) -> bool:
	_dirty = true
	_chain = chain
	return _state.configure(chain)


## Injects the session objects and connects their public signals. Calling it
## again first disconnects the previous run, so a reload never leaves stale
## connections.
func bind(context: Dictionary) -> void:
	_dirty = true
	_unbind()
	_session_flow = context.get("session_flow")
	_player = context.get("player") as FpsController
	_hud = context.get("hud") as Control
	_phone = context.get("phone") as Control
	_inventory = context.get("inventory") as ShopInventory
	_economy = context.get("economy") as EconomyState
	_consumables = context.get("consumables") as ConsumablesInventory
	_contracts = context.get("contracts") as ContractsState
	_appointments = context.get("appointments") as Appointments
	_vibecoding = context.get("vibecoding") as VibecodingSession
	_company = context.get("company") as CompanyState
	_progression = context.get("progression") as CompanyProgression
	_clock = context.get("clock") as GameClock
	_attributes = context.get("attributes") as ProtagonistAttributes
	_milestones = context.get("milestones")
	_daily_meetings = context.get("daily_meetings") as DailyMeetings
	_policies = context.get("policies") as EnterprisePolicies
	_wellbeing = context.get("wellbeing") as WellbeingCycle
	_waste_screen = context.get("waste_screen") as Control
	_current_view = -1
	_connect_context()
	set_process(true)


func unbind() -> void:
	_unbind()
	set_process(false)


func start_new_run() -> void:
	_dirty = true
	_state.start_new(_now())
	_persist()


## Restores the save state, or starts at a sensible mission for an old save that
## predates the mission system.
func restore_or_bootstrap() -> void:
	_dirty = true
	var saved: Dictionary = {}
	if _milestones != null and _milestones.has_method(&"get_mission_state"):
		saved = _milestones.call(&"get_mission_state")
	if not saved.is_empty() and _state.restore(saved, _now()):
		_persist()
		var current := _state.get_active_mission()
		if current != null:
			mission_started.emit(current)
		else:
			_emit_goal()
		return
	var index := _bootstrap_index()
	_state.bootstrap(index, _bootstrap_completed(index), _now())
	_persist()


## Records a game event (`event:*`) for the current mission. Public so tests
## and future composition points can report without touching MissionState.
func report(event: StringName, amount: float = 1.0) -> void:
	_dirty = true
	_state.report(event, amount)
	_persist()


func get_current_mission() -> MissionData:
	return _state.get_active_mission()


func get_task_current(task_id: StringName) -> float:
	return _state.get_task_current(task_id)


func get_task_progress(mission_id: StringName, task_id: StringName) -> float:
	return _state.get_task_progress(mission_id, task_id)


func get_completed_missions() -> Array[StringName]:
	return _state.get_completed_missions()


func is_chain_finished() -> bool:
	return _state.is_chain_finished()


## Goal the tracker shows once the chain is finished: holding Enterprise until
## the ending fires. Null before the chain ends, outside Enterprise, after the
## ending, or without a clock and progression.
func get_long_term_goal() -> MissionData:
	if not _state.is_chain_finished() or _progression == null or _clock == null:
		return null
	if _progression.get_stage() != CompanyProgression.STAGE_ENTERPRISE or _progression.is_ending_triggered():
		return null
	if _goal == null:
		_goal = MissionData.new()
		_goal.id = ENTERPRISE_GOAL_ID
		_goal.title = ENTERPRISE_GOAL_TITLE
		if not _chain.missions.is_empty() and _chain.missions[-1] != null:
			_goal.model_id = _chain.missions[-1].model_id
		var task := MissionTaskData.new()
		task.id = &"hold"
		task.target = 1.0
		_goal.tasks.append(task)
	var days_held := maxi(1, _clock.get_day() - _progression.get_enterprise_day() + 1)
	_goal.tasks[0].text = ENTERPRISE_GOAL_TEXT % days_held
	return _goal


## Briefing due now: the first unfinished task of the active mission, or the
## task right after it, whose briefing the player has not read. Looking one
## task ahead explains a mechanic before the step that starts it (the minigame
## before sitting at the computer). Null when none is due.
func pending_briefing() -> MissionTaskData:
	var mission := _state.get_active_mission()
	if mission == null:
		return null
	var first := -1
	for i in mission.tasks.size():
		if not _is_task_done(mission, mission.tasks[i]):
			first = i
			break
	if first < 0:
		return null
	for i in range(first, mini(first + 2, mission.tasks.size())):
		var task: MissionTaskData = mission.tasks[i]
		if not task.briefing_steps.is_empty() and not _is_task_done(mission, task) \
				and not _state.has_counter(_briefing_counter(mission, task)):
			return task
	return null


## Marks [param task]'s briefing read (saved with the mission counters). Only a
## briefing-only task completes by being read.
func acknowledge_briefing(task: MissionTaskData) -> void:
	_dirty = true
	var mission := _state.get_active_mission()
	if task == null or mission == null:
		return
	_state.report(_briefing_counter(mission, task))
	if task.briefing_only:
		_state.report(task.fact, task.target)
	_persist()


func _is_task_done(mission: MissionData, task: MissionTaskData) -> bool:
	return _state.get_task_progress(mission.id, task.id) >= task.target - MissionState.EPSILON


## Counter that records a read briefing, built once per task: the session asks
## for the due briefing every frame.
func _briefing_counter(mission: MissionData, task: MissionTaskData) -> StringName:
	if not _briefing_keys.has(task):
		_briefing_keys[task] = StringName("event:briefing_read:%s" % MissionState.task_key(mission.id, task.id))
	return _briefing_keys[task]


## Live value of a `state:*` fact as the objectives read it: 0 or 1 for
## milestones, a count or lucas otherwise, 0 for an unknown name. `event:*`
## counters live in MissionState and read 0 here.
func get_fact(fact: StringName) -> float:
	return _read_fact(fact)


# --- Playground (no session) -------------------------------------------------

## Simulates facts instead of reading the session, so a scene can walk the whole
## chain without playing the game.
func enable_preview() -> void:
	_dirty = true
	_preview = true
	_preview_facts.clear()
	set_process(true)


func is_preview() -> bool:
	return _preview


func preview_reset() -> void:
	_dirty = true
	if not _preview:
		return
	_preview_facts.clear()
	_state.start_new(_now())


func preview_goto(index: int) -> void:
	_dirty = true
	if not _preview or index < 0 or index >= _chain.missions.size():
		return
	_preview_facts.clear()
	_state.bootstrap(index, _completed_before(index), _now())


func preview_current_index() -> int:
	return _state.get_active_index()


func preview_mission_count() -> int:
	return _chain.missions.size()


## First task of the active mission that is not done, or null.
func preview_active_task() -> MissionTaskData:
	var mission := _state.get_active_mission()
	if mission == null:
		return null
	for task: MissionTaskData in mission.tasks:
		if _state.get_task_current(task.id) < task.target - MissionState.EPSILON:
			return task
	return null


## Fills the active task up to [param fraction] of its target (0..1).
func preview_task_fraction(fraction: float) -> void:
	_dirty = true
	if not _preview:
		return
	var task := preview_active_task()
	if task == null:
		return
	_preview_facts[task.fact] = maxf(_preview_facts.get(task.fact, 0.0),
		task.target * clampf(fraction, 0.0, 1.0))
	_state.evaluate(_read_fact, _now())


func preview_complete_task() -> void:
	_dirty = true
	if not _preview:
		return
	var task := preview_active_task()
	if task == null:
		return
	_preview_facts[task.fact] = task.target
	_state.evaluate(_read_fact, _now() + MissionState.MIN_VISIBLE_SECONDS + 0.01)


func preview_complete_mission() -> void:
	_dirty = true
	if not _preview:
		return
	var mission := _state.get_active_mission()
	if mission == null:
		return
	for task: MissionTaskData in mission.tasks:
		_preview_facts[task.fact] = task.target
	_state.evaluate(_read_fact, _now() + MissionState.MIN_VISIBLE_SECONDS + 0.01)


func _completed_before(index: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for i in mini(index, _chain.missions.size()):
		ids.append(_chain.missions[i].id)
	return ids


func _process(delta: float) -> void:
	_since_evaluate += delta
	var volatile := _volatile_state()
	if volatile != _last_volatile:
		_last_volatile = volatile
		_dirty = true
	if not _dirty and _since_evaluate < EVALUATE_INTERVAL:
		return
	_dirty = false
	_since_evaluate = 0.0
	var now := _now()
	if _state.evaluate(_read_fact, now, not _preview):
		_persist()
	var completion_delay := _state.completion_delay(now)
	if completion_delay > 0.0 and completion_delay < EVALUATE_INTERVAL:
		_since_evaluate = EVALUATE_INTERVAL - completion_delay


func _mark_dirty() -> void:
	_dirty = true


## Tells the manager that a polled `state:*` fact changed without a signal, such as
## placed furniture, so the next frame evaluates instead of waiting for the interval.
func notify_state_changed() -> void:
	_dirty = true


## States a latched task may see for only a frame or two, so the 0.25 s interval
## alone could miss them: the phone app, the team view, the focused target and the
## selected quick item. Comparing them is far cheaper than reading every fact.
func _volatile_state() -> Array:
	if _preview:
		return []
	var app: StringName = &""
	var team_open := false
	if _phone != null and _current_view == VIEW_PHONE and _phone.has_method(&"get_current_app"):
		app = _phone.get_current_app()
		team_open = _phone.has_method(&"is_team_open") and bool(_phone.call(&"is_team_open"))
	var focus_id := 0
	if _player != null:
		var focus := _player.get_focused_interactable()
		focus_id = focus.get_instance_id() if focus != null else 0
	return [app, team_open, focus_id, _selected_quick_item()]


func _connect_context() -> void:
	if _player != null:
		_connect(_player, &"walked", _on_walked)
		_connect(_player, &"looked", _on_looked)
		_connect(_player, &"jumped", _on_jumped)
		_connect(_player, &"interaction_triggered", _on_interacted)
	if _session_flow != null:
		_connect(_session_flow, &"view_changed", _on_view_changed)
	if _phone != null:
		_connect(_phone, &"scrolltok_swiped", _on_scrolltok_swiped)
		_connect(_phone, &"stopify_play_requested", _on_stopify_play)
	if _consumables != null:
		_connect(_consumables, &"item_used", _on_consumable_used)
	if _vibecoding != null:
		_connect(_vibecoding, &"attempt_resolved", _on_attempt_resolved)
		_connect(_vibecoding, &"session_finished", _on_work_finished)
	if _contracts != null:
		_connect(_contracts, &"delivered", _on_delivered)
	if _company != null:
		_connect(_company, &"staff_project_finished", _on_staff_project_finished)
	if _daily_meetings != null:
		_connect(_daily_meetings, &"meeting_changed", _on_daily_meeting_changed)
	if _policies != null:
		_connect(_policies, &"policy_changed", _on_policy_changed)
	if _wellbeing != null:
		_connect(_wellbeing, &"vaper_used", _on_vaper_used)
	if _waste_screen != null:
		_connect(_waste_screen, &"session_start_requested", _on_arcade_started)
	if _progression != null:
		_connect(_progression, &"ending_triggered", _on_ending_triggered)
	if _clock != null:
		_connect(_clock, &"day_changed", _on_day_changed)


func _unbind() -> void:
	for entry: Dictionary in _connections:
		var object: Variant = entry.get("object")
		var signal_name: StringName = entry.get("signal", &"")
		var callable: Callable = entry.get("callable", Callable())
		if is_instance_valid(object) and object.is_connected(signal_name, callable):
			object.disconnect(signal_name, callable)
	_connections.clear()
	_player = null
	_hud = null
	_phone = null
	_inventory = null
	_economy = null
	_consumables = null
	_contracts = null
	_appointments = null
	_vibecoding = null
	_company = null
	_progression = null
	_clock = null
	_attributes = null
	_milestones = null
	_daily_meetings = null
	_policies = null
	_wellbeing = null
	_waste_screen = null
	_session_flow = null


func _connect(object: Object, signal_name: StringName, callable: Callable) -> void:
	if object == null or not is_instance_valid(object) or not object.has_signal(signal_name):
		return
	_connect_once(object, signal_name, callable)
	# After the handler, so the evaluation on the next frame sees what it reported.
	var arity := _signal_arity(object, signal_name)
	_connect_once(object, signal_name, _mark_dirty.unbind(arity) if arity > 0 else _mark_dirty)


func _connect_once(object: Object, signal_name: StringName, callable: Callable) -> void:
	if not object.is_connected(signal_name, callable):
		object.connect(signal_name, callable)
	_connections.append({"object": object, "signal": signal_name, "callable": callable})


func _signal_arity(object: Object, signal_name: StringName) -> int:
	for info: Dictionary in object.get_signal_list():
		if info.name == signal_name:
			return (info.args as Array).size()
	return 0


func _on_state_mission_started(mission: MissionData) -> void:
	mission_started.emit(mission)
	_persist()


func _on_state_task_changed(mission_id: StringName, task_id: StringName, current: float,
		target: float, completed: bool) -> void:
	task_changed.emit(mission_id, task_id, current, target, completed)


func _on_state_mission_finished(mission_id: StringName) -> void:
	mission_finished.emit(mission_id)
	_persist()


func _on_state_chain_finished() -> void:
	chain_finished.emit()
	_persist()
	_emit_goal()


func _emit_goal() -> void:
	if _state.is_chain_finished():
		goal_changed.emit(get_long_term_goal())


func _on_day_changed(_day: int) -> void:
	_emit_goal()


func _persist() -> void:
	if _milestones != null and _milestones.has_method(&"set_mission_state"):
		_milestones.call(&"set_mission_state", _state.to_save())


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _bootstrap_index() -> int:
	if _progression == null:
		return 0
	if _progression.is_ending_triggered():
		return _chain.missions.size()
	match _progression.get_stage():
		CompanyProgression.STAGE_ENTERPRISE:
			return _mission_index_or(&"m13_enterprise_top_floor")
		CompanyProgression.STAGE_STARTUP:
			return _mission_index_or(&"m09_startup_pretend")
	if _attributes != null and _attributes.get_delivered_contracts() > 0:
		return _mission_index_or(&"m05_sleep_for_the_weak")
	if _contracts != null and not _contracts.get_ids_with_status(ContractsState.STATUS_NEGOTIATION).is_empty():
		return _mission_index_or(&"m07_home_showroom")
	if _contracts != null and not _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).is_empty():
		return _mission_index_or(&"m04_dashboard_nobody_asked")
	if _milestones != null and bool(_milestones.get("profile_submitted")):
		return _mission_index_or(&"m02_phone_unemployment")
	return 0


func _mission_index_or(id: StringName) -> int:
	for i in _chain.missions.size():
		if _chain.missions[i].id == id:
			return i
	return 0


func _bootstrap_completed(index: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for i in mini(index, _chain.missions.size()):
		var mission: MissionData = _chain.missions[i]
		if mission != null:
			ids.append(mission.id)
	return ids


func _on_walked(distance: float) -> void:
	_state.report(&"event:walk_m", distance)
	if _player != null and _player.is_running():
		_state.report(&"event:run_m", distance)


func _on_looked(amount: Vector2) -> void:
	_state.report(&"event:look_deg", rad_to_deg(amount.length()))


func _on_jumped() -> void:
	_state.report(&"event:jump")


func _on_interacted(_id: StringName, _kind: StringName, _target: Node) -> void:
	_state.report(&"event:interact")


func _on_view_changed(view: int) -> void:
	var was_meeting := _current_view == VIEW_MEETING
	_current_view = view
	if not was_meeting and view == VIEW_MEETING:
		_state.report(&"event:meeting_started")
	elif was_meeting and view != VIEW_MEETING and _session_flow != null:
		var result: StringName = &""
		if _session_flow.has_method(&"get_last_meeting_result"):
			result = _session_flow.call(&"get_last_meeting_result")
		if not result.is_empty():
			_state.report(&"event:meeting_finished")
			if result != &"failed":
				_state.report(&"event:meeting_won")


func _on_scrolltok_swiped(_forward: bool) -> void:
	_state.report(&"event:scroll_swipe")


func _on_stopify_play(_index: int) -> void:
	_state.report(&"event:stopify_play")


func _on_consumable_used(item_id: StringName, _remaining: int) -> void:
	_state.report(StringName("event:consumable:%s" % item_id))


func _on_attempt_resolved(hit: bool, _work_added: float) -> void:
	if hit:
		_state.report(&"event:work_hit")


func _on_work_finished(reason: StringName) -> void:
	if reason == VibecodingSession.REASON_COMPLETED:
		_state.report(&"event:dashboard_complete")


func _on_delivered(_id: StringName, _payout: int) -> void:
	_state.report(&"event:delivery")


func _on_staff_project_finished(_project: StringName, _employee: StringName) -> void:
	_state.report(&"event:team_project")


func _on_daily_meeting_changed(_meeting_id: StringName, state: StringName) -> void:
	if state in [DailyMeetings.STATE_ATTENDED, DailyMeetings.STATE_DELEGATED]:
		_state.report(&"event:daily_meeting")
	if state == DailyMeetings.STATE_DELEGATED:
		_state.report(&"event:daily_meeting_delegated")


func _on_policy_changed(_policy_id: StringName, _value: int, enabled: bool) -> void:
	if enabled:
		_state.report(&"event:policy")


func _on_vaper_used(_level: int, _gain: float) -> void:
	_state.report(&"event:vaper")


func _on_arcade_started() -> void:
	_state.report(&"event:arcade_play")


func _on_ending_triggered() -> void:
	_state.report(&"event:ending")
	_emit_goal()


## Live facts (`state:*`) read from the session. Event counters stay in
## MissionState and are merged by MissionState.evaluate().
func _read_fact(fact: StringName) -> float:
	if _preview:
		return float(_preview_facts.get(fact, 0.0))
	if fact == &"state:balance":
		return float(_economy.get_balance()) if _economy != null else 0.0
	if fact == &"state:team_view_open":
		if _phone == null or _current_view != VIEW_PHONE or not _phone.has_method(&"is_team_open"):
			return 0.0
		return 1.0 if bool(_phone.call(&"is_team_open")) else 0.0
	if fact == &"state:seated_employees":
		return float(_company.count_seated_employees()) if _company != null else 0.0
	if fact == &"state:pay_box_funded":
		return 1.0 if _company != null and _company.has_funded_pay_box() else 0.0
	if fact == &"state:development_projects":
		return float(_contracts.count_development_projects()) if _contracts != null else 0.0
	if not _fact_args.has(fact):
		_fact_args[fact] = _parse_fact_arg(fact)
	var arg: Vector2i = _fact_args[fact]
	if arg.x == FACT_ARG_STAGE:
		if arg.y < 0:
			_warn_unknown_fact(fact)
			return 0.0
		return 1.0 if _progression != null and _progression.has_reached(CompanyProgression.STAGES[arg.y]) else 0.0
	if arg.x == FACT_ARG_FUNDS:
		if arg.y < 0:
			_warn_unknown_fact(fact)
			return 0.0
		return _stage_funds(CompanyProgression.STAGES[arg.y])
	if arg.x == FACT_ARG_TIER:
		if arg.y < 0:
			_warn_unknown_fact(fact)
			return 0.0
		return 1.0 if _company != null and _company.get_max_tool_tier() >= arg.y else 0.0
	var text := String(fact)
	if text == "state:view_phone":
		return 1.0 if _current_view == VIEW_PHONE else 0.0
	if text == "state:view_inventory":
		return 1.0 if _current_view == VIEW_INVENTORY else 0.0
	if text == "state:view_computer":
		return 1.0 if _current_view == VIEW_COMPUTER else 0.0
	if text == "state:profile":
		return 1.0 if _milestones != null and bool(_milestones.get("profile_submitted")) else 0.0
	if text == "state:contract_active":
		return 1.0 if _contracts != null and _contracts.get_accepted_day(ContractsState.INTRO_CONTRACT_ID) >= 1 else 0.0
	if text == "state:contract_negotiation":
		return 1.0 if _appointments != null and _appointments.has_booked_meeting() else 0.0
	# An old save may only retain the use event after discarding the empty can.
	# A sip already required owning and equipping the Speedmin from a hotbar slot.
	if fact in [&"state:inventory:speedmin", &"state:quick_item:speedmin", &"state:selected_quick_item:speedmin"] \
			and _state.has_counter(&"event:consumable:speedmin"):
		return 1.0
	if text == "state:meeting_ready":
		if _session_flow == null or not _session_flow.has_method(&"is_meeting_ready"):
			return 0.0
		return 1.0 if bool(_session_flow.call(&"is_meeting_ready")) else 0.0
	if text == "state:meeting_chairs":
		if _session_flow == null or not _session_flow.has_method(&"get_meeting_chair_count"):
			return 0.0
		return float(_session_flow.call(&"get_meeting_chair_count"))
	if text == "state:chairs":
		if _inventory == null:
			return 0.0
		return float(_inventory.count_owned(&"silla") + _inventory.count_owned(&"silla_gaming"))
	if text == "state:daily_seats":
		if _session_flow == null:
			return 0.0
		return float(maxi(_session_flow.get_daily_seat_count(&"startup"), _session_flow.get_daily_seat_count(&"enterprise")))
	if text == "state:startup_stations":
		if _company == null:
			return 0.0
		var startup_stations := 0
		for station: Dictionary in _company.get_stations():
			if String(station.get("room", "")).begins_with("startup_"):
				startup_stations += 1
		return float(startup_stations)
	if text == "state:day":
		return float(_clock.get_day()) if _clock != null else 0.0
	if text == "state:stage":
		if _progression == null:
			return 0.0
		return float(CompanyProgression.STAGES.find(_progression.get_stage()) + 1)
	if text == "state:available_computer":
		if _inventory == null:
			return 0.0
		return 1.0 if _inventory.available_computer() != 0 else 0.0
	if text == "state:stations":
		return float(_company.get_stations().size()) if _company != null else 0.0
	if text == "state:employees":
		return float(_company.get_employees().size()) if _company != null else 0.0
	if text == "state:assigned":
		if _company == null:
			return 0.0
		var assigned := 0
		for employee: Dictionary in _company.get_employees():
			if StringName(employee.get("project_id", &"")) != &"":
				assigned += 1
		return float(assigned)
	if text == "state:coordinators":
		if _company == null:
			return 0.0
		var coordinators := 0
		for employee: Dictionary in _company.get_employees():
			if employee.get("role", &"") == CompanyState.ROLE_COORDINATION:
				coordinators += 1
		return float(coordinators)
	if text == "state:tool_tier":
		if _company == null:
			return 0.0
		var tier := 0
		for station: Dictionary in _company.get_stations():
			tier = maxi(tier, int(station.get("tier", 0)))
		return float(tier)
	if text == "state:ending":
		return 1.0 if _progression != null and _progression.is_ending_triggered() else 0.0
	if text.begins_with("state:app:"):
		if _phone == null or _current_view != VIEW_PHONE:
			return 0.0
		var app_id := StringName(text.trim_prefix("state:app:"))
		if app_id == &"crews":
			app_id = _phone.team_app
		return 1.0 if _phone.get_current_app() == app_id else 0.0
	if text.begins_with("state:focus_product:"):
		if _player == null:
			return 0.0
		var target := _player.get_focused_interactable()
		if target == null:
			return 0.0
		var product_id := StringName(target.get_meta(&"product_id", &""))
		return 1.0 if product_id == StringName(text.trim_prefix("state:focus_product:")) else 0.0
	if text.begins_with("state:inventory:"):
		if _inventory == null:
			return 0.0
		return float(_inventory.count_owned(StringName(text.trim_prefix("state:inventory:"))))
	if text.begins_with("state:placed:"):
		if _inventory == null:
			return 0.0
		return 1.0 if _inventory.is_product_placed(StringName(text.trim_prefix("state:placed:"))) else 0.0
	if text.begins_with("state:quick_item:"):
		var assigned := StringName(text.trim_prefix("state:quick_item:"))
		if _inventory == null or assigned.is_empty():
			return 0.0
		return 1.0 if _inventory.quick_items().has(assigned) else 0.0
	if text.begins_with("state:selected_quick_item:"):
		var selected := StringName(text.trim_prefix("state:selected_quick_item:"))
		return 1.0 if not selected.is_empty() and _selected_quick_item() == selected else 0.0
	if text.begins_with("state:"):
		_warn_unknown_fact(fact)
	return 0.0


## `(kind, value)` of a parametric fact: the stage index or tool tier it asks for,
## -1 when the argument is not valid, or FACT_ARG_NONE for any other fact.
func _parse_fact_arg(fact: StringName) -> Vector2i:
	var text := String(fact)
	if text.begins_with(STAGE_AT_LEAST_PREFIX):
		var stage := StringName(text.trim_prefix(STAGE_AT_LEAST_PREFIX))
		return Vector2i(FACT_ARG_STAGE, CompanyProgression.STAGES.find(stage))
	if text.begins_with(STAGE_FUNDS_PREFIX):
		var funded := StringName(text.trim_prefix(STAGE_FUNDS_PREFIX))
		var index := CompanyProgression.STAGES.find(funded)
		return Vector2i(FACT_ARG_FUNDS, index if CompanyProgression.STAGE_FEES.has(funded) else -1)
	if text.begins_with(TOOL_TIER_AT_LEAST_PREFIX):
		var tier := text.trim_prefix(TOOL_TIER_AT_LEAST_PREFIX)
		return Vector2i(FACT_ARG_TIER, int(tier) if tier.is_valid_int() and int(tier) >= 0 else -1)
	return Vector2i(FACT_ARG_NONE, 0)


## Lucas saved toward buying [param stage]: the balance (never below 0) until
## the stage is bought, then its full fee, so a savings task met by an earlier
## purchase never asks for the money again.
func _stage_funds(stage: StringName) -> float:
	if _progression != null and _progression.has_reached(stage):
		return float(CompanyProgression.STAGE_FEES[stage])
	return maxf(float(_economy.get_balance()), 0.0) if _economy != null else 0.0


func _warn_unknown_fact(fact: StringName) -> void:
	if _warned_facts.has(fact):
		return
	_warned_facts[fact] = true
	push_warning("MissionManager: unknown mission fact '%s' reads 0." % fact)


## Product in the selected quick slot. HUD slot ids name positions, not what they
## hold: the slot's index maps into ShopInventory.quick_items().
func _selected_quick_item() -> StringName:
	if _hud == null or _inventory == null:
		return &""
	var slots: Array[StringName] = _hud.get_quick_slot_ids()
	var index := slots.find(_hud.get_selected_quick_slot())
	var items := _inventory.quick_items()
	return items[index] if index >= 0 and index < items.size() else &""
