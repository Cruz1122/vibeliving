class_name EmployeeState
extends RefCounted
## Mutable state of one hired employee (#166).
##
## Each employee owns its own [VitalsState], so the four well-being bars use the
## same ids and scale as the player and never leak between employees. Experience
## only grows during worked hours. The daily quality contribution is derived
## from the hours tracked for the current workday (OQ-38, OQ-39).

const WARNING_PREFIX: String = "EmployeeState"
const ATTRIBUTE_SCALE: float = 100.0
## A buff with less than this left (a float rounding residue) counts as spent.
const BUFF_EPSILON_HOURS: float = 0.000001
const ROLE_DEVELOPMENT: StringName = &"development"
const ROLE_ADMINISTRATIVE: StringName = &"administrative"
const ROLES: Array[StringName] = [ROLE_DEVELOPMENT, ROLE_ADMINISTRATIVE]

const SAVE_FIELDS: Dictionary[String, int] = {
	"name": TYPE_STRING,
	"level": TYPE_STRING_NAME,
	"role": TYPE_STRING_NAME,
	"admin_duty": TYPE_STRING_NAME,
	"salary": TYPE_INT,
	"rate": TYPE_FLOAT,
	"productivity": TYPE_FLOAT,
	"social": TYPE_FLOAT,
	"discipline": TYPE_FLOAT,
	"scrolltok": TYPE_FLOAT,
	"station": TYPE_STRING_NAME,
	"project": TYPE_STRING_NAME,
	"distracted": TYPE_BOOL,
	"experience": TYPE_FLOAT,
	"distracted_hours": TYPE_FLOAT,
	"shift_hours": TYPE_FLOAT,
	"rumination_buff_hours": TYPE_FLOAT,
	"vitals": TYPE_DICTIONARY,
}

## Employee record written by CompanyState before roles, social and vitals.
const LEGACY_SAVE_FIELDS: Dictionary[String, int] = {
	"name": TYPE_STRING,
	"level": TYPE_STRING_NAME,
	"salary": TYPE_INT,
	"rate": TYPE_FLOAT,
	"productivity": TYPE_FLOAT,
	"discipline": TYPE_FLOAT,
	"scrolltok": TYPE_FLOAT,
	"station": TYPE_STRING_NAME,
	"project": TYPE_STRING_NAME,
	"distracted": TYPE_BOOL,
}

var display_name: String = ""
## Source archetype preset id (`&""` on v1.0.0 saves written before T-419).
var archetype_id: StringName = &""
var level: StringName = &"junior"
var role: StringName = ROLE_DEVELOPMENT
var admin_duty: StringName = &""
var salary: int = 0
var work_units_per_hour: float = 4.0
var productivity: float = 0.5
var social: float = 0.5
var discipline: float = 0.5
var scrolltok: float = 0.5
var station_id: StringName = &""
var project_id: StringName = &""
var distracted: bool = false
var distraction_hour: int = -1
var experience: float = 0.0
## Hours of the current workday spent on the assigned project.
var shift_hours: float = 0.0
## Hours of the current workday spent distracted.
var distracted_hours: float = 0.0
## Hours of the current workday worked on each project, so a reassignment keeps
## the quality effect of the work already done on the project it was done for.
var project_hours: Dictionary[StringName, float] = {}
## Game hours left in the current rumination buff.
var rumination_buff_hours: float = 0.0
var vitals: VitalsState


func _init(config: EmployeeVitalsConfig = null) -> void:
	vitals = VitalsState.new()
	if config == null:
		return
	vitals.set_bar_value(&"dopamine", config.initial_dopamine)
	vitals.set_bar_value(&"sleep", config.initial_sleep)
	vitals.set_bar_value(&"stress", config.initial_stress)
	vitals.set_bar_value(&"rumination", config.initial_rumination)


## Builds the mutable state of a hire from its archetype preset (EMP-004).
static func create(
	archetype: EmployeeArchetypeData,
	station_id: StringName,
	config: EmployeeVitalsConfig,
	role: StringName = ROLE_DEVELOPMENT
) -> EmployeeState:
	var employee: EmployeeState = EmployeeState.new(config)
	employee.display_name = archetype.display_name
	employee.archetype_id = archetype.id
	employee.level = archetype.level
	employee.role = role
	employee.salary = archetype.daily_salary
	employee.work_units_per_hour = archetype.work_units_per_hour
	employee.productivity = archetype.productivity
	employee.social = archetype.social
	employee.discipline = archetype.discipline
	employee.scrolltok = archetype.scrolltok_dependency
	employee.station_id = station_id
	return employee


## True for the role that vibecodes and produces project work (EMP-002).
func is_development() -> bool:
	return role == ROLE_DEVELOPMENT


func get_bar_value(bar_id: StringName) -> float:
	return vitals.get_bar_value(bar_id)


func get_bar_capacity(bar_id: StringName) -> float:
	return vitals.get_bar_capacity(bar_id)


## Snapshot of the four bars, keyed by the canonical HUD ids.
func get_bars() -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for bar_id: StringName in VitalsState.BAR_IDS:
		result[bar_id] = vitals.get_bar_value(bar_id)
	return result


func set_bar_value(bar_id: StringName, value: float) -> bool:
	return vitals.set_bar_value(bar_id, value)


## Adds [param delta] and clamps the result to the bar capacity, without the
## out-of-range warning that a raw read-modify-write would raise.
func adjust_bar_value(bar_id: StringName, delta: float) -> bool:
	var capacity: float = vitals.get_bar_capacity(bar_id)
	var next: float = clampf(vitals.get_bar_value(bar_id) + delta, 0.0, capacity)
	return vitals.set_bar_value(bar_id, next)


## Stress on the 0-100 design scale. Automation uses it for the error chance.
func get_stress_points() -> float:
	return vitals.get_bar_value(&"stress") * 100.0


## Experience productivity multiplier (EMP-010, GDD-D3):
## 1 + experience_factor_cap * min(experience / experience_hours_to_cap, 1).
func get_experience_factor(config: EmployeeVitalsConfig) -> float:
	if config.experience_factor_cap <= 0.0 or config.experience_hours_to_cap <= 0.0:
		return 1.0
	return 1.0 + config.experience_factor_cap * minf(experience / config.experience_hours_to_cap, 1.0)


## Wellbeing productivity multiplier (EMP-010, GDD-D3): applies the high-stress
## penalty at or above stressed_productivity_threshold, combined with the
## rumination buff when active. Sleep is display-only (GDD-D3).
func get_wellbeing_factor(config: EmployeeVitalsConfig) -> float:
	var stress_factor: float = (
		config.stressed_productivity_factor
		if get_stress_points() >= config.stressed_productivity_threshold
		else 1.0
	)
	return stress_factor * get_productivity_multiplier(config)


## State factor of the rumination buff for the hour that starts now. A bar that
## is already full counts even when no buff was scheduled, so a loaded or
## externally filled state never loses the effect.
func get_productivity_multiplier(config: EmployeeVitalsConfig) -> float:
	if config.rumination_buff_hours <= 0:
		return 1.0
	if rumination_buff_hours > 0 or is_equal_approx(get_bar_value(&"rumination"), 1.0):
		return config.rumination_productivity_multiplier
	return 1.0


## Applies one worked hour to the bars, experience and daily counters. A full
## rumination bar schedules the x1.5 buff for the next worked hour (OQ-39).
## Experience only grows for development employees with an assigned project
## when [param grant_experience] is true (EMP-011).
func finish_work_hour(
	config: EmployeeVitalsConfig,
	was_distracted: bool,
	late_project: bool,
	hours: float,
	grant_experience: bool = true
) -> void:
	var buff_active: bool = (
		config.rumination_buff_hours > 0
		and (rumination_buff_hours > 0 or is_equal_approx(get_bar_value(&"rumination"), 1.0))
	)
	shift_hours += hours
	if project_id != &"":
		project_hours[project_id] = project_hours.get(project_id, 0.0) + hours
	if was_distracted:
		distracted_hours += hours
		adjust_bar_value(&"dopamine", config.dopamine_per_hour_distracted * hours)
		adjust_bar_value(&"stress", config.stress_per_hour_distracted * hours)
	else:
		adjust_bar_value(&"dopamine", config.dopamine_per_hour_working * hours)
		adjust_bar_value(&"stress", config.stress_per_hour_late_project * hours if late_project else config.stress_per_hour_working * hours)
		adjust_bar_value(&"rumination", config.rumination_per_hour_working * hours)
		if grant_experience and is_development() and project_id != &"":
			experience += config.experience_per_hour * hours
	adjust_bar_value(&"sleep", config.sleep_per_hour_workday * hours)
	if buff_active:
		# Elapsed game time, not whole-hour crossings of the shift clock: the buff is
		# 60 minutes from the fill whatever the step size (A06-028).
		rumination_buff_hours = maxf(rumination_buff_hours - hours, 0.0)
		if rumination_buff_hours <= BUFF_EPSILON_HOURS:
			rumination_buff_hours = 0.0
			set_bar_value(&"rumination", 0.0)
	if not was_distracted and rumination_buff_hours == 0.0 and is_equal_approx(get_bar_value(&"rumination"), 1.0):
		rumination_buff_hours = config.rumination_buff_hours


## True when the day was mostly distracted or ended at the stress threshold.
func is_poor_workday(config: EmployeeVitalsConfig) -> bool:
	if shift_hours <= 0.0:
		return false
	if distracted_hours > shift_hours * 0.5:
		return true
	return get_stress_points() >= config.stressed_quality_threshold


## Quality delta of the whole workday (OQ-38): -2 after a poor day, +1 for a
## calm senior, otherwise 0. [method get_daily_quality_deltas] splits it by project.
func get_daily_quality_delta(config: EmployeeVitalsConfig) -> float:
	if shift_hours <= 0.0:
		return 0.0
	if is_poor_workday(config):
		return config.poor_day_quality_delta
	if level == &"senior":
		return config.calm_senior_quality_delta
	return 0.0


## The daily delta split across the projects worked on today, in proportion to
## the hours spent on each. A project with no hours gets nothing.
func get_daily_quality_deltas(config: EmployeeVitalsConfig) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	var delta: float = get_daily_quality_delta(config)
	var total: float = 0.0
	for hours: float in project_hours.values():
		total += hours
	if is_zero_approx(delta) or total <= 0.0:
		return result
	for id: StringName in project_hours:
		result[id] = delta * project_hours[id] / total
	return result


## Clears the per-workday counters after the night. Bars and experience stay.
func start_new_day() -> void:
	distracted = false
	distraction_hour = -1
	shift_hours = 0.0
	distracted_hours = 0.0
	project_hours.clear()
	rumination_buff_hours = 0.0


func get_attributes() -> Dictionary:
	return {
		"productivity": roundi(productivity * ATTRIBUTE_SCALE),
		"social": roundi(social * ATTRIBUTE_SCALE),
		"discipline": roundi(discipline * ATTRIBUTE_SCALE),
		"scrolltok": roundi(scrolltok * ATTRIBUTE_SCALE),
	}


func to_save() -> Dictionary:
	return {
		"name": display_name,
		"archetype_id": archetype_id,
		"level": level,
		"role": role,
		"admin_duty": admin_duty,
		"salary": salary,
		"rate": work_units_per_hour,
		"productivity": productivity,
		"social": social,
		"discipline": discipline,
		"scrolltok": scrolltok,
		"station": station_id,
		"project": project_id,
		"distracted": distracted,
		"experience": experience,
		"distracted_hours": distracted_hours,
		"shift_hours": shift_hours,
		"rumination_buff_hours": rumination_buff_hours,
		"vitals": vitals.to_save(),
		"project_hours": project_hours.duplicate(),
	}


## Replaces this state with a save record. Returns false, changing nothing, for
## a record that [method to_save] could not have produced. A company employee
## record from before roles and vitals is accepted: the role is development,
## social is 0.5, experience and the workday counters are 0, and the bars stay
## at the values this instance was constructed with.
func from_save(data: Dictionary) -> bool:
	# "project_hours" and "archetype_id" came after v1.0.0: strip optional fields
	# before the strict field checks and supply tolerant defaults when absent.
	# v1.0.0 stored the buff as integer hours; read it as the same number of hours.
	if data.get("rumination_buff_hours") is int:
		data = data.duplicate()
		data["rumination_buff_hours"] = float(data["rumination_buff_hours"])
	var saved_project_hours: Variant = data.get("project_hours")
	var saved_archetype_id: Variant = data.get("archetype_id")
	if data.has("project_hours") or data.has("archetype_id"):
		data = data.duplicate()
		data.erase("project_hours")
		data.erase("archetype_id")
	var restored_archetype_id: StringName = &""
	if saved_archetype_id != null:
		if not (saved_archetype_id is StringName):
			return _reject("archetype_id must be a StringName")
		restored_archetype_id = saved_archetype_id
	var restored_project_hours: Dictionary[StringName, float] = {}
	if saved_project_hours != null:
		if not (saved_project_hours is Dictionary):
			return _reject("project hours must be a dictionary")
		for id: Variant in saved_project_hours:
			var hours: Variant = saved_project_hours[id]
			if not (id is StringName) or not (hours is float) or not is_finite(hours) or hours < 0.0:
				return _reject("project hours must map project ids to non-negative hours")
			restored_project_hours[id] = hours
	var record: Dictionary = data
	var legacy: bool = not _has_fields(data, SAVE_FIELDS)
	if legacy:
		if data is Dictionary and data.size() == SAVE_FIELDS.size() - 1:
			var migrated: Dictionary = data.duplicate()
			migrated["admin_duty"] = &""
			if migrated.get("role") == &"coordination":
				migrated["role"] = ROLE_ADMINISTRATIVE
				migrated["admin_duty"] = &"crews"
			elif migrated.get("role") == &"acquisition":
				migrated["role"] = ROLE_ADMINISTRATIVE
			if _has_fields(migrated, SAVE_FIELDS):
				record = migrated
				legacy = false
		if legacy:
			if not _has_fields(data, LEGACY_SAVE_FIELDS):
				return _reject("wrong fields")
			record = data.duplicate()
			record["role"] = ROLE_DEVELOPMENT
			record["admin_duty"] = &""
			record["social"] = 0.5
			record["experience"] = 0.0
			record["distracted_hours"] = 0.0
			record["shift_hours"] = 0.0
			record["rumination_buff_hours"] = 0.0
	if record["salary"] < 0 or record["rumination_buff_hours"] < 0:
		return _reject("salary and buff hours cannot be negative")
	for field: String in ["rate", "productivity", "social", "discipline", "scrolltok", "experience", "distracted_hours", "shift_hours"]:
		var value: float = record[field]
		if not is_finite(value) or value < 0.0:
			return _reject("field '%s' must be finite and non-negative" % field)
	for field: String in ["productivity", "social", "discipline", "scrolltok"]:
		if float(record[field]) > 1.0:
			return _reject("field '%s' must be within [0, 1]" % field)
	if not EmployeeArchetypeData.VALID_LEVELS.has(record["level"]):
		return _reject("unknown level '%s'" % [record["level"]])
	if not ROLES.has(record["role"]):
		return _reject("unknown role '%s'" % [record["role"]])
	if (not [StringName(""), &"crews", &"operations"].has(record["admin_duty"])) \
			or (record["role"] != ROLE_ADMINISTRATIVE and record["admin_duty"] != &""):
		return _reject("invalid administrative duty")
	var restored_vitals: VitalsState = VitalsState.new()
	var vitals_data: Dictionary = vitals.to_save() if legacy else record["vitals"]
	if not restored_vitals.from_save(vitals_data):
		return _reject("invalid vitals")
	display_name = record["name"]
	archetype_id = restored_archetype_id
	level = record["level"]
	role = record["role"]
	admin_duty = record["admin_duty"]
	salary = record["salary"]
	work_units_per_hour = record["rate"]
	productivity = record["productivity"]
	social = record["social"]
	discipline = record["discipline"]
	scrolltok = record["scrolltok"]
	station_id = record["station"]
	project_id = record["project"]
	distracted = record["distracted"]
	experience = record["experience"]
	distracted_hours = record["distracted_hours"]
	shift_hours = record["shift_hours"]
	rumination_buff_hours = record["rumination_buff_hours"]
	if saved_project_hours == null and project_id != &"" and shift_hours > 0.0:
		restored_project_hours[project_id] = shift_hours
	project_hours = restored_project_hours
	vitals = restored_vitals
	return true


static func _has_fields(record: Variant, fields: Dictionary[String, int]) -> bool:
	if not (record is Dictionary) or record.size() != fields.size():
		return false
	for key: String in fields:
		if not record.has(key) or typeof(record[key]) != fields[key]:
			return false
	return true


func _reject(reason: String) -> bool:
	push_warning("%s: save record rejected: %s" % [WARNING_PREFIX, reason])
	return false
