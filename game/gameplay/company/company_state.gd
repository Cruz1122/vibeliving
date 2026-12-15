class_name CompanyState
extends RefCounted
## Stations, tool subscriptions and staff of one save game (#118, #119, #166).
##
## One object owns the day settlement, so payroll is always charged before the
## tool renewals whatever order the app connects signals in (ECO-010, OQ-01).
## Money moves only through the injected `EconomyState`, project work only
## through the injected `ContractsState`, and stage locks come from the
## injected `CompanyProgression`.
##
## Every employee owns an independent [EmployeeState] with the same four
## well-being bars as the player (#166): the bars, experience and daily quality
## effect live there, not in shared dictionaries.

## Something the team view shows changed: a station, a tool, a hire, an
## assignment, a status. Listeners read the `get_*` methods again.
signal team_changed
## The last hire left after the second day in a row with a negative balance.
## The work already done stays in the project and the station is free again.
signal employee_resigned(employee_id: StringName)
signal staff_project_finished(project_id: StringName, employee_id: StringName)
signal employee_startled(employee_id: StringName)

## Content tiers indexed by tier: 0 is contingency, 1 to 4 are levels I to IV.
const TOOL_TIERS: Array[ToolTierData] = [
	preload("res://game/content/balance/tools/tool_tier_0_contingency.tres"),
	preload("res://game/content/balance/tools/tool_tier_1_optical_studio.tres"),
	preload("res://game/content/balance/tools/tool_tier_2_openvibe.tres"),
	preload("res://game/content/balance/tools/tool_tier_3_vibex.tres"),
	preload("res://game/content/balance/tools/tool_tier_4_pointer_clawd.tres"),
]
const CONTINGENCY_TIER: int = 0
const BASE_TIER: int = 1
const RENEWAL_DAYS: int = 5
## Computer tiers indexed from basic laptop (tier 1) to high-end tower (tier 4) (VIB-022, OQ-19).
const COMPUTER_TIERS: Array[ComputerTierData] = [
	preload("res://game/content/balance/computers/computer_tier_1_basic_laptop.tres"),
	preload("res://game/content/balance/computers/computer_tier_2_desktop.tres"),
	preload("res://game/content/balance/computers/computer_tier_3_workstation.tres"),
	preload("res://game/content/balance/computers/computer_tier_4_high_end_tower.tres"),
]
const DEFAULT_COMPUTER_TIER: int = 1

## Candidate presets (EMP-004, OQ-36).
const ARCHETYPES: Array[EmployeeArchetypeData] = [
	preload("res://game/content/balance/employees/employee_junior_entusiasta.tres"),
	preload("res://game/content/balance/employees/employee_coordinador_reuniones.tres"),
	preload("res://game/content/balance/employees/employee_experto_parecer_productivo.tres"),
	preload("res://game/content/balance/employees/employee_senior_agotado.tres"),
]
## Stage that first offers each level (OQ-36): seniors only from Enterprise.
const LEVEL_STAGES: Dictionary[StringName, StringName] = {
	&"junior": &"startup",
	&"intermediate": &"startup",
	&"senior": &"enterprise",
}
const CANDIDATES_PER_DAY: int = 3
## Seeded candidate variation (A06-021): when a run seed is set, each daily
## candidate gets a distinct Spanish first name and +/-10 % attribute jitter
## deterministic from (run_seed, day, slot).
const CANDIDATE_SEED_STRIDE: int = 1000003
const CANDIDATE_SLOT_STRIDE: int = 97
const CANDIDATE_ATTRIBUTE_JITTER: float = 0.10
const CANDIDATE_ATTRIBUTE_MIN: float = 0.05
const CANDIDATE_ATTRIBUTE_MAX: float = 1.0
const CANDIDATE_NAMES: PackedStringArray = [
	"Sofía", "Mateo", "Valentina", "Lucas", "Camila", "Santiago",
	"Lucía", "Nicolás", "Martina", "Sebastián", "Paula", "Andrés",
	"Elena", "Diego", "Valeria", "Tomás", "Isabella", "Gabriel",
	"Mariana", "Daniel", "Laura", "Alejandro", "Natalia", "Samuel",
]
## Staff roles (EMP-002, OQ-37). Coordination and acquisition arrive with
## Enterprise policies (#124); they do not produce work units.
const ROLE_DEVELOPMENT: StringName = &"development"
const ROLE_ADMINISTRATIVE: StringName = &"administrative"
const DUTY_OPERATIONS: StringName = &"operations"
const ROLE_COORDINATION: StringName = ROLE_ADMINISTRATIVE
const ROLE_ACQUISITION: StringName = ROLE_ADMINISTRATIVE
const ROLES: Array[StringName] = [ROLE_DEVELOPMENT, ROLE_ADMINISTRATIVE]

## Workday in minutes since midnight (OQ-34): from 09:00 to a departure
## between 17:00 and 19:00, in 30-minute steps set by discipline.
const WAKE_HOUR: int = 8
const WORK_START_MINUTE: int = 9 * 60
const EARLIEST_DEPARTURE_MINUTE: int = 17 * 60
const DEPARTURE_STEP_MINUTES: int = 30
const DEPARTURE_STEPS: int = 4
const DEPARTURE_DISCIPLINE_STEP: int = 20
const MINUTES_PER_HOUR: int = 60
const DAILY_BOOST_MINUTES := 120.0
const DAILY_BOOST_FACTOR := 1.25
const HOURS_PER_DAY: int = 24

## State factors (OQ-39).
const FACTOR_OBSERVED: float = 1.1
const FACTOR_UNOBSERVED: float = 1.0
const FACTOR_DISTRACTED: float = 0.1
## Reference productivity per level (BAL-D5 A, REQ 18): normalises each
## archetype around its level's base work_units_per_hour without stacking a
## second level multiplier. Kept as a provisional code table for 1.1 because
## it mirrors the fixed three-level REQ 18 baseline.
const LEVEL_REFERENCE_PRODUCTIVITY: Dictionary[StringName, float] = {
	&"junior": 0.55,
	&"intermediate": 0.55,
	&"senior": 0.90,
}
const DEFAULT_REFERENCE_PRODUCTIVITY: float = 0.55
## Distraction chance per unobserved hour (OQ-39): 20 % plus 0.6 per point of
## ScrollTok dependence minus 0.6 per point of discipline, plus 30 points while
## dopamine is below 25 (EMP-014, EMP-020).
const DISTRACTION_BASE: float = 0.2
const DISTRACTION_WEIGHT: float = 0.6
const DOPAMINE_DISTRACTION_TERM: float = 0.3
const DOPAMINE_LOW_THRESHOLD: float = 0.25

const RESIGN_AFTER_NEGATIVE_DAYS: int = 2
const PAY_BOX_WARNING_HOUR: int = 9
const MAX_PAY_BOX_RESIGNATIONS_PER_DAY: int = 1
## Stress resignation rule at day change (EMP-017, OQ-39): >= 85 gives a 50 %
## chance of resignation; 100 guarantees it. Checked before overnight recovery.
const STRESS_RESIGN_THRESHOLD: float = 85.0
const STRESS_RESIGN_CERTAIN_THRESHOLD: float = 100.0
const STRESS_RESIGN_CHANCE: float = 0.5
const RESIGN_REASON_UNPAID: StringName = &"unpaid"
const RESIGN_REASON_STRESS: StringName = &"stress"
const RESIGN_REASON_DISCIPLINE: StringName = &"discipline"
## Run-seed constants shared with deterministic day-change rolls (T-509, #385).
const NO_RUN_SEED: int = -1
const LEGACY_RUN_SEED: int = 1
const STRESS_RESIGN_SEED_STRIDE: int = 1000003
const STRESS_RESIGN_DAY_STRIDE: int = 1009
const STRESS_RESIGN_ID_SALT: int = 7919

const STATUS_WORKING: StringName = &"working"
const STATUS_DISTRACTED: StringName = &"distracted"
const STATUS_IDLE: StringName = &"idle"
const STATUS_OFF_SHIFT: StringName = &"off_shift"

const FIRST_DAY: int = 1
const NONE: StringName = &""
const ATTRIBUTE_SCALE: float = 100.0

## Provisional bar, experience and quality rates (#166). Injected so balance
## data is not hardcoded in the rules.
const DEFAULT_VITALS_CONFIG: EmployeeVitalsConfig = preload(
	"res://game/gameplay/company/employee_vitals_config.tres"
)

const STATION_FIELDS: Dictionary[String, int] = {
	"room": TYPE_STRING_NAME, "tier": TYPE_INT, "renewal_day": TYPE_INT, "player": TYPE_BOOL,
}
const SAVE_FIELDS: Dictionary[String, int] = {
	"day": TYPE_INT, "stations": TYPE_DICTIONARY, "employees": TYPE_DICTIONARY,
	"hired_today": TYPE_ARRAY, "next_employee": TYPE_INT, "tool_purchases": TYPE_INT,
	"negative_days": TYPE_INT,
}

const WARNING_PREFIX: String = "CompanyState"

var _economy: EconomyState = null
var _progression: CompanyProgression = null
var _contracts: ContractsState = null
var _billing: Object = null
var _vitals_config: EmployeeVitalsConfig = null
## `func(chance: float) -> bool`. Tests inject it; the game rolls `_rng`.
var _distraction_roll: Callable = Callable()
## `func() -> float` in `[0, 1)` for stress resignations (EMP-017, OQ-39).
var _stress_resignation_roll: Callable = Callable()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Last day settled. A new game starts on day 1, which has nothing to settle.
var _day: int = FIRST_DAY
## Clock reading of the last hour processed. Not saved: saves run at 08:00.
var _minute: float = WAKE_HOUR * MINUTES_PER_HOUR
## What advance_work_to last announced with team_changed; never saved.
var _shown_team: Array = []
## Room the player stands in. Not saved: the app sets it after a load.
var _player_room: StringName = NONE
## Station id -> {room, tier, renewal_day, player}, in placement order.
var _stations: Dictionary[StringName, Dictionary] = {}
## Station id -> placed computer product id. Missing or unrecognised entries
## default to the basic laptop (tier 1, equipment_factor 1.0).
var _station_computers: Dictionary[StringName, StringName] = {}
var _physical_offices := false
var _pay_boxes: Dictionary = {}
var _deposit_serial := 0
var _ready_workstations: Dictionary = {}
var _daily_boost_until: Dictionary[StringName, float] = {}
## `func() -> bool`: an AI outage is active (every station works at the
## contingency factor). Injected by the events wiring; empty means never.
var _ai_outage: Callable = Callable()
## `func(employee_id: StringName) -> bool`: the employee is absent today.
var _employee_absent: Callable = Callable()
const OFFICE_LIMITS := {&"startup": 10, &"enterprise": 25}
## Employee id -> EmployeeState, in hire order.
var _employees: Dictionary[StringName, EmployeeState] = {}
## Candidates of the current day already hired.
var _hired_today: Array[StringName] = []
var _next_employee: int = 1
## Tool changes bought so far. Gives each purchase its own economy id.
var _tool_purchases: int = 0
var _negative_days: int = 0
## Seed of this run for deterministic rolls and daily candidate variation
## (T-509, A06-021). NO_RUN_SEED (-1) keeps unseeded base archetype attributes
## for deterministic unit tests and falls back to LEGACY_RUN_SEED for stress rolls.
var _run_seed: int = NO_RUN_SEED
## Last resignation metadata per employee_id (`{id, display_name, reason, day}`)
## so listeners of `employee_resigned(id)` can report name and reason in Crews.
var _last_resignations: Dictionary[StringName, Dictionary] = {}


func _init(
	economy: EconomyState,
	progression: CompanyProgression,
	contracts: ContractsState,
	distraction_roll: Callable = Callable(),
	vitals_config: EmployeeVitalsConfig = null,
) -> void:
	_economy = economy
	_progression = progression
	_contracts = contracts
	_vitals_config = DEFAULT_VITALS_CONFIG if vitals_config == null else vitals_config
	_rng.randomize()
	_distraction_roll = distraction_roll if distraction_roll.is_valid() else _roll
	_stress_resignation_roll = Callable()


# --- Stations and tools (#118) ---


## Adds the player's own station at level I. The new-game debt of -80 already
## paid its first 5 days, so the first renewal falls 5 days after the current
## day: day 6 in a new game. A hire never takes it.
func add_player_station(station_id: StringName, room_id: StringName) -> bool:
	return _place_station(station_id, {
		"room": room_id, "tier": BASE_TIER, "renewal_day": _day + RENEWAL_DAYS, "player": true,
	})


## Adds a bought and placed station for staff. It starts with no tool
## (contingency): a hire can take it, but nobody produces there until
## `change_tool` buys a level (OQ-03).
func add_station(station_id: StringName, room_id: StringName) -> bool:
	return _place_station(station_id, {
		"room": room_id, "tier": CONTINGENCY_TIER, "renewal_day": _day, "player": false,
	})


## Buys tool [param tier] (1 to 4, levels I to IV) for a station at its full
## price and restarts its 5 days. Returns false, without charging, for an
## unknown station, the current tier, a tier locked by the stage, or a short
## balance.
func change_tool(station_id: StringName, tier: int) -> bool:
	var station: Dictionary = _stations.get(station_id, {})
	if station.is_empty():
		return _warn("unknown station '%s'" % station_id)
	if tier <= CONTINGENCY_TIER or tier >= TOOL_TIERS.size() or tier == get_tool_tier(station_id):
		return _warn("station '%s' cannot change to tier %d" % [station_id, tier])
	var data: ToolTierData = TOOL_TIERS[tier]
	if not _progression.has_reached(data.min_stage):
		return _warn("tier %d needs the %s stage" % [tier, data.min_stage])
	if _billing != null:
		var changed: bool = bool(_billing.call("change_tool", station_id, tier))
		if changed:
			team_changed.emit()
		return changed
	var purchase_id: StringName = StringName("company_tool_%d" % (_tool_purchases + 1))
	if not _economy.try_purchase(data.price_per_5_days, purchase_id):
		return false
	_tool_purchases += 1
	station["tier"] = tier
	station["renewal_day"] = _day + RENEWAL_DAYS
	team_changed.emit()
	return true


## Tool tier of a station, 0 for contingency, or -1 for an unknown station.
## Vibecoding reads the player's station through it (VIB-018).
func get_tool_tier(station_id: StringName) -> int:
	var legacy_tier: int = _stations.get(station_id, {}).get("tier", -1)
	return int(_billing.call("get_tool_tier", station_id, legacy_tier)) if _billing != null else legacy_tier


## Highest tool tier among the company's stations, or 0 without stations.
func get_max_tool_tier() -> int:
	var tier := 0
	for id: StringName in _stations:
		tier = maxi(tier, get_tool_tier(id))
	return tier


## Resolves a computer product id to its balance data, falling back to the basic
## laptop (tier 1, x1.0) when absent or unrecognised (VIB-022, OQ-19).
static func computer_tier_data_for_product(product_id: StringName) -> ComputerTierData:
	for data: ComputerTierData in COMPUTER_TIERS:
		if data.id == product_id:
			return data
	return COMPUTER_TIERS[0]


## Computer tier (1 to 4) for [param product_id], or 1 (basic laptop) if unknown.
static func computer_tier_for_product(product_id: StringName) -> int:
	return computer_tier_data_for_product(product_id).tier


## Equipment work multiplier for [param product_id], or 1.0 if unknown.
static func computer_equipment_factor_for_product(product_id: StringName) -> float:
	return computer_tier_data_for_product(product_id).equipment_factor


## Sets the computer product placed on [param station_id]. Passing `&""` resets
## it to the basic laptop fallback.
func set_station_computer(station_id: StringName, product_id: StringName) -> bool:
	if not _stations.has(station_id):
		return _warn("unknown station '%s'" % station_id)
	if product_id == NONE:
		_station_computers.erase(station_id)
	else:
		_station_computers[station_id] = product_id
	team_changed.emit()
	return true


## Computer tier (1 to 4) of [param station_id], defaulting to basic laptop (1).
func get_station_computer_tier(station_id: StringName) -> int:
	return computer_tier_for_product(_station_computers.get(station_id, NONE))


## Equipment work multiplier of [param station_id], defaulting to basic laptop (1.0).
func get_station_equipment_factor(station_id: StringName) -> float:
	return computer_equipment_factor_for_product(_station_computers.get(station_id, NONE))


## Connects the unexpected events to staff work. During an AI outage every
## station works at the contingency factor; an absent employee adds no work, is
## idle and cannot take a project, but is still paid. Passing invalid callables
## removes the effects.
func use_event_effects(ai_outage: Callable, employee_absent: Callable) -> void:
	_ai_outage = ai_outage
	_employee_absent = employee_absent


func use_office_billing(billing: Object) -> void:
	_billing = billing


## Stations in placement order: `{id, room, tier, free}`. `free` is false for
## the player's station and for a station with an employee.
func get_stations() -> Array[Dictionary]:
	var occupied: Dictionary[StringName, bool] = _occupied_stations()
	var result: Array[Dictionary] = []
	for id in _stations:
		var station: Dictionary = _stations[id]
		result.append({
			"id": id, "room": station["room"], "tier": get_tool_tier(id),
			"free": not station["player"] and not occupied.has(id) and _station_is_ready(id),
		})
	return result


func use_physical_offices() -> void:
	_physical_offices = true


func sync_workstations(ready: Dictionary, _enterprise_ready := true, computers: Dictionary = {}) -> void:
	if not _physical_offices:
		return
	var changed := ready != _ready_workstations
	_ready_workstations = ready
	for employee: EmployeeState in _employees.values():
		# A desk that lost its chair or computer stops housing and paying its
		# employee; the box keeps its balance for the next seat (EMP-006).
		if employee.station_id != NONE and not ready.has(employee.station_id):
			employee.station_id = NONE
			changed = true
	var occupied := _occupied_stations()
	for id: StringName in _stations.keys():
		if String(id).begins_with("desk_unit_") and not occupied.has(id) and not ready.has(id):
			_stations.erase(id)
			_station_computers.erase(id)
			changed = true
	for id: StringName in ready:
		if not _stations.has(id):
			_stations[id] = {"room": ready[id], "tier": BASE_TIER,
				"renewal_day": _day + RENEWAL_DAYS, "player": false}
			changed = true
		else:
			_stations[id]["room"] = ready[id]
		if computers.has(id):
			var product: StringName = StringName(computers[id])
			if product == NONE:
				if _station_computers.erase(id):
					changed = true
			elif _station_computers.get(id, NONE) != product:
				_station_computers[id] = product
				changed = true
	if changed:
		team_changed.emit()


func get_hiring_capacity() -> int:
	if not _physical_offices:
		return _free_station_ids().size()
	var pending := 0
	var assigned := {&"startup": 0, &"enterprise": 0}
	for employee: EmployeeState in _employees.values():
		if employee.station_id == NONE:
			pending += 1
		else:
			var stage := _office_stage(employee.station_id)
			if assigned.has(stage):
				assigned[stage] += 1
	var available := {&"startup": 0, &"enterprise": 0}
	for id in _free_station_ids():
		available[_office_stage(id)] += 1
	var free := 0
	for stage: StringName in available:
		free += mini(available[stage], maxi(0, int(OFFICE_LIMITS[stage]) - int(assigned[stage])))
	var limit: int = OFFICE_LIMITS.get(_progression.get_stage(), 0)
	return maxi(0, mini(limit - _employees.size(), free - pending))


func assign_workstation(employee_id: StringName, station_id: StringName) -> bool:
	var employee: EmployeeState = _employees.get(employee_id)
	if not _physical_offices or employee == null or not _free_station_ids().has(station_id):
		return false
	var stage := _office_stage(station_id)
	var assigned := 0
	for other: EmployeeState in _employees.values():
		if other != employee and _office_stage(other.station_id) == stage:
			assigned += 1
	if assigned >= int(OFFICE_LIMITS[stage]):
		return false
	employee.station_id = station_id
	team_changed.emit()
	return true


func _station_is_ready(id: StringName) -> bool:
	return not _physical_offices or _ready_workstations.has(id)


func _office_stage(station_id: StringName) -> StringName:
	return StringName(String(_stations.get(station_id, {}).get("room", "")).get_slice("_", 0))


func _employee_can_work(employee: EmployeeState) -> bool:
	if _employee_absent.is_valid() and _employee_absent.call(_employee_id(employee)):
		return false
	if not _physical_offices:
		return true
	var room: String = _ready_workstations.get(employee.station_id, "")
	return not room.is_empty() and int(_pay_boxes.get(_employee_id(employee), {}).get("paid", 0)) == _day


func _employee_id(employee: EmployeeState) -> StringName:
	for id: StringName in _employees:
		if _employees[id] == employee:
			return id
	return NONE


## `{balance, paid, missed}`. `missed` is the day of the first unpaid settlement
## (0 when none); it is negative once the player acknowledged that notice.
func get_pay_box(id: StringName) -> Dictionary:
	var box := _box(id)
	return {"balance": box.balance, "paid": box.paid,
		"missed": -box.missed if box.acknowledged else box.missed}


## Stored box. Acknowledging a notice only sets `acknowledged`, so the missed day
## keeps counting toward resignation (ECO-014).
func _box(id: StringName) -> Dictionary:
	return _pay_boxes.get(id, {"balance": 0, "paid": 0, "missed": 0, "acknowledged": false}).duplicate()


const DEPOSIT_OK := &""
const DEPOSIT_REASON_NO_OFFICES := &"no_physical_offices"
const DEPOSIT_REASON_UNKNOWN_EMPLOYEE := &"unknown_employee"
const DEPOSIT_REASON_ZERO_AMOUNT := &"zero_amount"
const DEPOSIT_REASON_STATION_NOT_READY := &"station_not_ready"
const DEPOSIT_REASON_INSUFFICIENT_FUNDS := &"insufficient_funds"


func deposit_pay_with_reason(id: StringName, amount: int) -> StringName:
	if not _physical_offices:
		return DEPOSIT_REASON_NO_OFFICES
	var employee: EmployeeState = _employees.get(id)
	if employee == null:
		return DEPOSIT_REASON_UNKNOWN_EMPLOYEE
	if amount <= 0:
		return DEPOSIT_REASON_ZERO_AMOUNT
	if not _station_is_ready(employee.station_id):
		return DEPOSIT_REASON_STATION_NOT_READY
	if not _economy.try_purchase(amount, StringName("pay_box_%d" % (_deposit_serial + 1))):
		return DEPOSIT_REASON_INSUFFICIENT_FUNDS
	_deposit_serial += 1
	var box := _box(id)
	box.balance += amount
	_pay_boxes[id] = box
	_pay_from_box(id, employee)
	team_changed.emit()
	return DEPOSIT_OK


func deposit_pay(id: StringName, amount: int) -> bool:
	return deposit_pay_with_reason(id, amount) == DEPOSIT_OK


func acknowledge_pay(id: StringName) -> bool:
	var box := _box(id)
	if not _employees.has(id) or box.missed <= 0 or box.acknowledged:
		return false
	box.acknowledged = true
	_pay_boxes[id] = box
	team_changed.emit()
	return true


## Covers today's salary deficits from company funds when an operations
## administrator is working at a ready Enterprise station.
func fund_operational_payroll() -> void:
	if not _physical_offices or _progression.get_stage() != CompanyProgression.STAGE_ENTERPRISE:
		return
	var operator: StringName = NONE
	for id: StringName in _employees:
		var employee: EmployeeState = _employees[id]
		if employee.role == ROLE_ADMINISTRATIVE and employee.admin_duty == DUTY_OPERATIONS \
				and _ready_workstations.has(employee.station_id) \
				and String(_ready_workstations[employee.station_id]).begins_with("enterprise_"):
			operator = id
			break
	if operator == NONE:
		return
	var order := _employees.keys()
	order.erase(operator)
	order.push_front(operator)
	for id: StringName in order:
		var employee: EmployeeState = _employees[id]
		var box := _box(id)
		if employee.station_id == NONE or int(box.get("paid", 0)) == _day:
			continue
		var deficit: int = maxi(0, employee.salary - int(box.get("balance", 0)))
		if deficit > 0:
			deposit_pay(id, deficit)


func has_available_operations_admin() -> bool:
	if not _physical_offices or _progression.get_stage() != CompanyProgression.STAGE_ENTERPRISE:
		return false
	for employee: Dictionary in get_employees_by_role(ROLE_ADMINISTRATIVE):
		if employee.get("admin_duty", NONE) == DUTY_OPERATIONS \
				and String(_ready_workstations.get(employee.get("station_id", NONE), "")).begins_with("enterprise_"):
			return true
	return false


func _pay_from_box(id: StringName, employee: EmployeeState) -> bool:
	var box := _box(id)
	if box.paid != _day and box.balance >= employee.salary:
		box.balance -= employee.salary
		box.paid = _day
		box.missed = 0
		box.acknowledged = false
		_pay_boxes[id] = box
	return box.paid == _day


## Seated employees at ready stations whose pay box has not covered today's
## salary, in hire order. Used at 09:00 to post Crews payroll warnings (GDD-D1).
func get_unpaid_pay_boxes() -> Array[Dictionary]:
	if not _physical_offices:
		return []
	var labels: Dictionary[StringName, String] = _employee_labels()
	var unpaid: Array[Dictionary] = []
	for id: StringName in _employees:
		var employee: EmployeeState = _employees[id]
		if employee.station_id == NONE or not _station_is_ready(employee.station_id):
			continue
		var box := _box(id)
		if box.paid == _day:
			continue
		unpaid.append({
			"id": id,
			"display_name": labels.get(id, employee.display_name),
			"salary": employee.salary,
			"balance": box.balance,
			"deficit": maxi(0, employee.salary - box.balance),
			"day": _day,
			"missed_day": box.missed,
		})
	return unpaid


## Employees seated at a ready desk. Reads no dictionaries per employee, so
## mission facts can poll it every frame.
func count_seated_employees() -> int:
	var seated := 0
	for employee: EmployeeState in _employees.values():
		if employee.station_id != NONE and _station_is_ready(employee.station_id):
			seated += 1
	return seated


## Whether a seated employee's pay box covers today's salary: paid today or
## holding at least one salary (same rule as [method get_unpaid_pay_boxes]).
func has_funded_pay_box() -> bool:
	if not _physical_offices:
		return false
	for id: StringName in _employees:
		var employee: EmployeeState = _employees[id]
		if employee.station_id == NONE or not _station_is_ready(employee.station_id) \
				or not _pay_boxes.has(id):
			continue
		var box: Dictionary = _pay_boxes[id]
		if int(box.paid) == _day or int(box.balance) >= employee.salary:
			return true
	return false


func _settle_pay_boxes() -> void:
	var overdue: Array[StringName] = []
	for id: StringName in _employees.keys():
		var employee: EmployeeState = _employees[id]
		if employee.station_id == NONE or _pay_from_box(id, employee):
			continue
		var box := _box(id)
		if box.missed > 0 and box.missed < _day:
			overdue.append(id)
		elif box.missed == 0:
			box.missed = _day
			_pay_boxes[id] = box
	# GDD-D1 / ECO-014 / OQ-04: when pay boxes stay unpaid at a day change,
	# only the most recently hired unpaid employee resigns, one per day.
	var resignations: int = mini(overdue.size(), MAX_PAY_BOX_RESIGNATIONS_PER_DAY)
	for _i in resignations:
		var newest: StringName = overdue.pop_back()
		_resign_employee(newest, RESIGN_REASON_UNPAID)


# --- Staff (#119, #166) ---


## Candidates of the current day: `{id, display_name, role, level, salary,
## attributes}`. None before Startup (EMP-001). Attributes are 0 to 100.
func get_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var candidates: Dictionary[StringName, Dictionary] = _candidate_entries()
	for id: StringName in candidates:
		var entry: Dictionary = candidates[id]
		result.append({
			"id": id, "display_name": entry["display_name"], "role": entry["role"],
			"level": entry["level"], "salary": entry["salary"],
			"attributes": _attributes(
				entry["productivity"], entry["social"], entry["discipline"], entry["scrolltok"]
			),
		})
	return result


## Hires [param candidate_id] at [param station_id], or at the first free
## station when it is empty. Hiring costs nothing up front (OQ-36). Returns the
## new employee id, or `&""` for an unknown candidate or no free station.
func hire(candidate_id: StringName, station_id: StringName = NONE) -> StringName:
	var entry: Dictionary = _candidate_entries().get(candidate_id, {})
	if entry.is_empty():
		_warn("unknown candidate '%s'" % candidate_id)
		return NONE
	var archetype: EmployeeArchetypeData = entry["archetype"]
	var free: Array[StringName] = _free_station_ids()
	var station: StringName = station_id
	if _physical_offices:
		if get_hiring_capacity() == 0:
			return NONE
		station = NONE
	elif station == NONE and not free.is_empty():
		station = free.front()
	if not _physical_offices and not free.has(station):
		_warn("no free station for '%s'" % candidate_id)
		return NONE
	var employee_id: StringName = StringName("employee_%d" % _next_employee)
	_next_employee += 1
	_hired_today.append(candidate_id)
	var employee: EmployeeState = EmployeeState.create(archetype, station, _vitals_config, entry["role"])
	employee.display_name = _unique_employee_name(str(entry["display_name"]))
	employee.productivity = float(entry["productivity"])
	employee.social = float(entry["social"])
	employee.discipline = float(entry["discipline"])
	employee.scrolltok = float(entry["scrolltok"])
	if archetype.id == &"coordinador_reuniones" and employee.role == ROLE_ADMINISTRATIVE:
		employee.admin_duty = &"crews"
	_employees[employee_id] = employee
	team_changed.emit()
	return employee_id


## Puts an employee on an active project, or off any project with `&""`.
## One project at a time (EMP-008). Returns false for an unknown employee or a
## project that is not active.
func assign(employee_id: StringName, project_id: StringName) -> bool:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		return _warn("unknown employee '%s'" % employee_id)
	if project_id != NONE and not employee.is_development():
		return _warn("employee '%s' has a non-development role" % employee_id)
	if project_id != NONE and _employee_absent.is_valid() and _employee_absent.call(employee_id):
		return _warn("employee '%s' is absent today" % employee_id)
	if project_id != NONE and not _contracts.needs_development(project_id):
		return _warn("project '%s' has no pending development" % project_id)
	employee.project_id = project_id
	team_changed.emit()
	return true


func assign_admin_duty(employee_id: StringName, duty: StringName) -> bool:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null or employee.role != ROLE_ADMINISTRATIVE or not [NONE, &"crews", DUTY_OPERATIONS].has(duty):
		return false
	employee.admin_duty = duty
	team_changed.emit()
	return true


## Fires an employee. The station is free at once and the salary stops from the
## next settlement (EMP-018).
func fire(employee_id: StringName) -> bool:
	if not _employees.erase(employee_id):
		return _warn("unknown employee '%s'" % employee_id)
	var balance: int = get_pay_box(employee_id).balance
	if balance > 0:
		_economy.credit(balance, StringName("pay_box_refund_%s" % employee_id))
	_pay_boxes.erase(employee_id)
	team_changed.emit()
	return true


## Employees in hire order, with the fields of the phone's `show_employee`:
## `{id, display_name, role, level, salary, station_id, project_id, status,
## attributes, experience, bars}`. `bars` holds the four canonical ids.
func get_employees() -> Array[Dictionary]:
	var labels: Dictionary[StringName, String] = _employee_labels()
	var result: Array[Dictionary] = []
	for id in _employees:
		var employee: EmployeeState = _employees[id]
		result.append({
			"id": id, "display_name": labels.get(id, employee.display_name), "role": employee.role,
			"admin_duty": employee.admin_duty,
			"level": employee.level, "salary": employee.salary,
			"station_id": employee.station_id, "project_id": employee.project_id,
			"status": _status(employee),
			"departure_minute": _departure_minute(employee),
			"can_work": _employee_can_work(employee),
			"attributes": employee.get_attributes(),
			"experience": employee.experience,
			"bars": employee.get_bars(),
		})
	return result


## Unique display label for [param employee_id] within the company, derived from
## existing saved fields (no new save field). Duplicate stored names (such as
## v1.0.0 hires of the same archetype) receive an ordinal suffix in hire order
## ("Ana", "Ana 2"); a label can change if an earlier duplicate leaves the company.
func get_employee_label(employee_id: StringName) -> String:
	return _employee_labels().get(employee_id, "")


## Snapshot of one employee's four bars, or an empty dictionary for an unknown
## employee. The player exposes the same ids through `VitalsState`.
func get_employee_bars(employee_id: StringName) -> Dictionary[StringName, float]:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return {}
	return employee.get_bars()


## One normalized bar value (0 to 1) of an employee, or 0 for an unknown one.
func get_employee_bar_value(employee_id: StringName, bar_id: StringName) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return 0.0
	return employee.get_bar_value(bar_id)


## Experience accumulated by an employee, or 0 for an unknown one.
func get_employee_experience(employee_id: StringName) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return 0.0
	return employee.experience


## Stress on the 0-100 design scale, or 0 for an unknown employee.
func get_employee_stress_points(employee_id: StringName) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return 0.0
	return employee.get_stress_points()


## Role of an employee, or `&""` for an unknown one (EMP-002).
func get_employee_role(employee_id: StringName) -> StringName:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return NONE
	return employee.role


## Work hours [param employee_id] would need to finish [param project_id] at
## its current live rate (hypothetical assignment allowed), or -1.0 when the
## developer cannot produce on that project (cannot work: absent, unpaid today or
## unready station; no paid tool, non-development role, or contract does not need
## development). 0.0 means no work is left.
func estimate_project_hours(employee_id: StringName, project_id: StringName) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null or not _can_produce_project(employee, project_id):
		return -1.0
	# Same gate as `_work`: absent, unpaid today or unready-station employees produce nothing,
	# so they must not show a normal ETA.
	if not _employee_can_work(employee):
		return -1.0
	var remaining: float = _contracts.get_remaining_work(project_id)
	if remaining <= 0.0:
		return 0.0
	var rate: float = _work_rate(employee, _state_factor(employee))
	if rate <= 0.0:
		return -1.0
	var boosted_hours := maxf(0.0, _daily_boost_until.get(employee_id, 0.0) - _minute) / MINUTES_PER_HOUR
	return maxf(remaining / (rate * DAILY_BOOST_FACTOR), remaining / rate - boosted_hours * (DAILY_BOOST_FACTOR - 1.0))


## Workdays [param employee_id] would need to finish [param project_id]
## accounting for shift hours (09:00..departure) and time remaining today, 0 when no
## work is left, or -1 when it cannot produce.
func estimate_project_days(employee_id: StringName, project_id: StringName) -> int:
	# A project with no work left is done whoever looks at it; it is not "undefined".
	if _contracts.get_work_required(project_id) > 0.0 and _contracts.get_remaining_work(project_id) <= 0.0:
		return 0
	var hours: float = estimate_project_hours(employee_id, project_id)
	if hours < 0.0:
		return -1
	if hours <= 0.0:
		return 0
	var employee: EmployeeState = _employees.get(employee_id)
	var departure: float = float(_departure_minute(employee))
	var shift_hours: float = maxf(0.0, (departure - float(WORK_START_MINUTE)) / MINUTES_PER_HOUR)
	if shift_hours <= 0.0:
		return -1
	var today_start: float = maxf(_minute, float(WORK_START_MINUTE))
	var today_remaining: float = maxf(0.0, (departure - today_start) / MINUTES_PER_HOUR)
	if today_remaining > 0.0:
		if hours <= today_remaining + 0.0001:
			return 1
		return 1 + ceili((hours - today_remaining - 0.0001) / shift_hours)
	return maxi(1, ceili((hours - 0.0001) / shift_hours))


## Formatted Spanish workday ETA for [param employee_id] on [param project_id].
func format_project_eta(employee_id: StringName, project_id: StringName) -> String:
	var days: int = estimate_project_days(employee_id, project_id)
	if days < 0:
		return "ETA sin definir"
	if days == 0:
		return "Listo"
	if days == 1:
		return "1 día"
	return "%d días" % days


## Hours a developer who is not assigned yet would need for [param work_units] at
## its nominal rate, or -1.0 when it cannot produce (unknown or non-development
## employee, cannot work, no paid tool). The rate uses the employee's base rate,
## tool, equipment and experience; it ignores transient state (distraction,
## observation, stress penalty, rumination buff, AI outage, daily boost) so a
## policy does not turn an offer down because the developer happens to be on
## their phone this hour.
func estimate_offer_hours(employee_id: StringName, work_units: float) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null or not employee.is_development() or not _employee_can_work(employee) \
			or not _stations.has(employee.station_id) or not _has_paid_tool(employee.station_id):
		return -1.0
	if work_units <= 0.0:
		return 0.0
	var rate: float = _work_rate(employee, FACTOR_UNOBSERVED, true)
	return -1.0 if rate <= 0.0 else work_units / rate


func boost_daily_attendees(employees: Array[StringName]) -> void:
	for id: StringName in employees:
		if _employees.has(id):
			_daily_boost_until[id] = _minute + DAILY_BOOST_MINUTES


## Social skill in [0, 1], 0.5 when the employee is unknown or the data omits it
## (EMP-005, OQ-41). Policies use it to pick the decision maker (#124).
func get_employee_social_skill(employee_id: StringName) -> float:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		_warn("unknown employee '%s'" % employee_id)
		return 0.5
	return clampf(employee.social, 0.0, 1.0)


## True while the employee is in the distracted state (EMP-014).
func is_employee_distracted(employee_id: StringName) -> bool:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		return false
	return employee.distracted


## Employees with [param role], in hire order.
func get_employees_by_role(role: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for employee in get_employees():
		if employee["role"] == role and _employee_can_work(_employees[employee["id"]]):
			result.append(employee)
	return result


## Developers without a project, in hire order. Policies assign offers to them
## (#124); the rest of the staff is not a production candidate.
func get_free_developers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for employee in get_employees():
		if employee["role"] == ROLE_DEVELOPMENT and not _contracts.needs_development(employee["project_id"]) \
				and _employee_can_work(_employees[employee["id"]]):
			result.append(employee)
	return result


## Free developers who can take a project right now: on shift and at a station
## with at least level I. Policies reserve and assign from this one list.
func get_eligible_developers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for employee: Dictionary in get_free_developers():
		if employee["status"] != STATUS_OFF_SHIFT and _has_paid_tool(employee["station_id"]):
			result.append(employee)
	return result


## Provisional bar, experience and quality rates used by this state.
func get_vitals_config() -> EmployeeVitalsConfig:
	return _vitals_config


## The player entered [param room_id]. Observation and productivity are decided
## by room, but entering alone does not startle anyone: the session startles a
## distracted employee when the player gets physically close (EMP-015, EMP-016).
func set_player_room(room_id: StringName) -> void:
	_player_room = room_id


## A distracted employee puts the phone away and returns to work. The session
## calls this when the player walks into a few metres of the station, so looking
## at a different floor never triggers it. A startle raises stress by 3 (OQ-39).
func startle_employee(employee_id: StringName) -> bool:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null or not employee.distracted:
		return false
	employee.distracted = false
	employee.adjust_bar_value(&"stress", _vitals_config.startle_stress)
	employee_startled.emit(employee_id)
	team_changed.emit()
	return true


## Current room reported for the player, or `&""` when outside any office room.
func get_player_room() -> StringName:
	return _player_room


## Replaces the distraction roll callback (used by deterministic integration tests).
## Passing an invalid callable restores the default RNG roll.
func set_distraction_roll(roll: Callable) -> void:
	_distraction_roll = roll if roll.is_valid() else _roll


## Replaces the stress-resignation roll callback (`func() -> float` in [0, 1)).
## Passing an invalid callable restores the run-seed deterministic roll.
func set_stress_resignation_roll(roll: Callable) -> void:
	_stress_resignation_roll = roll if roll.is_valid() else Callable()


## Sets the run seed used for deterministic day-change rolls (T-509, #385).
func set_run_seed(run_seed: int) -> void:
	_run_seed = run_seed if run_seed >= 0 else NO_RUN_SEED


## Current run seed, or NO_RUN_SEED (-1) when unset.
func get_run_seed() -> int:
	return _run_seed


## Metadata of the most recent resignation for [param employee_id]:
## `{id, display_name, reason, day}`, or `{}` if unknown.
func get_last_resignation(employee_id: StringName) -> Dictionary:
	return _last_resignations.get(employee_id, {}).duplicate()


# --- Time ---


## Processes `GameClock.hour_changed(hour)`: the hour that ends at [param hour]
## elapsed. Each employee inside the workday, with a tool at the station and an
## active or late project, adds that hour's work to the project (EMP-009); a late
## project also adds the late-project stress.
func advance_hour(hour: int) -> void:
	if hour < 0 or hour >= HOURS_PER_DAY:
		_warn("hour must be 0 to 23, got %d" % hour)
		return
	# Hours 0 to 4 come after 23:00 of the same game day.
	var target: float = float((hour if hour >= WAKE_HOUR else hour + HOURS_PER_DAY) * MINUTES_PER_HOUR)
	if hour == WAKE_HOUR and _minute >= (WAKE_HOUR + HOURS_PER_DAY) * MINUTES_PER_HOUR:
		target += HOURS_PER_DAY * MINUTES_PER_HOUR
	advance_work_to(target)


func advance_work_to(minute: float) -> void:
	if not is_finite(minute) or minute <= _minute:
		return
	while _minute < minute:
		var previous: float = _minute
		var boundary: float = floorf(_minute / MINUTES_PER_HOUR + 1.0) * MINUTES_PER_HOUR
		var stop: float = minf(minute, boundary)
		_minute = stop
		for id: StringName in _employees.keys():
			_work(_employees[id], id, stop - previous)
		# Every listener rebuilds its team view, so a minute that changes nothing
		# a view can show emits nothing (A06-013). The snapshot is the last one
		# emitted, so a change made elsewhere (a delivered project, an absence) is
		# still announced by the next minute.
		var snapshot: Array = _observable_team()
		if snapshot != _shown_team:
			_shown_team = snapshot
			team_changed.emit()


## Processes `GameClock.day_changed(day)` once: quality, payroll, unpaid-day
## stress, renewals, resignations and the night. A day already settled, also
## after a load, changes nothing.
func advance_day(day: int) -> void:
	if day <= _day:
		return
	_day = day
	_minute = WAKE_HOUR * MINUTES_PER_HOUR
	_daily_boost_until.clear()
	_hired_today.clear()
	for employee in _employees.values():
		_apply_daily_quality(employee)
	if _physical_offices:
		fund_operational_payroll()
		_settle_pay_boxes()
	else:
		_charge_payroll()
	if _economy.get_balance() < 0:
		for employee in _employees.values():
			employee.adjust_bar_value(&"stress", _vitals_config.unpaid_day_stress)
	if _billing != null:
		_billing.call("advance_day", day)
	else:
		_renew_tools()
	if not _physical_offices:
		_resolve_resignation()
	_resolve_stress_resignations()
	for employee in _employees.values():
		employee.adjust_bar_value(&"stress", _vitals_config.night_stress)
		employee.set_bar_value(&"sleep", 0.0)
		employee.start_new_day()
	team_changed.emit()


## What get_employees() can show for each employee: the saved record plus the
## status and work permission that the clock decides.
func _observable_team() -> Array:
	var snapshot: Array = []
	for id: StringName in _employees:
		var employee: EmployeeState = _employees[id]
		snapshot.append([employee.to_save(), _status(employee), _employee_can_work(employee)])
	return snapshot


# --- Save (core_save.md) ---


## Save provider. Returns a deep copy, so the save never aliases live state.
func to_save() -> Dictionary:
	var employees: Dictionary[StringName, Dictionary] = {}
	for id in _employees:
		employees[id] = _employees[id].to_save()
	return {
		"day": _day,
		"stations": _stations.duplicate(true),
		"station_computers": _station_computers.duplicate(),
		"employees": employees,
		"hired_today": _hired_today.duplicate(),
		"next_employee": _next_employee,
		"tool_purchases": _tool_purchases,
		"negative_days": _negative_days,
		"pay_boxes": _pay_boxes.duplicate(true),
		"deposit_serial": _deposit_serial,
		"run_seed": _run_seed,
	}


## Replaces the state with [param data] from `to_save()`. Charges nothing and
## emits nothing. Returns false and changes nothing for invalid data.
func from_save(data: Dictionary) -> bool:
	data = data.duplicate()
	var boxes: Variant = data.get("pay_boxes", {})
	var serial: Variant = data.get("deposit_serial", 0)
	var station_computers_raw: Variant = data.get("station_computers", {})
	var run_seed_raw: Variant = data.get("run_seed", NO_RUN_SEED)
	data.erase("pay_boxes")
	data.erase("deposit_serial")
	data.erase("station_computers")
	data.erase("run_seed")
	if not _has_fields(data, SAVE_FIELDS):
		return _warn("save rejected, wrong fields")
	if typeof(run_seed_raw) != TYPE_INT or int(run_seed_raw) < NO_RUN_SEED:
		return _warn("save rejected, invalid run seed")
	if data["day"] < FIRST_DAY or data["next_employee"] < 1 or data["tool_purchases"] < 0 or data["negative_days"] < 0:
		return _warn("save rejected, counters out of range")
	var stations: Dictionary[StringName, Dictionary] = {}
	for id in data["stations"]:
		var station: Variant = data["stations"][id]
		if not (id is StringName) or not _has_fields(station, STATION_FIELDS):
			return _warn("save rejected, invalid station '%s'" % [id])
		if station["tier"] < CONTINGENCY_TIER or station["tier"] >= TOOL_TIERS.size() or station["room"] == NONE:
			return _warn("save rejected, invalid station '%s'" % [id])
		stations[id] = station.duplicate()
	if not (station_computers_raw is Dictionary):
		return _warn("save rejected, invalid station computers")
	var station_computers: Dictionary[StringName, StringName] = {}
	for id: Variant in station_computers_raw:
		var product: Variant = station_computers_raw[id]
		if not (id is StringName) or not stations.has(id) or not (product is StringName):
			return _warn("save rejected, invalid computer on station '%s'" % [id])
		station_computers[id] = product
	var employees: Dictionary[StringName, EmployeeState] = {}
	var seated: Dictionary[StringName, bool] = {}
	for id in data["employees"]:
		var record: Variant = data["employees"][id]
		if not (id is StringName) or not (record is Dictionary):
			return _warn("save rejected, invalid employee '%s'" % [id])
		var employee: EmployeeState = EmployeeState.new(_vitals_config)
		if not employee.from_save(record):
			return _warn("save rejected, invalid employee '%s'" % [id])
		var station_id: StringName = employee.station_id
		if station_id != NONE and (not stations.has(station_id) or stations[station_id]["player"] or seated.has(station_id)):
			return _warn("save rejected, employee '%s' has no valid station" % [id])
		if station_id != NONE:
			seated[station_id] = true
		employees[id] = employee
	var hired_today: Array[StringName] = []
	for id in data["hired_today"]:
		if not (id is StringName):
			return _warn("save rejected, invalid candidate id")
		hired_today.append(id)
	if not (boxes is Dictionary) or not (serial is int) or serial < 0:
		return _warn("save rejected, invalid pay boxes or deposit serial")
	var checked_boxes: Dictionary = {}
	for id in boxes:
		var box: Variant = boxes[id]
		if not employees.has(id) or not (box is Dictionary):
			return _warn("save rejected, pay box '%s' has no employee" % [id])
		for key in ["balance", "paid", "missed"]:
			if not (box.get(key) is int):
				return _warn("save rejected, pay box '%s' has an invalid '%s'" % [id, key])
		if box.balance < 0 or box.paid < 0 or box.paid > data["day"] or absi(box.missed) > data["day"]:
			return _warn("save rejected, pay box '%s' is out of range" % [id])
		# v1.0.0 stored an acknowledged notice as a negative missed day.
		var acknowledged: Variant = box.get("acknowledged", box.missed < 0)
		if not (acknowledged is bool):
			return _warn("save rejected, pay box '%s' has an invalid 'acknowledged'" % [id])
		checked_boxes[id] = {"balance": box.balance, "paid": box.paid, "missed": absi(box.missed),
			"acknowledged": acknowledged and box.missed != 0}
	_pay_boxes = checked_boxes
	_deposit_serial = serial
	_run_seed = int(run_seed_raw)
	_last_resignations.clear()
	_day = data["day"]
	_stations = stations
	_station_computers = station_computers
	_employees = employees
	_hired_today = hired_today
	_next_employee = data["next_employee"]
	_tool_purchases = data["tool_purchases"]
	_negative_days = data["negative_days"]
	_minute = WAKE_HOUR * MINUTES_PER_HOUR
	return true


# --- Rules ---


func _place_station(station_id: StringName, record: Dictionary) -> bool:
	if station_id == NONE or record["room"] == NONE:
		return _warn("a station needs an id and a room")
	if _stations.has(station_id):
		return _warn("station '%s' is already placed" % station_id)
	_stations[station_id] = record
	team_changed.emit()
	return true


func _charge_payroll() -> void:
	var total: int = 0
	for employee in _employees.values():
		total += employee.salary
	if total > 0:
		_economy.charge_obligation(total, StringName("company_payroll_%d" % _day))


## Renews every station due today, only while the balance covers it (OQ-01).
## Pass 1 pays level I for all of them, so the most stations keep a tool.
## Pass 2 pays the difference to keep each higher level, in placement order
## (ECO-011). A station pass 1 cannot pay drops to contingency.
func _renew_tools() -> void:
	var renewed: Array[StringName] = []
	var base_price: int = TOOL_TIERS[BASE_TIER].price_per_5_days
	var occupied := _occupied_stations()
	for id in _stations:
		var station: Dictionary = _stations[id]
		if _physical_offices and not station["player"] and (not occupied.has(id) or not _station_is_ready(id)):
			continue
		if station["tier"] == CONTINGENCY_TIER or station["renewal_day"] > _day:
			continue
		if _economy.try_purchase(base_price, _renewal_id(id, "base")):
			station["renewal_day"] = _day + RENEWAL_DAYS
			renewed.append(id)
		else:
			station["tier"] = CONTINGENCY_TIER
	for id in renewed:
		var station: Dictionary = _stations[id]
		if station["tier"] == BASE_TIER:
			continue
		var difference: int = TOOL_TIERS[station["tier"]].price_per_5_days - base_price
		if not _economy.try_purchase(difference, _renewal_id(id, "level")):
			station["tier"] = BASE_TIER


func _renewal_id(station_id: StringName, pass_name: String) -> StringName:
	return StringName("company_renewal_%s_%d_%s" % [station_id, _day, pass_name])


## From the second day in a row that ends with a negative balance, the last
## hire resigns, one per day.
func _resolve_resignation() -> void:
	if _economy.get_balance() >= 0:
		_negative_days = 0
		return
	_negative_days += 1
	if _negative_days < RESIGN_AFTER_NEGATIVE_DAYS or _employees.is_empty():
		return
	var employee_id: StringName = _employees.keys().back()
	_resign_employee(employee_id, RESIGN_REASON_UNPAID)


## Extreme-stress resignations at day change, before overnight recovery
## (EMP-017, EMP-020, OQ-39): stress == 100 always resigns; 85..99 resigns with
## a 50 % chance derived deterministically from `(run_seed, day, employee_id)`
## (or from the injected test roll). Independent of the 1/day pay-box cap.
func _resolve_stress_resignations() -> void:
	for id: StringName in _employees.keys():
		var employee: EmployeeState = _employees.get(id)
		if employee == null:
			continue
		var stress: float = employee.get_stress_points()
		if stress < STRESS_RESIGN_THRESHOLD and not is_equal_approx(stress, STRESS_RESIGN_THRESHOLD):
			continue
		var resigns: bool = (
			stress >= STRESS_RESIGN_CERTAIN_THRESHOLD
			or is_equal_approx(stress, STRESS_RESIGN_CERTAIN_THRESHOLD)
			or _roll_stress_resignation(id) < STRESS_RESIGN_CHANCE
		)
		if resigns:
			_resign_employee(id, RESIGN_REASON_STRESS)


func _resign_employee(employee_id: StringName, reason: StringName) -> void:
	var employee: EmployeeState = _employees.get(employee_id)
	if employee == null:
		return
	_last_resignations[employee_id] = {
		"id": employee_id,
		"display_name": get_employee_label(employee_id),
		"reason": reason,
		"day": _day,
	}
	fire(employee_id)
	employee_resigned.emit(employee_id)


func _roll_stress_resignation(employee_id: StringName) -> float:
	if _stress_resignation_roll.is_valid():
		return float(_stress_resignation_roll.call())
	var local_rng := RandomNumberGenerator.new()
	var base_seed: int = _run_seed if _run_seed != NO_RUN_SEED else LEGACY_RUN_SEED
	local_rng.seed = (
		base_seed * STRESS_RESIGN_SEED_STRIDE
		+ _day * STRESS_RESIGN_DAY_STRIDE
		+ _stable_id_hash(employee_id)
		+ STRESS_RESIGN_ID_SALT
	)
	return local_rng.randf()


static func _stable_id_hash(id: StringName) -> int:
	var h: int = 2166136261
	for b: int in String(id).to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0x7FFFFFFF
	return h


## One quality step per employee at the day close (OQ-38): -2 after a mostly
## distracted or stressed day, +1 for a calm senior. The step is split across the
## projects worked on today by hours, so reassigning or unassigning an employee
## neither moves nor erases it. Late contracts reject the delta, because
## [ContractsState] only changes quality on active or ready ones.
func _apply_daily_quality(employee: EmployeeState) -> void:
	var deltas: Dictionary[StringName, float] = employee.get_daily_quality_deltas(_vitals_config)
	for project_id: StringName in deltas:
		_contracts.apply_quality_delta(project_id, deltas[project_id])


func _work(employee: EmployeeState, id: StringName, elapsed_minutes: float = MINUTES_PER_HOUR) -> void:
	if not _employee_can_work(employee):
		return
	var start: float = maxf(_minute - elapsed_minutes, WORK_START_MINUTE)
	var stop: float = minf(_minute, _departure_minute(employee))
	if stop <= start:
		return
	var hours: float = float(stop - start) / MINUTES_PER_HOUR
	if not employee.is_development():
		_work_non_development(employee, hours, _minute - elapsed_minutes)
		return
	var late_project: bool = (
		employee.project_id != NONE
		and _contracts.get_status(employee.project_id) == ContractsState.STATUS_LATE
	)
	if not _can_produce(employee):
		if _physical_offices:
			_update_distraction(employee, _minute - elapsed_minutes)
		# A late project with nothing left to build (or no paid tool) still
		# weighs on the assigned employee, though no work or experience is added.
		if late_project:
			employee.finish_work_hour(_vitals_config, false, true, hours, false)
		return
	_update_distraction(employee, _minute - elapsed_minutes)
	var was_distracted: bool = employee.distracted
	var state_factor: float = _state_factor(employee)
	var boost_hours := clampf(_daily_boost_until.get(id, 0.0) - start, 0.0, stop - start) / MINUTES_PER_HOUR
	var productive_hours := hours + boost_hours * (DAILY_BOOST_FACTOR - 1.0)
	var work: float = productive_hours * _work_rate(employee, state_factor)
	_contracts.add_work(employee.project_id, work)
	employee.finish_work_hour(_vitals_config, was_distracted, late_project, hours)
	if _physical_offices and _contracts.get_remaining_work(employee.project_id) <= 0.0:
		staff_project_finished.emit(employee.project_id, id)


## Shared hourly work rate for `_work`, `estimate_project_hours` and
## `estimate_offer_hours` (EMP-010, BAL-D5, OQ-19, GDD-D3):
## base rate * tool * equipment * normalised productivity * experience * wellbeing * state.
## When [param nominal] is true, transient conditions (AI outage, wellbeing and
## observation/distraction state) are neutralised to 1.0 for offer evaluation.
func _work_rate(employee: EmployeeState, state_factor: float = FACTOR_UNOBSERVED, nominal: bool = false) -> float:
	var tier: int = get_tool_tier(employee.station_id)
	if tier < CONTINGENCY_TIER or tier >= TOOL_TIERS.size():
		return 0.0
	var outage: bool = not nominal and _ai_outage.is_valid() and _ai_outage.call()
	var tool: ToolTierData = TOOL_TIERS[CONTINGENCY_TIER if outage else tier]
	var equipment: float = get_station_equipment_factor(employee.station_id)
	var experience_factor: float = employee.get_experience_factor(_vitals_config)
	var wellbeing: float = 1.0 if nominal else employee.get_wellbeing_factor(_vitals_config)
	var effective_state: float = 1.0 if nominal else state_factor
	return employee.work_units_per_hour * tool.work_factor * equipment \
		* _productivity_factor(employee) * experience_factor * wellbeing * effective_state


func _state_factor(employee: EmployeeState) -> float:
	if employee.distracted:
		return FACTOR_DISTRACTED
	if _is_observed(employee):
		return FACTOR_OBSERVED
	return FACTOR_UNOBSERVED


## Coordination and acquisition employees do not vibecode: they still work the
## shift, get distracted and tick their bars, but add no work units, have no
## assigned project and gain no experience (OQ-37, EMP-011).
func _work_non_development(employee: EmployeeState, hours: float, interval_start: float) -> void:
	_update_distraction(employee, interval_start)
	employee.finish_work_hour(_vitals_config, employee.distracted, false, hours, false)


func _update_distraction(employee: EmployeeState, interval_start: float) -> void:
	var hour: int = floori(interval_start / MINUTES_PER_HOUR)
	if _is_observed(employee):
		# Room observation never clears a distraction: only the proximity
		# startle does (EMP-015, EMP-016).
		employee.distraction_hour = hour
		return
	if employee.distraction_hour == hour:
		return
	employee.distraction_hour = hour
	employee.distracted = _distraction_roll.call(_distraction_chance(employee))


func _can_produce(employee: EmployeeState) -> bool:
	return _can_produce_project(employee, employee.project_id)


func _can_produce_project(employee: EmployeeState, project_id: StringName) -> bool:
	var station: Dictionary = _stations.get(employee.station_id, {})
	return (
		employee.is_development()
		and not station.is_empty()
		and _has_paid_tool(employee.station_id)
		and _contracts.needs_development(project_id)
	)


## Contingency is not a tool: nobody produces below level I (EMP-009, OQ-03).
func _has_paid_tool(station_id: StringName) -> bool:
	return get_tool_tier(station_id) >= BASE_TIER


func _status(employee: EmployeeState) -> StringName:
	if _minute < WORK_START_MINUTE or _minute >= _departure_minute(employee):
		return STATUS_OFF_SHIFT
	if not _employee_can_work(employee):
		return STATUS_IDLE
	if _physical_offices and employee.distracted:
		return STATUS_DISTRACTED
	if not employee.is_development():
		return STATUS_DISTRACTED if employee.distracted else STATUS_WORKING
	if not _can_produce(employee):
		return STATUS_IDLE
	return STATUS_DISTRACTED if employee.distracted else STATUS_WORKING


func _is_observed(employee: EmployeeState) -> bool:
	return _player_room != NONE and _stations.get(employee.station_id, {}).get("room", NONE) == _player_room


## OQ-34 discipline thresholds: 17:00 below 20, 17:30 from 20, 18:00 from 40,
## 18:30 from 60, and 19:00 from 80.
func _departure_minute(employee: EmployeeState) -> int:
	var steps: int = clampi(
		floori(employee.discipline * ATTRIBUTE_SCALE / float(DEPARTURE_DISCIPLINE_STEP)),
		0,
		DEPARTURE_STEPS,
	)
	return EARLIEST_DEPARTURE_MINUTE + DEPARTURE_STEP_MINUTES * steps


func _productivity_factor(employee: EmployeeState) -> float:
	var reference: float = LEVEL_REFERENCE_PRODUCTIVITY.get(employee.level, DEFAULT_REFERENCE_PRODUCTIVITY)
	return employee.productivity / reference


func _distraction_chance(employee: EmployeeState) -> float:
	var chance: float = DISTRACTION_BASE + DISTRACTION_WEIGHT * (employee.scrolltok - employee.discipline)
	if employee.get_bar_value(&"dopamine") < DOPAMINE_LOW_THRESHOLD:
		chance += DOPAMINE_DISTRACTION_TERM
	return clampf(chance, 0.0, 1.0)


func _roll(chance: float) -> bool:
	return _rng.randf() < chance


## Candidate id -> entry for the current day.
## - Enterprise (T-419, OQ-37): lists unhired policy roles first (coordination
##   and acquisition), then fills remaining daily slots up to CANDIDATES_PER_DAY
##   with rotating developers so hiring policy roles opens more developer slots.
## - Startup (A06-021): rotates developer presets; when `_run_seed >= 0`, varies
##   the daily pool and applies seeded names and +/-10 % attribute jitter.
## Candidates hired today stay off the list and count toward the daily cap.
func _candidate_entries() -> Dictionary[StringName, Dictionary]:
	var eligible: Array[EmployeeArchetypeData] = []
	for archetype in ARCHETYPES:
		if _progression.has_reached(LEVEL_STAGES[archetype.level]):
			eligible.append(archetype)
	var result: Dictionary[StringName, Dictionary] = {}
	var remaining_today: int = maxi(0, CANDIDATES_PER_DAY - _hired_today.size())
	if eligible.is_empty() or remaining_today == 0:
		return result
	var used_names: Dictionary = {}
	if _progression.get_stage() == CompanyProgression.STAGE_ENTERPRISE:
		var policy_ids: Array[StringName] = [&"coordinador_reuniones", &"experto_parecer_productivo"]
		for policy_slot in policy_ids.size():
			var policy_id: StringName = policy_ids[policy_slot]
			if _has_policy_employee(policy_id):
				continue
			var archetype: EmployeeArchetypeData = _archetype_by_id(policy_id)
			if archetype == null:
				continue
			var id: StringName = StringName("candidate_%d_%s" % [_day, archetype.id])
			# Reserve the slot's seeded name even if already hired today so remaining
			# cards never shift display names after a hire.
			var entry: Dictionary = _build_candidate_entry(archetype, policy_slot, used_names)
			if _hired_today.has(id) or result.size() >= remaining_today:
				continue
			result[id] = entry
		var developers: Array[EmployeeArchetypeData] = []
		for archetype in eligible:
			if not policy_ids.has(archetype.id):
				developers.append(archetype)
		if not developers.is_empty():
			for dev_slot in CANDIDATES_PER_DAY:
				var archetype: EmployeeArchetypeData = developers[(_day - FIRST_DAY + dev_slot) % developers.size()]
				var id: StringName = StringName("candidate_%d_dev_%d_%s" % [_day, dev_slot, archetype.id])
				var entry: Dictionary = _build_candidate_entry(archetype, policy_ids.size() + dev_slot, used_names)
				if _hired_today.has(id) or result.size() >= remaining_today:
					continue
				result[id] = entry
		return result
	if _run_seed != NO_RUN_SEED:
		var day_rng := RandomNumberGenerator.new()
		day_rng.seed = _run_seed * CANDIDATE_SEED_STRIDE + _day
		for slot in CANDIDATES_PER_DAY:
			var archetype: EmployeeArchetypeData = eligible[day_rng.randi_range(0, eligible.size() - 1)]
			var id: StringName = StringName("candidate_%d_slot_%d_%s" % [_day, slot, archetype.id])
			var entry: Dictionary = _build_candidate_entry(archetype, slot, used_names)
			if _hired_today.has(id) or result.size() >= remaining_today:
				continue
			result[id] = entry
		return result
	for offset in mini(CANDIDATES_PER_DAY, eligible.size()):
		var archetype: EmployeeArchetypeData = eligible[(_day + offset) % eligible.size()]
		var id: StringName = StringName("candidate_%d_%s" % [_day, archetype.id])
		var entry: Dictionary = _build_candidate_entry(archetype, offset, used_names)
		if _hired_today.has(id) or result.size() >= remaining_today:
			continue
		result[id] = entry
	return result


## Matches hired policy roles by stable `archetype_id` so reassigning `admin_duty`
## never hides an unhired policy role or duplicates an employed one (T-419).
## Falls back to `admin_duty` only for legacy v1.0.0 records saved without `archetype_id`.
func _has_policy_employee(archetype_id: StringName) -> bool:
	for employee: EmployeeState in _employees.values():
		if employee.role != ROLE_ADMINISTRATIVE:
			continue
		if employee.archetype_id != NONE:
			if employee.archetype_id == archetype_id:
				return true
			continue
		if archetype_id == &"coordinador_reuniones" and employee.admin_duty == &"crews":
			return true
		if archetype_id == &"experto_parecer_productivo" and employee.admin_duty != &"crews":
			return true
	return false


func _build_candidate_entry(
	archetype: EmployeeArchetypeData,
	slot: int,
	used_names: Dictionary
) -> Dictionary:
	var display_name: String = archetype.display_name
	var productivity: float = archetype.productivity
	var social: float = archetype.social
	var discipline: float = archetype.discipline
	var scrolltok: float = archetype.scrolltok_dependency
	if _run_seed != NO_RUN_SEED:
		var slot_rng := RandomNumberGenerator.new()
		slot_rng.seed = _run_seed * CANDIDATE_SEED_STRIDE + _day * CANDIDATE_SLOT_STRIDE + slot + 1
		var start_index: int = slot_rng.randi_range(0, CANDIDATE_NAMES.size() - 1)
		var first_name: String = CANDIDATE_NAMES[start_index]
		for step in CANDIDATE_NAMES.size():
			var candidate_name: String = CANDIDATE_NAMES[(start_index + step) % CANDIDATE_NAMES.size()]
			if not used_names.has(candidate_name):
				first_name = candidate_name
				break
		used_names[first_name] = true
		display_name = "%s · %s" % [first_name, archetype.display_name]
		productivity = _jitter_attribute(productivity, slot_rng)
		social = _jitter_attribute(social, slot_rng)
		discipline = _jitter_attribute(discipline, slot_rng)
		scrolltok = _jitter_attribute(scrolltok, slot_rng)
	return {
		"archetype": archetype,
		"display_name": display_name,
		"role": _role_for(archetype),
		"level": archetype.level,
		"salary": archetype.daily_salary,
		"productivity": productivity,
		"social": social,
		"discipline": discipline,
		"scrolltok": scrolltok,
	}


func _jitter_attribute(base_value: float, rng: RandomNumberGenerator) -> float:
	var factor: float = rng.randf_range(1.0 - CANDIDATE_ATTRIBUTE_JITTER, 1.0 + CANDIDATE_ATTRIBUTE_JITTER)
	return clampf(base_value * factor, CANDIDATE_ATTRIBUTE_MIN, CANDIDATE_ATTRIBUTE_MAX)


func _unique_employee_name(base_name: String) -> String:
	var taken: Dictionary = {}
	for employee: EmployeeState in _employees.values():
		taken[employee.display_name] = true
	# A legacy duplicate shows a derived label ("Ana 2") that is not stored anywhere.
	for label: String in _employee_labels().values():
		taken[label] = true
	if not taken.has(base_name):
		return base_name
	var suffix: int = 2
	while taken.has("%s %d" % [base_name, suffix]):
		suffix += 1
	return "%s %d" % [base_name, suffix]


## Display label per employee. New hires already store unique names ("Ana", "Ana 2"),
## so a label is the stored name; only a name that is still duplicated (legacy v1.0.0
## saves) gets the same "Name N" suffix, in hire order. A suffix never collides with
## another stored name, and nothing is saved.
func _employee_labels() -> Dictionary[StringName, String]:
	var stored: Dictionary[String, bool] = {}
	for employee: EmployeeState in _employees.values():
		stored[employee.display_name] = true
	var taken: Dictionary[String, bool] = {}
	var labels: Dictionary[StringName, String] = {}
	for id: StringName in _employees:
		var base: String = _employees[id].display_name
		var label: String = base
		var ordinal: int = 2
		while taken.has(label):
			while stored.has("%s %d" % [base, ordinal]) or taken.has("%s %d" % [base, ordinal]):
				ordinal += 1
			label = "%s %d" % [base, ordinal]
		taken[label] = true
		labels[id] = label
	return labels


func _archetype_by_id(archetype_id: StringName) -> EmployeeArchetypeData:
	for archetype in ARCHETYPES:
		if archetype.id == archetype_id:
			return archetype
	return null


## Role a candidate is hired into. Startup and Freelancer only offer
## developers; Enterprise splits the meeting coordinator and the productivity
## expert into the coordination and acquisition roles (OQ-37).
func _role_for(archetype: EmployeeArchetypeData) -> StringName:
	if _progression.get_stage() != CompanyProgression.STAGE_ENTERPRISE:
		return ROLE_DEVELOPMENT
	match archetype.id:
		&"coordinador_reuniones":
			return ROLE_ADMINISTRATIVE
		&"experto_parecer_productivo":
			return ROLE_ADMINISTRATIVE
		_:
			return ROLE_DEVELOPMENT


func _occupied_stations() -> Dictionary[StringName, bool]:
	var occupied: Dictionary[StringName, bool] = {}
	for employee in _employees.values():
		occupied[employee.station_id] = true
	return occupied


func _free_station_ids() -> Array[StringName]:
	var free: Array[StringName] = []
	for station in get_stations():
		if station["free"]:
			free.append(station["id"])
	return free


static func _attributes(productivity: float, social: float, discipline: float, scrolltok: float) -> Dictionary:
	return {
		"productivity": roundi(productivity * ATTRIBUTE_SCALE),
		"social": roundi(social * ATTRIBUTE_SCALE),
		"discipline": roundi(discipline * ATTRIBUTE_SCALE),
		"scrolltok": roundi(scrolltok * ATTRIBUTE_SCALE),
	}


static func _has_fields(record: Variant, fields: Dictionary[String, int]) -> bool:
	if not (record is Dictionary) or record.size() != fields.size():
		return false
	for key in fields:
		if not record.has(key) or typeof(record[key]) != fields[key]:
			return false
	return true


func _warn(message: String) -> bool:
	push_warning("%s: %s" % [WARNING_PREFIX, message])
	return false
