extends Node
## Throwaway stand-in for the vibecoding rules of R2 (#117): same names, no real
## formula. Only the playground and the tests use it; delete it when #117 lands.
## The zone rule (a hit narrows it, a miss widens it, a wider zone gives less work)
## and elucubration (every press is a hit) are simulated here so the screen can be
## seen; how much and when is R2's, balanced by R5.

signal attempt_resolved(hit: bool, work_added: float)
signal session_finished(reason: StringName)
## The width of the zone changed (the playground forwards it to set_zone).
signal zone_changed(width: float)

@export var start_zone_width: float = 0.2  # GDD p. 17
@export var zone_center: float = 0.6     # PROVISIONAL (R5: zone position; approx. GDD figure 4)
@export var work_required: float = 20.0  # PROVISIONAL (R5: size of a project)
@export var work_per_hit: float = 1.0    # PROVISIONAL (R5, #117) work of a hit at the starting width
@export var miss_cost: float = 0.5       # PROVISIONAL (R5, OQ-52)
@export var start_quality: float = 80.0  # PROVISIONAL (R5, OQ-52)
@export_group("Zone rule")
## Width x this after a hit. # PROVISIONAL (R2/R5)
@export var zone_hit_factor: float = 0.85
## Width x this after a miss. # PROVISIONAL (R2/R5)
@export var zone_miss_factor: float = 1.2
## Narrowest zone (#117: "la zona nunca baja del 8 %"). # PROVISIONAL (R2/R5)
@export var zone_min: float = 0.08
## Widest zone. # PROVISIONAL (R2/R5)
@export var zone_max: float = 0.4
@export_group("")
## Elucubration (#117 / HUD): every press counts as a hit and the zone does not
## change while it lasts. # PROVISIONAL (R2/R5)
@export var elucubration_active: bool = false

## Current width of the zone, 0.0-1.0. The playground slider may set it directly.
var zone_width: float = 0.2
var _work: float = 0.0
var _quality: float = 0.0


func start() -> void:
	_work = 0.0
	_quality = start_quality
	_set_width(start_zone_width)


func attempt(indicator_position: float) -> void:
	if _work >= work_required:
		return
	var hit: bool = elucubration_active or absf(indicator_position - zone_center) <= zone_width * 0.5
	var added: float = minf(get_work_per_hit(), work_required - _work) if hit else 0.0
	_work += added
	if not hit:
		_quality = maxf(_quality - miss_cost, 0.0)
	if not elucubration_active:
		_set_width(clampf(zone_width * (zone_hit_factor if hit else zone_miss_factor), zone_min, zone_max))
	attempt_resolved.emit(hit, added)
	if _work >= work_required:
		session_finished.emit(&"completed")


## Work of a hit now: a wider zone than the starting one gives less, a narrower one
## more. # PROVISIONAL (R2/R5)
func get_work_per_hit() -> float:
	return work_per_hit * start_zone_width / maxf(zone_width, 0.001)


## 0.0-1.0
func get_progress() -> float:
	return _work / work_required


## 0.0-1.0
func get_quality() -> float:
	return _quality / 100.0


func _set_width(width: float) -> void:
	if is_equal_approx(width, zone_width):
		zone_width = width
		return
	zone_width = width
	zone_changed.emit(width)
