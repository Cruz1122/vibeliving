extends Control
## Always-visible HUD with the four well-being bars. Read-only: it only displays
## values it receives and never emits intents.
## Contract: docs/contracts/presentation_hud.md (#9, status: proposed).
## Look and feel (animation, tints, pulse, sleep effect) comes from [member style].

## Canonical bar ids shared with the vitals contract (#35) and AppRoot (#78).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
const STRESS_ID: StringName = &"stress"
const SLEEP_ID: StringName = &"sleep"
const DEFAULT_STYLE: HudStyle = preload("res://game/presentation/hud/hud_style_default.tres")

## Tunable parameters. Assign a duplicate before changing values at runtime,
## because the default .tres is shared by every HUD instance.
@export var style: HudStyle = DEFAULT_STYLE:
	set(value):
		style = value if value != null else DEFAULT_STYLE
		if is_node_ready():
			_apply_style()

var _values: Dictionary[StringName, float] = {}
var _sleep_strength: float = 0.0
var _blink_phase: float = 0.0

@onready var _stress_tint: ColorRect = $StressTint
@onready var _sleep_tint: ColorRect = $SleepTint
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
	_apply_style()
	for bar_id in BAR_IDS:
		_rows[bar_id].show_value(_values[bar_id], 0.0)
	_refresh_stress_tint()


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
	_rows[bar_id].show_value(clamped, style.transition_duration)
	if bar_id == STRESS_ID:
		_refresh_stress_tint()


## Last accepted (target) value for [param bar_id]; 0.0 for unknown ids.
func get_bar_value(bar_id: StringName) -> float:
	return _values.get(bar_id, 0.0)


func is_stress_tint_active() -> bool:
	return _values[STRESS_ID] >= style.stress_tint_threshold


## Current strength (0-1) of the dark blue sleep effect.
func get_sleep_effect_strength() -> float:
	return _sleep_strength


func _process(delta: float) -> void:
	var target: float = 0.0
	var sleep: float = _values[SLEEP_ID]
	if sleep > style.sleep_effect_start:
		target = smoothstep(style.sleep_effect_start, 1.0, sleep) if style.sleep_effect_start < 1.0 else 1.0
	_sleep_strength = move_toward(_sleep_strength, target, delta * style.sleep_fade_speed)

	var eyelid: float = 0.0
	if not style.reduce_motion and _sleep_strength > 0.0:
		_blink_phase += delta / style.sleep_blink_period
		var droop: float = 0.55 + 0.45 * sin(_blink_phase * TAU)
		eyelid = style.sleep_eyelid_max * _sleep_strength * _sleep_strength * droop

	var material := _sleep_tint.material as ShaderMaterial
	material.set_shader_parameter(&"strength", _sleep_strength)
	material.set_shader_parameter(&"eyelid", eyelid)
	_sleep_tint.visible = _sleep_strength > 0.001


func _apply_style() -> void:
	var stress_material := _stress_tint.material as ShaderMaterial
	stress_material.set_shader_parameter(&"tint_color", style.stress_tint_color)
	stress_material.set_shader_parameter(&"base_alpha", style.stress_tint_base_alpha)
	stress_material.set_shader_parameter(&"edge_alpha", style.stress_tint_edge_alpha)
	var sleep_material := _sleep_tint.material as ShaderMaterial
	sleep_material.set_shader_parameter(&"tint_color", style.sleep_tint_color)
	sleep_material.set_shader_parameter(&"base_alpha", style.sleep_tint_base_alpha)
	sleep_material.set_shader_parameter(&"edge_alpha", style.sleep_tint_edge_alpha)
	for bar_id in BAR_IDS:
		_rows[bar_id].apply_style(style)
	_refresh_stress_tint()


func _refresh_stress_tint() -> void:
	var active: bool = is_stress_tint_active()
	_stress_tint.visible = active
	_rows[STRESS_ID].set_critical(active)
