extends HBoxContainer
## One HUD row: icon, outlined name and a pill bar with the percentage inside.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md). Effect parameters come from HudStyle.
## Effects follow the team decision of 1/12: RAINBOW grows with the value (dopamine),
## FULL_SHINE only plays while the HUD turns it on and the bar shows 100 % (rumination;
## comment of 2/12: nothing of it below 100 %, not even while climbing), and rows
## without effect (sleep, stress) only change color and icon with the alert level.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")
const BarIcon = preload("res://game/presentation/hud/scripts/hud_bar_icon.gd")

## The FULL_SHINE effect started (true) or stopped (false) on screen. It starts only once
## the shown value reaches 100 %, so the HUD syncs the sparkles with it.
signal full_shown_changed(on: bool)

## Animated effect of this bar. Its parameters live in HudStyle.
enum Effect { NONE, RAINBOW, FULL_SHINE }

@export var display_name: String = ""
@export var icon_kind: BarIcon.Kind = BarIcon.Kind.BRAIN
@export var fill_color: Color = Color.WHITE
@export var effect: Effect = Effect.NONE
## Bar and icon color while the row is in alert (transparent = the row has no alert).
@export var critical_color: Color = Color(0, 0, 0, 0)

var _style: HudStyle
var _shown: float = 0.0
var _alert: bool = false
var _full_requested: bool = false
var _full: bool = false
var _tween: Tween
var _material: ShaderMaterial
var _time: float = 0.0
var _phase: float = 0.0
var _intensity: float = 0.0

@onready var _icon: Control = $Icon
@onready var _name_label: Label = $Name
@onready var _bar: ColorRect = $Bar
@onready var _percent_label: Label = $Bar/Percent


func _ready() -> void:
	_name_label.text = display_name
	_icon.kind = icon_kind
	_material = ShaderMaterial.new()
	_material.shader = PillBarShader
	_material.set_shader_parameter(&"track_color", Palette.TRACK)
	_material.set_shader_parameter(&"border_color", Palette.BAR_BORDER)
	# The full shine keeps the liquid inner light, but never a moving surface.
	_material.set_shader_parameter(&"liquid_amp_px", 0.0)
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
	if _tween != null:
		_tween.kill()
		_tween = null
	if duration <= 0.0 or not is_inside_tree():
		_apply(target)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, _shown, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Alert level of a danger bar. It changes nothing on screen unless critical_color is
## set; the HUD leaves it transparent (user decisions of 2/12: sleep and stress keep
## their first colors and their original icons).
func set_alert(alert: bool) -> void:
	_alert = alert
	_refresh_fill()


func is_alert() -> bool:
	return _alert


## Allows the FULL_SHINE effect (the HUD does it only at 100 %). It shows only while the
## bar also shows 100 %; turning it off stops it at once. Other rows ignore it.
func set_full_effect(on: bool) -> void:
	_full_requested = on and effect == Effect.FULL_SHINE
	_update_full()


func is_full_effect_shown() -> bool:
	return _full


func _update_full() -> void:
	var active: bool = _full_requested and _shown >= 1.0
	if active == _full:
		return
	_full = active
	_phase = 0.0
	_intensity = 1.0 if _full else 0.0
	if _material != null:
		_material.set_shader_parameter(&"glow", 0.0)
	_refresh_fill()
	full_shown_changed.emit(_full)


func get_shown_value() -> float:
	return _shown


func get_percent_text() -> String:
	return _percent_label.text


## Current strength (0-1) of this row's animated effect.
func get_effect_intensity() -> float:
	return _intensity


## Fill color drawn right now.
func get_current_fill_color() -> Color:
	return _material.get_shader_parameter(&"fill_color")


func _process(delta: float) -> void:
	if _style == null:
		return
	match effect:
		Effect.RAINBOW:
			_process_rainbow(delta)
		Effect.FULL_SHINE:
			_process_full_shine(delta)


func _process_rainbow(delta: float) -> void:
	if _style.reduce_motion:
		if _intensity > 0.0:
			_intensity = 0.0
			_set_motion(0.0, 0.0, 0.0, 0.0)
		return
	_time += delta
	_intensity = _ramp(_style.rainbow_start)
	_phase += delta * lerpf(_style.rainbow_speed_min, _style.rainbow_speed_max, _intensity)
	_set_motion(_phase, _style.rainbow_wobble_max * _intensity, _style.rainbow_shimmer_max * _intensity, 0.0)


func _process_full_shine(delta: float) -> void:
	if not _full:
		return
	if _style.reduce_motion:
		# A still glow: the information stays, nothing moves.
		_material.set_shader_parameter(&"glow", _style.rumination_full_glow * 0.6)
		return
	_time += delta * _style.rumination_shine_speed
	_phase += delta * _style.rumination_shine_speed * 0.5
	var shine: float = 0.5 + 0.5 * sin(_phase * TAU)
	_material.set_shader_parameter(&"liquid_time", _time)
	_material.set_shader_parameter(&"glow", _style.rumination_full_glow * (0.35 + 0.65 * shine))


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
	_update_full()


func _refresh_fill() -> void:
	if _material == null:
		return
	var color: Color = critical_color if _alert and critical_color.a > 0.0 else fill_color
	_material.set_shader_parameter(&"fill_color", color)
	_material.set_shader_parameter(&"use_gradient", effect == Effect.RAINBOW)
	_material.set_shader_parameter(&"liquid", 1.0 if _full else 0.0)
	_icon.color = color


func _on_bar_resized() -> void:
	_material.set_shader_parameter(&"rect_size", _bar.size)
