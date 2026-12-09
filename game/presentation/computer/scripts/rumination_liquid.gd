extends ColorRect
## The HUD rumination bar, reused as is: the same pill shader in its liquid mode with
## the violet fill, the wavy surface and the slow shine of a full bar. The computer
## screen lays it over the timing bar and the progress bar while the elucubration buff
## lasts (19_state_modifiers.md section 5), so both read as the bar that caused it.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")

## Same numbers as the full rumination bar of HudStyle (wave, glow, shine speed).
const WAVE_PX := 5.0
const WAVE_SPEED := 1.0
const FULL_GLOW := 0.45
const SHINE_SPEED := 1.0
## Extra wave height right after a jolt, settling in about a second (HUD slosh).
const SLOSH_PX := 6.0

## Fill level, 0-1.
var value: float = 1.0:
	set(level):
		value = clampf(level, 0.0, 1.0)
		_material.set_shader_parameter(&"value", value)
## Waves and shine move; off for reduce motion, when the surface and a still glow stay.
var motion: bool = true

var _material := ShaderMaterial.new()
var _time: float = 0.0
var _phase: float = 0.0
var _slosh: float = 0.0


## Jolts the surface, like the HUD bar when its level changes.
func slosh() -> void:
	_slosh = 1.0


func _init() -> void:
	color = Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = PillBarShader
	_material.set_shader_parameter(&"track_color", Palette.TRACK)
	_material.set_shader_parameter(&"border_color", Palette.BAR_BORDER)
	_material.set_shader_parameter(&"fill_color", Palette.RUMINATION)
	_material.set_shader_parameter(&"glass_alpha", 0.62)
	_material.set_shader_parameter(&"liquid", 1.0)
	_material.set_shader_parameter(&"liquid_amp_px", WAVE_PX)
	_material.set_shader_parameter(&"liquid_time", 0.0)
	_material.set_shader_parameter(&"value", value)
	material = _material
	resized.connect(func() -> void: _material.set_shader_parameter(&"rect_size", size))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if motion:
		_time += delta * WAVE_SPEED
		_phase += delta * SHINE_SPEED * 0.5
		_slosh = move_toward(_slosh, 0.0, delta * 1.2)
	else:
		_slosh = 0.0
	_material.set_shader_parameter(&"liquid_amp_px", WAVE_PX + SLOSH_PX * _slosh)
	var shine: float = 0.5 + 0.5 * sin(_phase * TAU) if motion else 0.6
	_material.set_shader_parameter(&"liquid_time", _time)
	_material.set_shader_parameter(&"glow", FULL_GLOW * (0.35 + 0.65 * shine))
