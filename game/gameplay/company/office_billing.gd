class_name OfficeBilling
extends RefCounted
## Office rent and workstation AI subscriptions. Provisional rent values until balance sign-off.

const TOOLS: Array[ToolTierData] = [
	preload("res://game/content/balance/tools/tool_tier_0_contingency.tres"),
	preload("res://game/content/balance/tools/tool_tier_1_optical_studio.tres"),
	preload("res://game/content/balance/tools/tool_tier_2_openvibe.tres"),
	preload("res://game/content/balance/tools/tool_tier_3_vibex.tres"),
	preload("res://game/content/balance/tools/tool_tier_4_pointer_clawd.tres"),
]
const FIRST_DAY := 1
const NO_UNIT := -1
const PERSONAL_UNIT := -2
const CYCLE_DAYS := 5
const INITIAL_TOOL_DAYS := 4
const KEY_DAY := "day"
const KEY_LICENSES := "licenses"
const KEY_MAPPING := "station_units"
const KEY_STAGE := "rent_stage"
const KEY_RENT_DAY := "rent_day"
const KEY_PURCHASES := "purchases"
const RENT_BY_STAGE: Dictionary[StringName, int] = {
	&"freelancer": 0, &"startup": 250, &"enterprise": 1000,
}

var _economy: EconomyState
var _progression: CompanyProgression
var _rent_by_stage: Dictionary[StringName, int] = RENT_BY_STAGE.duplicate()
var _day := FIRST_DAY
var _licenses: Dictionary[int, Dictionary] = {}
var _station_units: Dictionary[StringName, int] = {}
var _rent_stage: StringName = &"freelancer"
var _rent_day := FIRST_DAY
var _purchases := 0


func _init(economy: EconomyState, progression: CompanyProgression, rent_by_stage: Dictionary = {}) -> void:
	_economy = economy
	_progression = progression
	for stage: StringName in rent_by_stage:
		if RENT_BY_STAGE.has(stage) and rent_by_stage[stage] is int and rent_by_stage[stage] >= 0:
			_rent_by_stage[stage] = rent_by_stage[stage]
	_rent_stage = _stage()


## Current mapping station ID -> furniture unit. Licenses survive absent furniture.
func sync_stations(mapping: Dictionary) -> void:
	var synced: Dictionary[StringName, int] = {}
	for station_id: Variant in mapping:
		if not (station_id is StringName) or station_id == &"":
			continue
		var unit: Variant = mapping[station_id]
		if not (unit is int) or unit < PERSONAL_UNIT or unit == -1:
			continue
		synced[station_id] = unit
		if not _licenses.has(unit):
			_licenses[unit] = _new_license(0, _day)
	_station_units = synced


## Registers/migrates legacy station tier without retroactive payment.
func register_station(station_id: StringName, furniture_unit: int, legacy_tier: int = 0) -> bool:
	if station_id == &"" or furniture_unit < PERSONAL_UNIT or furniture_unit == NO_UNIT \
			or legacy_tier < 0 or legacy_tier >= TOOLS.size():
		return false
	if _station_units.has(station_id) and _station_units[station_id] != furniture_unit:
		return false
	_station_units[station_id] = furniture_unit
	if _licenses.has(furniture_unit):
		return true
	_licenses[furniture_unit] = _new_license(legacy_tier, _day + INITIAL_TOOL_DAYS)
	return true


func get_tool_tier(station_id: StringName, legacy_tier: int) -> int:
	if not _station_units.has(station_id):
		return clampi(legacy_tier, 0, TOOLS.size() - 1)
	var unit: int = _station_units[station_id]
	return _licenses[unit]["tier"]


func get_renewal_day(station_id: StringName) -> int:
	if not _station_units.has(station_id):
		return -1
	return _licenses[_station_units[station_id]]["due_day"]


func change_tool(station_id: StringName, tier: int) -> bool:
	if _economy == null or _progression == null or not _station_units.has(station_id) \
			or tier <= 0 or tier >= TOOLS.size():
		return false
	var license: Dictionary = _licenses[_station_units[station_id]]
	if tier == license["tier"]:
		return false
	var tool := TOOLS[tier]
	if not _progression.has_reached(tool.min_stage):
		return false
	_purchases += 1
	var id := StringName("office_tool_%s_%d" % [station_id, _purchases])
	if not _economy.try_purchase(tool.price_per_5_days, id):
		_purchases -= 1
		return false
	license["tier"] = tier
	license["due_day"] = _day + INITIAL_TOOL_DAYS
	return true


## Call after payroll. Rent first, then AI renewals.
func advance_day(day: int) -> void:
	if day <= _day or day < FIRST_DAY:
		return
	_day = day
	var stage := _stage()
	if stage != _rent_stage:
		begin_stage(day)
	elif day - _rent_day >= CYCLE_DAYS:
		_charge_rent(stage, day)
		_rent_day = day
	var due_units: Array[int] = []
	for unit: int in _licenses:
		var license: Dictionary = _licenses[unit]
		if license["tier"] > 0 and license["due_day"] <= day:
			due_units.append(unit)
	due_units.sort()
	var renewed: Array[int] = []
	for unit: int in due_units:
		var license: Dictionary = _licenses[unit]
		var due_id := StringName("office_ai_%d_%d" % [unit, license["due_day"]])
		if _economy.charge_obligation(TOOLS[1].price_per_5_days, StringName(String(due_id) + "_base")):
			renewed.append(unit)
	for unit: int in renewed:
		var license: Dictionary = _licenses[unit]
		var due_id := StringName("office_ai_%d_%d" % [unit, license["due_day"]])
		if license["tier"] > 1:
			var premium := TOOLS[license["tier"]].price_per_5_days - TOOLS[1].price_per_5_days
			if not _economy.try_purchase(premium, StringName(String(due_id) + "_premium")):
				license["tier"] = 1
		license["due_day"] = day + INITIAL_TOOL_DAYS


## Start new stage rent cycle and charge current stage rent immediately.
func begin_stage(day: int) -> void:
	if day < FIRST_DAY or _stage() == _rent_stage:
		return
	_rent_stage = _stage()
	_rent_day = day
	_charge_rent(_rent_stage, day)


## Moves legacy save clock before station registration; does not settle obligations.
func initialize_legacy(day: int) -> bool:
	if day < FIRST_DAY:
		return false
	_day = day
	_rent_stage = _stage()
	_rent_day = day
	_licenses.clear()
	_station_units.clear()
	_purchases = 0
	return true


func to_save() -> Dictionary:
	return {KEY_DAY: _day, KEY_LICENSES: _licenses.duplicate(true), KEY_MAPPING: _station_units.duplicate(),
		KEY_STAGE: _rent_stage, KEY_RENT_DAY: _rent_day, KEY_PURCHASES: _purchases}


func from_save(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var day: Variant = data.get(KEY_DAY)
	var licenses: Variant = data.get(KEY_LICENSES)
	var mapping: Variant = data.get(KEY_MAPPING)
	var stage: Variant = data.get(KEY_STAGE)
	var rent_day: Variant = data.get(KEY_RENT_DAY)
	var purchases: Variant = data.get(KEY_PURCHASES)
	if not (day is int and day >= FIRST_DAY and licenses is Dictionary and mapping is Dictionary and stage is StringName \
			and _rent_by_stage.has(stage) and rent_day is int and rent_day >= FIRST_DAY \
			and rent_day <= day and purchases is int and purchases >= 0):
		return false
	var checked: Dictionary[int, Dictionary] = {}
	for unit: Variant in licenses:
		var record: Variant = licenses[unit]
		if not (unit is int and unit >= PERSONAL_UNIT and unit != -1 and record is Dictionary) or record.size() != 2 \
				or not (record.get("tier") is int and record.get("due_day") is int):
			return false
		if record.tier < 0 or record.tier >= TOOLS.size() or record.due_day < FIRST_DAY or record.due_day > day + INITIAL_TOOL_DAYS:
			return false
		checked[unit] = record.duplicate()
	var checked_mapping: Dictionary[StringName, int] = {}
	for id: Variant in mapping:
		var unit: Variant = mapping[id]
		if not (id is StringName and id != &"" and unit is int and checked.has(unit)):
			return false
		checked_mapping[id] = unit
	_day = day
	_licenses = checked
	_station_units = checked_mapping
	_rent_stage = stage
	_rent_day = rent_day
	_purchases = purchases
	return true


func _new_license(tier: int, due_day: int) -> Dictionary:
	return {"tier": tier, "due_day": due_day}


func _charge_rent(stage: StringName, day: int) -> void:
	var rent := int(_rent_by_stage.get(stage, 0))
	if rent > 0 and _economy != null:
		_economy.charge_obligation(rent, StringName("office_rent_%s_%d" % [stage, day]))


func _stage() -> StringName:
	return _progression.get_stage() if _progression != null else &"freelancer"
