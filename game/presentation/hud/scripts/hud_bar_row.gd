extends HBoxContainer
## One HUD row: icon, outlined name and a pill bar with the percentage inside.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md). Effect parameters come from HudStyle.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")
const BarIcon = preload("res://game/presentation/hud/scripts/hud_bar_icon.gd")

## Animated effect of this bar. Its parameters live in HudStyle.
enum Effect { NONE, RAINBOW, PULSE, LIQUID }

@export var display_name: String = ""
@export var icon_kind: BarIcon.Kind = BarIcon.Kind.BRAIN
@export var fill_color: Color = Color.WHITE
@export var effect: Effect = Effect.NONE
## Fill color while the row is critical (transparent = no change).
@export var critical_color: Color = Color(0, 0, 0, 0)

var _style: HudStyle
var _shown: float = 0.0
var _critical: bool = false
var _tween: Tween
var _material: ShaderMaterial
var _time: float = 0.0
var _phase: float = 0.0
var _intensity: float = 0.0
var _slosh: float = 0.0

@onready var _icon: Control = $Icon
@onready var _name_label: Label = $Name
@onready var _bar: ColorRect = $Bar
@onready var _percent_label: Label = $Bar/Percent


func _ready() -> void:
	_name_label.text = display_name
	_icon.kind = icon_kind
	_icon.color = fill_color
	_material = ShaderMaterial.new()
	_material.shader = PillBarShader
	_material.set_shader_parameter(&"track_color", Palette.TRACK)
	_material.set_shader_parameter(&"border_color", Palette.BAR_BORDER)
	_bar.material = _material
	_bar.resized.connect(_on_bar_resized)
	_on_bar_resized()
	_refresh_fill()
	_apply(_shown)


## Applies the shared HUD style (font size, effect parameters).
func apply_style(style: HudStyle) -> void:
	_style = style
	if is_node_ready():
		_percent_label.add_theme_font_size_override(&"font_size", style.percent_font_size)
		if effect == Effect.RAINBOW:
			_material.set_shader_parameter(&"fill_gradient", style.make_iridescent_texture())


## Moves the shown value to [param target] over [param duration] seconds (0 = instant).
func show_value(target: float, duration: float) -> void:
	if effect == Effect.LIQUID and absf(target - _shown) > 0.001:
		_slosh = 1.0  # the liquid sloshes when the level changes
	if _tween != null:
		_tween.kill()
		_tween = null
	if duration <= 0.0 or not is_inside_tree():
		_apply(target)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, _shown, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_critical(critical: bool) -> void:
	_critical = critical and critical_color.a > 0.0
	_refresh_fill()


func is_critical() -> bool:
	return _critical


func get_shown_value() -> float:
	return _shown


func get_percent_text() -> String:
	return _percent_label.text


## Current strength (0-1) of this row's animated effect.
func get_effect_intensity() -> float:
	return _intensity


## Fill color drawn right now (changes with the stress pulse).
func get_current_fill_color() -> Color:
	return _material.get_shader_parameter(&"fill_color")


func _process(delta: float) -> void:
	if _style == null or effect == Effect.NONE:
		return
	if effect == Effect.LIQUID:
		_process_liquid(delta)
		return
	if _style.reduce_motion:
		if _intensity > 0.0:
			_intensity = 0.0
			_set_motion(0.0, 0.0, 0.0, 0.0)
			_bar.scale = Vector2.ONE
			_refresh_fill()
		return
	_time += delta
	match effect:
		Effect.RAINBOW:
			_intensity = _ramp(_style.rainbow_start)
			_phase += delta * lerpf(_style.rainbow_speed_min, _style.rainbow_speed_max, _intensity)
			_set_motion(_phase, _style.rainbow_wobble_max * _intensity, _style.rainbow_shimmer_max * _intensity, 0.0)
		Effect.PULSE:
			_intensity = _ramp(_style.stress_pulse_start)
			_phase += delta * lerpf(_style.stress_pulse_min_hz, _style.stress_pulse_max_hz, _intensity)
			var beat: float = pow(0.5 + 0.5 * sin(_phase * TAU), 3.0) * _intensity
			_bar.scale = Vector2.ONE * (1.0 + _style.stress_pulse_scale * beat)
			_set_motion(0.0, 0.0, 0.0, _style.stress_pulse_glow * beat)
			# Redden in sync with the beat, from the current base color (orange, or red at 100 %).
			var base: Color = critical_color if _critical else fill_color
			_material.set_shader_parameter(&"fill_color", base.lerp(_style.stress_pulse_color, _style.stress_pulse_redden * beat))


func _process_liquid(delta: float) -> void:
	# Still liquid with reduce motion: the wavy surface stays, it just does not move.
	if not _style.reduce_motion:
		_time += delta * _style.liquid_wave_speed
		_slosh = move_toward(_slosh, 0.0, delta * 1.2)
	var amp: float = _style.liquid_wave_px + _style.liquid_slosh_px * _slosh
	_material.set_shader_parameter(&"liquid_time", _time)
	_material.set_shader_parameter(&"liquid_amp_px", amp)


## Current wave height of a liquid bar in pixels (tests).
func get_liquid_wave_px() -> float:
	return _material.get_shader_parameter(&"liquid_amp_px") if effect == Effect.LIQUID else 0.0


## 0 below [param start], rising smoothly to 1 at a full bar.
func _ramp(start: float) -> float:
	if _shown <= start:
		return 0.0
	return smoothstep(start, 1.0, _shown) if start < 1.0 else 1.0


func _set_motion(scroll: float, wobble: float, shimmer: float, glow: float) -> void:
	_material.set_shader_parameter(&"anim_time", _time)
	_material.set_shader_parameter(&"scroll_offset", scroll)
	_material.set_shader_parameter(&"wobble", wobble)
	_material.set_shader_parameter(&"shimmer", shimmer)
	_material.set_shader_parameter(&"glow", glow)


func _apply(value: float) -> void:
	_shown = value
	if not is_node_ready():
		return
	_material.set_shader_parameter(&"value", value)
	_percent_label.text = "%d%%" % roundi(value * 100.0)


func _refresh_fill() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"fill_color", critical_color if _critical else fill_color)
	_material.set_shader_parameter(&"use_gradient", effect == Effect.RAINBOW and not _critical)
	_material.set_shader_parameter(&"liquid", 1.0 if effect == Effect.LIQUID else 0.0)


func _on_bar_resized() -> void:
	_material.set_shader_parameter(&"rect_size", _bar.size)
	_bar.pivot_offset = _bar.size * 0.5

