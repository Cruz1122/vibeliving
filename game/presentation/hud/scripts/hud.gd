extends Control
## Always-visible HUD with the four well-being bars. Read-only: it only displays
## values it receives and never emits intents.
## Contract: docs/contracts/presentation_hud.md (#9, status: proposed).
## Look and feel (animation, tints, pulse, sleep and dopamine screen effects)
## comes from [member style].

## Canonical bar ids shared with the vitals contract (#35) and AppRoot (#78).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
const STRESS_ID: StringName = &"stress"
const SLEEP_ID: StringName = &"sleep"
const DOPAMINE_ID: StringName = &"dopamine"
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
var _dopamine_strength: float = 0.0
var _dopamine_time: float = 0.0
var _breath_phase: float = 0.0
var _comet_phase: float = 0.0

@onready var _stress_tint: ColorRect = $StressTint
@onready var _sleep_tint: ColorRect = $SleepTint
@onready var _dopamine_aura: ColorRect = $DopamineAura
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


## Current strength (0-1) of the dopamine "mystical lucidity" screen effect.
func get_dopamine_effect_strength() -> float:
	return _dopamine_strength


## Laps travelled so far by the dopamine border comets.
func get_dopamine_comet_phase() -> float:
	return _comet_phase


func _process(delta: float) -> void:
	_process_sleep(delta)
	_process_dopamine(delta)


## 0 at or below [param start], rising smoothly to 1 at a full bar.
func _ramp(value: float, start: float) -> float:
	if value <= start:
		return 0.0
	return smoothstep(start, 1.0, value) if start < 1.0 else 1.0


func _process_dopamine(delta: float) -> void:
	var target: float = _ramp(_values[DOPAMINE_ID], style.dopamine_screen_start)
	_dopamine_strength = move_toward(_dopamine_strength, target, delta * style.dopamine_fade_speed)
	_dopamine_aura.visible = _dopamine_strength > 0.001
	if not _dopamine_aura.visible:
		return
	var breath: float = 0.5
	if not style.reduce_motion:
		_dopamine_time += delta
		_breath_phase += delta / style.dopamine_breath_period
		breath = 0.5 + 0.5 * sin(_breath_phase * TAU)
		_comet_phase += delta * lerpf(style.dopamine_comet_speed_min, style.dopamine_comet_speed_max, _dopamine_strength)
	var material := _dopamine_aura.material as ShaderMaterial
	material.set_shader_parameter(&"strength", _dopamine_strength)
	material.set_shader_parameter(&"anim_time", _dopamine_time)
	material.set_shader_parameter(&"breath", breath)
	material.set_shader_parameter(&"comet_phase", _comet_phase)


func _process_sleep(delta: float) -> void:
	var target: float = _ramp(_values[SLEEP_ID], style.sleep_effect_start)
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
	var dopamine_material := _dopamine_aura.material as ShaderMaterial
	dopamine_material.set_shader_parameter(&"aura_gradient", style.make_iridescent_texture())
	dopamine_material.set_shader_parameter(&"edge_alpha", style.dopamine_aura_alpha)
	dopamine_material.set_shader_parameter(&"aura_speed", 0.0 if style.reduce_motion else style.dopamine_aura_speed)
	dopamine_material.set_shader_parameter(&"saturation_boost", style.dopamine_saturation_boost)
	dopamine_material.set_shader_parameter(&"chromatic_px", 0.0 if style.reduce_motion else style.dopamine_chromatic_px)
	dopamine_material.set_shader_parameter(&"comet_count", 0 if style.reduce_motion else style.dopamine_comet_count)
	dopamine_material.set_shader_parameter(&"comet_tail", style.dopamine_comet_tail)
	dopamine_material.set_shader_parameter(&"comet_width", style.dopamine_comet_width)
	dopamine_material.set_shader_parameter(&"comet_glow", style.dopamine_comet_glow)
	for bar_id in BAR_IDS:
		_rows[bar_id].apply_style(style)
	_refresh_stress_tint()


func _refresh_stress_tint() -> void:
	var active: bool = is_stress_tint_active()
	_stress_tint.visible = active
	_rows[STRESS_ID].set_critical(active)
