extends Control
## Always-visible HUD with the four well-being bars. Read-only: it only displays
## values it receives and never emits intents.
## Contract: docs/contracts/presentation_hud.md (#9, status: proposed).

## Canonical bar ids shared with the vitals contract (#35) and AppRoot (#78).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
const STRESS_ID: StringName = &"stress"

## Stress value at or above which the red tint is shown. The GCD says "at 100% stress".
@export_range(0.0, 1.0, 0.01) var stress_tint_threshold: float = 1.0
## Bar animation length in seconds. PROVISIONAL (R5: bar animation duration)
@export_range(0.0, 2.0, 0.05) var transition_duration: float = 0.25
## Full-screen tint color (red cast + stronger edge glow). PROVISIONAL (R5: tint intensity)
@export var tint_color: Color = Color(0.941, 0.227, 0.227)
## Tint opacity at the screen center and extra opacity toward the edges. PROVISIONAL (R5: tint intensity)
@export_range(0.0, 1.0, 0.01) var tint_base_alpha: float = 0.22
@export_range(0.0, 1.0, 0.01) var tint_edge_alpha: float = 0.6

var _values: Dictionary[StringName, float] = {}

@onready var _tint: ColorRect = $TintOverlay
@onready var _rows: Dictionary[StringName, Node] = {
	&"dopamine": $Margin/Rows/DopamineRow,
	&"sleep": $Margin/Rows/SleepRow,
	&"stress": $Margin/Rows/StressRow,
	&"rumination": $Margin/Rows/RuminationRow,
}


func _init() -> void:
	for bar_id in BAR_IDS:
		_values[bar_id] = 0.0


func _ready() -> void:
	var tint_material := _tint.material as ShaderMaterial
	tint_material.set_shader_parameter(&"tint_color", tint_color)
	tint_material.set_shader_parameter(&"base_alpha", tint_base_alpha)
	tint_material.set_shader_parameter(&"edge_alpha", tint_edge_alpha)
	for bar_id in BAR_IDS:
		_rows[bar_id].show_value(_values[bar_id], 0.0)
	_refresh_tint()


## Shows [param value] (normalized 0.0-1.0, display only) for [param bar_id].
## Out-of-range values are clamped; NaN and unknown ids are ignored with a warning.
func set_bar_value(bar_id: StringName, value: float) -> void:
	if not _values.has(bar_id):
		push_warning("Hud.set_bar_value: unknown bar id '%s'." % bar_id)
		return
	if is_nan(value):
		push_warning("Hud.set_bar_value: NaN for '%s' ignored." % bar_id)
		return
	var clamped: float = clampf(value, 0.0, 1.0)
	_values[bar_id] = clamped
	if not is_node_ready():
		return
	_rows[bar_id].show_value(clamped, transition_duration)
	if bar_id == STRESS_ID:
		_refresh_tint()


## Last accepted (target) value for [param bar_id]; 0.0 for unknown ids.
func get_bar_value(bar_id: StringName) -> float:
	return _values.get(bar_id, 0.0)


func is_stress_tint_active() -> bool:
	return _values[STRESS_ID] >= stress_tint_threshold


func _refresh_tint() -> void:
	var active: bool = is_stress_tint_active()
	_tint.visible = active
	_rows[STRESS_ID].set_critical(active)
