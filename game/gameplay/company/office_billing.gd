class_name OfficeBilling
extends RefCounted
## Workstation AI subscriptions of the physical offices. A licence lasts
## [constant CYCLE_DAYS] days and is renewed only while the balance covers it:
## a station that cannot pay level I falls to contingency instead of into debt.
## The offices charge no rent (X-D1): buying one costs only its promotion fee.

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
const KEY_DAY := "day"
const KEY_LICENSES := "licenses"
const KEY_MAPPING := "station_units"
const KEY_PURCHASES := "purchases"

var _economy: EconomyState
var _progression: CompanyProgression
var _day := FIRST_DAY
var _licenses: Dictionary[int, Dictionary] = {}
var _station_units: Dictionary[StringName, int] = {}
var _purchases := 0


func _init(economy: EconomyState, progression: CompanyProgression) -> void:
	_economy = economy
	_progression = progression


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
	_licenses[furniture_unit] = _new_license(legacy_tier, _day + CYCLE_DAYS)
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
	license["due_day"] = _day + CYCLE_DAYS
	return true


## Call after payroll. Renews every licence that is due and still mapped to a
## station. A licence of a removed station is dropped once its prepaid term ends.
func advance_day(day: int) -> void:
	if day <= _day or day < FIRST_DAY:
		return
	_day = day
	var mapped := _station_units.values()
	var due_units: Array[int] = []
	for unit: int in _licenses.keys():
		var license: Dictionary = _licenses[unit]
		if not mapped.has(unit):
			if license["tier"] == 0 or license["due_day"] <= day:
				_licenses.erase(unit)
		elif license["tier"] > 0 and license["due_day"] <= day:
			due_units.append(unit)
	due_units.sort()
	var base_price := TOOLS[1].price_per_5_days
	var renewed: Array[int] = []
	for unit: int in due_units:
		var license: Dictionary = _licenses[unit]
		if _try_pay(base_price, _renewal_id(unit, license, "base")):
			renewed.append(unit)
		else:
			license["tier"] = 0
	for unit: int in renewed:
		var license: Dictionary = _licenses[unit]
		if license["tier"] > 1:
			var premium := TOOLS[license["tier"]].price_per_5_days - base_price
			if not _try_pay(premium, _renewal_id(unit, license, "premium")):
				license["tier"] = 1
		license["due_day"] = day + CYCLE_DAYS


## Moves legacy save clock before station registration; does not settle obligations.
func initialize_legacy(day: int) -> bool:
	if day < FIRST_DAY:
		return false
	_day = day
	_licenses.clear()
	_station_units.clear()
	_purchases = 0
	return true


func to_save() -> Dictionary:
	return {KEY_DAY: _day, KEY_LICENSES: _licenses.duplicate(true), KEY_MAPPING: _station_units.duplicate(),
		KEY_PURCHASES: _purchases}


func from_save(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var day: Variant = data.get(KEY_DAY)
	var licenses: Variant = data.get(KEY_LICENSES)
	var mapping: Variant = data.get(KEY_MAPPING)
	var purchases: Variant = data.get(KEY_PURCHASES)
	# v1.0.0 sections also hold "rent_stage" and "rent_day"; the offices no longer
	# charge rent (X-D1), so both keys are ignored on load and not written back.
	if not (day is int and day >= FIRST_DAY and licenses is Dictionary and mapping is Dictionary \
			and purchases is int and purchases >= 0):
		return false
	var checked: Dictionary[int, Dictionary] = {}
	for unit: Variant in licenses:
		var record: Variant = licenses[unit]
		if not (unit is int and unit >= PERSONAL_UNIT and unit != -1 and record is Dictionary) or record.size() != 2 \
				or not (record.get("tier") is int and record.get("due_day") is int):
			return false
		if record.tier < 0 or record.tier >= TOOLS.size() or record.due_day < FIRST_DAY or record.due_day > day + CYCLE_DAYS:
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
	_purchases = purchases
	return true


func _new_license(tier: int, due_day: int) -> Dictionary:
	return {"tier": tier, "due_day": due_day}


## Charges only when the balance covers [param price]; never leaves it negative.
func _try_pay(price: int, id: StringName) -> bool:
	return _economy.get_balance() >= price and _economy.try_purchase(price, id)


func _renewal_id(unit: int, license: Dictionary, part: String) -> StringName:
	return StringName("office_ai_%d_%d_%s" % [unit, license["due_day"], part])
