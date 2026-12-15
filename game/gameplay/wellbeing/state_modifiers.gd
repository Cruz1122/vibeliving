class_name StateModifiers
extends RefCounted
## Effects of the well-being state on vibecoding and El Aserrador.
##
## Single source of the numbers in sections 2 and 3 of
## `docs/design/requirements/19_state_modifiers.md`. [method evaluate] reads the
## four bars, the rumination buff and psychosis and returns one snapshot; the
## consumers only apply it. Consumable, attribute and tool factors stay with their
## owners and never pass through here.
##
## An instance made with `new()` is neutral: it changes nothing.

## What a row of [constant ROWS] changes.
enum Effect { WORK, ZONE, SWEEP, PHRASE }

const SOURCE_DOPAMINE: StringName = &"dopamine"
const SOURCE_STRESS: StringName = &"stress"
const SOURCE_SLEEP: StringName = &"sleep"
## Flags read as 1.0 when active and 0.0 otherwise.
const SOURCE_BUFF: StringName = &"buff"
const SOURCE_PSYCHOSIS: StringName = &"psychosis"

## Sources that are bars, and the bar a flag source is shown on (psychosis hits sleep).
const BAR_SOURCES: Array[StringName] = [SOURCE_DOPAMINE, SOURCE_STRESS, SOURCE_SLEEP]
const DEBUFF_BAR_OF_SOURCE: Dictionary[StringName, StringName] = {SOURCE_PSYCHOSIS: SOURCE_SLEEP}

## Section 2, one row per effect. A row matches when its source is at least
## `at_least`, or below `below`; thresholds are inclusive. Rows that share a slot
## replace each other, and the last matching row of the slot wins. The winning
## rows of every slot then compose: work, zone and sweep multiply, phrase seconds
## add. Rows marked `penalty` are ignored while the buff is active.
const ROWS: Array[Dictionary] = [
	{"slot": &"dopamine_work", "source": SOURCE_DOPAMINE, "at_least": 0.75, "effect": Effect.WORK, "value": 1.20},
	{"slot": &"dopamine_phrase", "source": SOURCE_DOPAMINE, "at_least": 0.75, "effect": Effect.PHRASE, "value": 0.5},
	{"slot": &"dopamine_phrase", "source": SOURCE_DOPAMINE, "below": 0.25, "effect": Effect.PHRASE, "value": -1.0},
	{"slot": &"stress_zone", "source": SOURCE_STRESS, "at_least": 0.70, "effect": Effect.ZONE, "value": 0.85, "penalty": true},
	{"slot": &"stress_zone", "source": SOURCE_STRESS, "at_least": 0.90, "effect": Effect.ZONE, "value": 0.70, "penalty": true},
	{"slot": &"stress_phrase", "source": SOURCE_STRESS, "at_least": 0.90, "effect": Effect.PHRASE, "value": -1.0},
	{"slot": &"sleep_zone", "source": SOURCE_SLEEP, "at_least": 0.70, "effect": Effect.ZONE, "value": 0.90, "penalty": true},
	{"slot": &"sleep_zone", "source": SOURCE_SLEEP, "at_least": 0.90, "effect": Effect.ZONE, "value": 0.85, "penalty": true},
	{"slot": &"sleep_phrase", "source": SOURCE_SLEEP, "at_least": 0.90, "effect": Effect.PHRASE, "value": -1.0},
	{"slot": &"sleep_phrase", "source": SOURCE_PSYCHOSIS, "at_least": 1.0, "effect": Effect.PHRASE, "value": -2.0},
	{"slot": &"buff_work", "source": SOURCE_BUFF, "at_least": 1.0, "effect": Effect.WORK, "value": 2.0},
	{"slot": &"buff_sweep", "source": SOURCE_BUFF, "at_least": 1.0, "effect": Effect.SWEEP, "value": 1.3},
	{"slot": &"buff_phrase", "source": SOURCE_BUFF, "at_least": 1.0, "effect": Effect.PHRASE, "value": 3.0},
]

## The zone never drops below these shares of the bar, nor exceeds the bar. The
## ramp holds its own, wider floor (`min_zone_ratio`); this one only bounds the
## wellbeing penalties applied on top of it.
const ZONE_FLOOR: float = 0.05
## The buff paints the zone over the whole bar: every press in it is a hit.
const BUFF_ZONE_FLOOR: float = 1.0
const ZONE_CEILING: float = 1.0
## A phrase of El Aserrador never lasts less than this.
const MIN_PHRASE_SECONDS: float = 3.0

## Snapshot read by the consumers. Recomputed on every evaluate(); never stored
## as authoritative state.
var work_multiplier: float = 1.0
var zone_multiplier: float = 1.0
var zone_floor: float = ZONE_FLOOR
## True during the buff: the stress and sleep zone rows did not apply.
var ignores_zone_penalties: bool = false
var sweep_multiplier: float = 1.0
var phrase_seconds_delta: float = 0.0
## True during psychosis: vibecoding shows a decoy zone that never counts.
var has_decoy_zone: bool = false


## Evaluates [constant ROWS] for [param bars], keyed by the `VitalsState` bar ids
## with values in `[0.0, 1.0]`. A missing bar reads as 0.0.
static func evaluate(bars: Dictionary, buff_active: bool, psychosis_active: bool) -> StateModifiers:
	var winners: Dictionary = _winning_rows(bars, buff_active, psychosis_active)
	var result := StateModifiers.new()
	for row: Dictionary in winners.values():
		var value: float = row["value"]
		match row["effect"]:
			Effect.WORK:
				result.work_multiplier *= value
			Effect.ZONE:
				result.zone_multiplier *= value
			Effect.SWEEP:
				result.sweep_multiplier *= value
			Effect.PHRASE:
				result.phrase_seconds_delta += value
	result.ignores_zone_penalties = buff_active
	result.zone_floor = BUFF_ZONE_FLOOR if buff_active else ZONE_FLOOR
	# A bar that is all zone has no room for a decoy.
	result.has_decoy_zone = psychosis_active and not buff_active
	return result


## Bars that currently carry a negative modifier (a zone, work or sweep factor
## below 1, or a shorter phrase), keyed by bar id with value 1.0. A bar with no
## negative modifier is absent. The HUD marks these bars as debuffed.
static func debuffed_bars(bars: Dictionary, buff_active: bool, psychosis_active: bool) -> Dictionary:
	var debuffed: Dictionary = {}
	for row: Dictionary in _winning_rows(bars, buff_active, psychosis_active).values():
		var bar: StringName = DEBUFF_BAR_OF_SOURCE.get(row["source"], row["source"])
		if not bar in BAR_SOURCES:
			continue
		var value: float = row["value"]
		var negative: bool = value < 0.0 if row["effect"] == Effect.PHRASE else value < 1.0
		if negative:
			debuffed[bar] = 1.0
	return debuffed


## The last matching row of every slot, keyed by slot. Penalty rows do not match
## while the buff is active.
static func _winning_rows(bars: Dictionary, buff_active: bool, psychosis_active: bool) -> Dictionary:
	var sources: Dictionary = bars.duplicate()
	sources[SOURCE_BUFF] = 1.0 if buff_active else 0.0
	sources[SOURCE_PSYCHOSIS] = 1.0 if psychosis_active else 0.0
	var winners: Dictionary = {}
	for row: Dictionary in ROWS:
		if buff_active and row.get("penalty", false):
			continue
		if _matches(row, float(sources.get(row["source"], 0.0))):
			winners[row["slot"]] = row
	return winners


## Inclusive threshold check that tolerates float drift, so a bar that reached
## 0.7 through sums such as 0.5 + 0.2 still counts as 0.7.
static func reaches(value: float, threshold: float) -> bool:
	return value >= threshold or is_equal_approx(value, threshold)


## Zone width for [param ramp_zone], the per-hit ramp of VibecodingSession.
func apply_zone(ramp_zone: float) -> float:
	return clampf(ramp_zone * zone_multiplier, zone_floor, ZONE_CEILING)


## Seconds one sweep takes for [param ramp_seconds], the per-hit sweep ramp.
func apply_sweep(ramp_seconds: float) -> float:
	return ramp_seconds * sweep_multiplier


## Seconds per phrase for [param base_seconds], the base of the meeting plus the
## communication bonus. The floor applies to the total.
func apply_phrase_seconds(base_seconds: float) -> float:
	return maxf(base_seconds + phrase_seconds_delta, MIN_PHRASE_SECONDS)


static func _matches(row: Dictionary, value: float) -> bool:
	if row.has("at_least"):
		return reaches(value, float(row["at_least"]))
	return not reaches(value, float(row["below"]))
