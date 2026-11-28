extends Node
## Stub of the bar state provider, for presentation playgrounds and tests only.
##
## Mirrors the getter/signal that `AppRoot.bind_vitals_to_hud` (#78) expects from the
## real vitals module (#35 / #36). It holds values set by hand and applies no domain
## rules. Delete it once `game/gameplay/vitals/` exists and the contract is approved.

## Emitted every time a stored value actually changes.
signal bar_changed(bar_id: StringName, new_value: float)

## Canonical bar ids shared with the HUD contract (#9) and vitals contract (#35).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]

var _values: Dictionary[StringName, float] = {}


func _init() -> void:
	for bar_id in BAR_IDS:
		_values[bar_id] = 0.0


## Returns the normalized value (0.0-1.0) of [param bar_id], or 0.0 if unknown.
func get_bar_value(bar_id: StringName) -> float:
	if not _values.has(bar_id):
		push_warning("BarStateStub: unknown bar id '%s'." % bar_id)
		return 0.0
	return _values[bar_id]


## Stores a simulated value clamped to 0.0-1.0 and emits [signal bar_changed].
## Returns false (and emits nothing) for unknown ids.
func simulate_bar_value(bar_id: StringName, value: float) -> bool:
	if not _values.has(bar_id):
		push_warning("BarStateStub: unknown bar id '%s'." % bar_id)
		return false
	var clamped: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(_values[bar_id], clamped):
		return true
	_values[bar_id] = clamped
	bar_changed.emit(bar_id, clamped)
	return true
