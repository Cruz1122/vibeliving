class_name DopamineResistance
extends RefCounted
## Consecutive-use diminishing returns for dopamine sources (OQ-29, WEL-006).
##
## Each source keeps its own counter. Every use multiplies the base gain by
## `0.8` raised to the number of previous uses, with a floor of `0.2` of the
## base gain. Sleeping resets every counter. The formula is provisional until
## R5 signs the balance data.

const DECAY_RATIO: float = 0.8
const FLOOR_RATIO: float = 0.2
const WARNING_PREFIX: String = "DopamineResistance"

var _uses: Dictionary[StringName, int] = {}


## Returns the gain for one use of [param source] and records the use.
## Invalid sources or gains return 0.0 without consuming a use.
func apply(source: StringName, base_gain: float) -> float:
	if source == &"":
		push_warning("%s: source id must not be empty." % WARNING_PREFIX)
		return 0.0
	if not is_finite(base_gain) or base_gain < 0.0:
		push_warning(
			"%s: base gain must be finite and >= 0.0, got %s."
			% [WARNING_PREFIX, base_gain]
		)
		return 0.0
	var uses: int = _uses.get(source, 0)
	var multiplier: float = maxf(float(pow(DECAY_RATIO, uses)), FLOOR_RATIO)
	_uses[source] = uses + 1
	return base_gain * multiplier


## Consecutive uses recorded for [param source] since the last reset.
func get_consecutive_uses(source: StringName) -> int:
	return _uses.get(source, 0)


## Multiplier that the next use of [param source] will receive.
func get_next_multiplier(source: StringName) -> float:
	var uses: int = _uses.get(source, 0)
	return maxf(float(pow(DECAY_RATIO, uses)), FLOOR_RATIO)


## Clears every counter. Sleeping calls this.
func reset() -> void:
	_uses.clear()
