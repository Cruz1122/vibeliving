extends Node
## Throwaway stand-in for the vibecoding rules of R2 (#117): same names, no real
## formula. Only the playground and the tests use it; delete it when #117 lands.

signal attempt_resolved(hit: bool, work_added: float)
signal session_finished(reason: StringName)

@export var zone_width: float = 0.2      # GDD p. 17
@export var zone_center: float = 0.6     # PROVISIONAL (R5: zone position; approx. GDD figure 4)
@export var work_required: float = 20.0  # PROVISIONAL (R5: size of a project)
@export var work_per_hit: float = 1.0    # PROVISIONAL (R5, #117)
@export var miss_cost: float = 0.5       # PROVISIONAL (R5, OQ-52)
@export var start_quality: float = 80.0  # PROVISIONAL (R5, OQ-52)

var _work: float = 0.0
var _quality: float = 0.0


func start() -> void:
	_work = 0.0
	_quality = start_quality


func attempt(indicator_position: float) -> void:
	if _work >= work_required:
		return
	var hit: bool = absf(indicator_position - zone_center) <= zone_width * 0.5
	var added: float = minf(work_per_hit, work_required - _work) if hit else 0.0
	_work += added
	if not hit:
		_quality = maxf(_quality - miss_cost, 0.0)
	attempt_resolved.emit(hit, added)
	if _work >= work_required:
		session_finished.emit(&"completed")


## 0.0-1.0
func get_progress() -> float:
	return _work / work_required


## 0.0-1.0
func get_quality() -> float:
	return _quality / 100.0
