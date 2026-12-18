class_name CompanyProgression
extends RefCounted
## Company stage and the Enterprise ending countdown for one save game (#120).
##
## The stage only moves forward, one step at a time, and only by paying the
## fixed fee of the next stage through the injected `EconomyState`. Debt never
## moves it back (PRG-018). The first promotion to Enterprise records its day,
## and the day change that completes 14 game days after it fires the ending
## once (PRG-020, PRG-021, TIM-012). The countdown is never exposed (PRG-022).

## Emitted once per save, on the day change that completes the Enterprise
## interval. It carries no payload so no listener can learn the remaining days.
signal ending_triggered

const STAGE_FREELANCER: StringName = &"freelancer"
const STAGE_STARTUP: StringName = &"startup"
const STAGE_ENTERPRISE: StringName = &"enterprise"
## Stages in the only order the company can walk them.
const STAGES: Array[StringName] = [STAGE_FREELANCER, STAGE_STARTUP, STAGE_ENTERPRISE]

## Fixed GDD fees (PRG-014). Paying is the only ascent condition.
const STAGE_FEES: Dictionary[StringName, int] = {
	STAGE_STARTUP: 5000,
	STAGE_ENTERPRISE: 100000,
}

## Game days between the first access to Enterprise and the ending (PRG-020).
const ENDING_DELAY_DAYS: int = 14
const NO_DAY: int = -1
const FIRST_DAY: int = 1
## Economy ids live in a namespace shared with every other module.
const PURCHASE_ID_PREFIX: String = "progression_stage_"

const KEY_STAGE: String = "stage"
const KEY_ENTERPRISE_DAY: String = "enterprise_day"
const KEY_ENDING_TRIGGERED: String = "ending_triggered"

const WARNING_PREFIX: String = "CompanyProgression"

var _economy: EconomyState = null
var _stage: StringName = STAGE_FREELANCER
## Day of the promotion to Enterprise, or NO_DAY. Written once.
var _enterprise_day: int = NO_DAY
var _ending_triggered: bool = false


func _init(economy: EconomyState) -> void:
	if economy == null:
		push_warning("%s: created without an economy; every promotion will be rejected" % WARNING_PREFIX)
	_economy = economy


## Current stage: `&"freelancer"`, `&"startup"` or `&"enterprise"`.
func get_stage() -> StringName:
	return _stage


## True when the company already owns [param stage] or a later one. The door
## of a purchased building stays open forever (PRG-018, PRG-019).
func has_reached(stage: StringName) -> bool:
	var index: int = STAGES.find(stage)
	return index != -1 and index <= STAGES.find(_stage)


## The stage the next promotion buys, or `&""` in Enterprise.
func get_next_stage() -> StringName:
	var index: int = STAGES.find(_stage) + 1
	return STAGES[index] if index < STAGES.size() else &""


## Fixed fee of [param stage], or 0 for Freelancer and unknown stages. A door
## uses it to tell the player what is missing (PRG-015).
func get_promotion_fee(stage: StringName) -> int:
	return STAGE_FEES.get(stage, 0)


## Buys [param target_stage] on [param day] when it is the next stage and the
## balance covers its fee. Charges once: the stage itself rejects a repeat, also
## after a load. Leaving no reserve is allowed (PRG-017). Returns false, without
## charging, for any other stage, a non-positive day or a short balance.
func try_promote(target_stage: StringName, day: int) -> bool:
	if _economy == null:
		push_warning("%s: no economy to pay '%s'" % [WARNING_PREFIX, target_stage])
		return false
	if target_stage != get_next_stage() or target_stage == &"":
		push_warning("%s: cannot promote from '%s' to '%s'" % [WARNING_PREFIX, _stage, target_stage])
		return false
	if day < FIRST_DAY:
		push_warning("%s: promotion day must be %d or more, got %d" % [WARNING_PREFIX, FIRST_DAY, day])
		return false
	var purchase_id: StringName = StringName(PURCHASE_ID_PREFIX + String(target_stage))
	if not _economy.try_purchase(STAGE_FEES[target_stage], purchase_id):
		return false
	_stage = target_stage
	# Runs once per save: the stage never returns to Startup.
	if _stage == STAGE_ENTERPRISE:
		_enterprise_day = day
	return true


## Processes the day change to [param day]. Fires `ending_triggered` once,
## when [param day] is at least 14 days after the Enterprise milestone. It
## ignores balance, contracts and staff (PRG-021). Replays change nothing.
func advance_day(day: int) -> void:
	if _ending_triggered or _enterprise_day == NO_DAY:
		return
	if day - _enterprise_day < ENDING_DELAY_DAYS:
		return
	# Set before emitting: a listener that saves or re-enters sees the final state.
	_ending_triggered = true
	ending_triggered.emit()


## Day the company first reached Enterprise, or NO_DAY before that.
func get_enterprise_day() -> int:
	return _enterprise_day


## True once the ending fired in this save. The app passes it to
## `SaveService.finished_source` once the credits end.
func is_ending_triggered() -> bool:
	return _ending_triggered


## Save provider (core_save.md). No side effects.
func to_save() -> Dictionary:
	return {
		KEY_STAGE: _stage,
		KEY_ENTERPRISE_DAY: _enterprise_day,
		KEY_ENDING_TRIGGERED: _ending_triggered,
	}


## Replaces the state with [param data] from `to_save()`. Charges nothing and
## emits nothing, so a load never fires the ending again. Returns false and
## changes nothing for data that `to_save()` could not have produced.
func from_save(data: Dictionary) -> bool:
	var stage: Variant = data.get(KEY_STAGE)
	var enterprise_day: Variant = data.get(KEY_ENTERPRISE_DAY)
	var ending: Variant = data.get(KEY_ENDING_TRIGGERED)
	if not (stage is StringName) or not STAGES.has(stage):
		return _reject("unknown stage %s" % [stage])
	if not (enterprise_day is int) or not (ending is bool):
		return _reject("enterprise day must be an int and the ending flag a bool")
	var in_enterprise: bool = stage == STAGE_ENTERPRISE
	if in_enterprise != (enterprise_day >= FIRST_DAY):
		return _reject("the Enterprise day %d does not match the stage '%s'" % [enterprise_day, stage])
	if not in_enterprise and enterprise_day != NO_DAY:
		return _reject("the Enterprise day %d needs %d before Enterprise" % [enterprise_day, NO_DAY])
	if ending and not in_enterprise:
		return _reject("the ending cannot have fired before Enterprise")
	_stage = stage
	_enterprise_day = enterprise_day
	_ending_triggered = ending
	return true


func _reject(reason: String) -> bool:
	push_warning("%s: save rejected, %s" % [WARNING_PREFIX, reason])
	return false
