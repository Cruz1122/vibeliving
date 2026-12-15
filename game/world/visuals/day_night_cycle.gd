class_name DayNightCycle
extends Node3D
## Continuous dawn, day, dusk and night for the shared visual profile.
##
## The cycle reads the continuous game hour from [GameClock] and writes the sun,
## the moon, the ambient light, the fog and the sky shader uniforms. It owns no
## state that the clock already has: binding a clock makes the session the only
## source of time (#132).
##
## The visible sky (sun/moon disk and colours) follows the actual rendered frame
## (144 Hz on this display); only the directional-light aim, which re-renders the
## shadow map, stays on a bounded cadence. No array, dictionary or resource is
## created per update.

const HOURS_PER_DAY: float = 24.0
const SUNRISE_HOUR: float = 6.0
## The sun moves 15 deg per game hour, so at 5 Hz the shadow aim steps ~0.1 deg
## every 0.2 real seconds at dawn/dusk, avoiding visible shadow pops while
## keeping directional shadow re-renders bounded (A21-014).
const LIGHT_UPDATE_HERTZ: float = 5.0
const LIGHT_UPDATE_SECONDS: float = 1.0 / LIGHT_UPDATE_HERTZ
## Colour and environment parameters rewrite only when the game hour advances
## past this threshold (0.25 game minutes = 0.125 real seconds), while cheap
## per-frame uniforms (sun/moon direction, cloud wind, lightning/meteors) stay smooth.
const COLOR_UPDATE_HOUR_STEP: float = 1.0 / 240.0
## The sleep sunrise is a short time-lapse over 3-4 game hours. The visible sky
## updates every frame while the directional-light aim stays on the 5 Hz cadence,
## forced onto the exact start and end hours so the world never wakes with stale
## shadows.
const MIN_TRANSITION_SECONDS: float = 0.001
const DEFAULT_HOUR: float = 12.0
## Nightfall now finishes at 19:00. The evening blend keeps its current start
## and stretches its lower elevation bound to the 19:00 sun height, so dusk is
## slower without moving dawn.
const DUSK_END_HOUR: float = 19.0

## Directional shadow draw distance shared by the sun and the moon. The profile
## default reaches the far side of the street map; graphics presets choose the
## actual value within the documented bounds.
const DEFAULT_SHADOW_MAX_DISTANCE: float = 100.0
const MIN_SHADOW_MAX_DISTANCE: float = 40.0
const MAX_SHADOW_MAX_DISTANCE: float = 160.0

const NIGHT_ZENITH := Color(0.04, 0.06, 0.17, 1.0)
const DAY_ZENITH := Color(0.10, 0.30, 0.68, 1.0)
const TWILIGHT_ZENITH := Color(0.14, 0.13, 0.32, 1.0)

const NIGHT_HORIZON := Color(0.075, 0.105, 0.21, 1.0)
const DAY_HORIZON := Color(0.60, 0.76, 0.94, 1.0)

const NIGHT_GROUND := Color(0.03, 0.035, 0.055, 1.0)
const DAY_GROUND := Color(0.22, 0.20, 0.22, 1.0)

const NIGHT_AMBIENT := Color(0.24, 0.30, 0.52, 1.0)
const DAY_AMBIENT := Color(0.62, 0.65, 0.74, 1.0)
const DAWN_AMBIENT := Color(0.88, 0.58, 0.68, 1.0)
const DUSK_AMBIENT := Color(0.96, 0.50, 0.30, 1.0)

const NIGHT_FOG := Color(0.04, 0.065, 0.15, 1.0)
const DAY_FOG := Color(0.58, 0.68, 0.88, 1.0)
const DAWN_FOG := Color(0.70, 0.50, 0.58, 1.0)
const DUSK_FOG := Color(0.86, 0.42, 0.24, 1.0)

const DAWN_SUN_COLOR := Color(1.0, 0.62, 0.46, 1.0)
const DUSK_SUN_COLOR := Color(1.0, 0.38, 0.16, 1.0)
const NOON_SUN_COLOR := Color(1.0, 0.94, 0.82, 1.0)
const MOON_LIGHT_COLOR := Color(0.62, 0.74, 1.0, 1.0)
const DAWN_TWILIGHT := Color(1.0, 0.50, 0.62, 1.0)
const DUSK_TWILIGHT := Color(1.0, 0.30, 0.08, 1.0)

const MIN_SUN_ENERGY: float = 0.0
const PEAK_SUN_ENERGY: float = 1.25
const PEAK_MOON_ENERGY: float = 0.26
const NIGHT_AMBIENT_ENERGY: float = 0.12
const DAY_AMBIENT_ENERGY: float = 0.48
const NIGHT_EXPOSURE: float = 0.68
const DAY_EXPOSURE: float = 0.86
const NIGHT_FOG_DENSITY: float = 0.0026
const DAY_FOG_DENSITY: float = 0.001

## Shadow bias grows and shadow opacity fades as a light nears the horizon. At
## grazing angles the depth slope across a texel explodes, so a fixed bias gives
## acne and long stripes on one side and peter-panning on the other; hiding part
## of the shadow there is cheaper than a bias that is right at every elevation.
const SHADOW_BIAS_HIGH: float = 0.1
const SHADOW_BIAS_GRAZING: float = 0.35
const GRAZING_FADE_START: float = 0.03
const GRAZING_FADE_END: float = 0.30
const GRAZING_MIN_OPACITY_SCALE: float = 0.3
const SUN_SHADOW_OPACITY: float = 0.9
const MOON_SHADOW_OPACITY: float = 0.55

const SKY_QUALITY_LOW: int = 0
const SKY_QUALITY_MEDIUM: int = 1
const SKY_QUALITY_HIGH: int = 2
const SKY_QUALITY_EPIC: int = 3

const SkyWeatherScript: GDScript = preload("res://game/world/visuals/sky_weather.gd")

## Scene light added at the peak of a lightning flash (ambient energy, and the
## moon's directional energy) so the ground lights up with the sky.
const LIGHTNING_AMBIENT_ENERGY: float = 1.1
const LIGHTNING_MOON_ENERGY: float = 1.4
const LIGHTNING_AMBIENT_COLOR := Color(0.62, 0.72, 1.0, 1.0)

const UP_FALLBACK: Vector3 = Vector3.BACK

@export_range(0.0, 24.0, 0.25) var initial_hour: float = DEFAULT_HOUR
## Draw distance for both directional shadows. Assigning it applies the value to
## the sun and the moon; out-of-range values are clamped, not rejected, so a
## graphics preset can never disable shadows by passing a negative number.
@export_range(40.0, 160.0, 1.0) var shadow_max_distance: float = DEFAULT_SHADOW_MAX_DISTANCE:
	set(value):
		shadow_max_distance = clampf(value, MIN_SHADOW_MAX_DISTANCE, MAX_SHADOW_MAX_DISTANCE)
		_apply_shadow_distance()

var _clock: GameClock = null
var _hour: float = DEFAULT_HOUR
var _override_active: bool = false
var _transition_active: bool = false
var _transition_elapsed: float = 0.0
var _transition_duration: float = 0.0
var _transition_from: float = 0.0
var _transition_to: float = 0.0
var _light_accumulator: float = 0.0
var _sky_quality: int = SKY_QUALITY_MEDIUM
var _weather = SkyWeatherScript.new()
var _last_color_hour: float = -1.0
var _last_color_day: int = -1
var _last_color_weather_type: int = -1
var _last_color_flash: float = -1.0
var _last_wind_offset: Vector2 = Vector2(INF, INF)
var _last_fx_time: float = -1.0
var _last_fx_flash: float = -1.0
var _color_write_count: int = 0

@onready var _sun: DirectionalLight3D = get_node_or_null(^"Sun") as DirectionalLight3D
@onready var _moon: DirectionalLight3D = get_node_or_null(^"Moon") as DirectionalLight3D
@onready var _environment: Environment = _find_environment()
@onready var _sky_material: ShaderMaterial = _find_sky_material()


func _ready() -> void:
	_hour = fposmod(initial_hour, HOURS_PER_DAY)
	_apply_shadow_distance()
	_apply_sky_quality()
	_apply_time(_hour, true, true, 0.0, true)


func _process(delta: float) -> void:
	advance(delta)


## Applies the visible sky every rendered frame and the shadow aim on a bounded
## cadence. Tests and screenshot tools call it to move the cycle at a
## deterministic rate; [method _process] calls it once per rendered frame.
func advance(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		return
	_light_accumulator += delta
	var apply_lights := _light_accumulator >= LIGHT_UPDATE_SECONDS
	if apply_lights:
		_light_accumulator = fposmod(_light_accumulator, LIGHT_UPDATE_SECONDS)
	if _transition_active:
		_transition_elapsed += delta
		var t := clampf(_transition_elapsed / maxf(_transition_duration, MIN_TRANSITION_SECONDS), 0.0, 1.0)
		if t >= 1.0:
			_transition_active = false
			_override_active = false
			var final_hour := _transition_to
			if is_instance_valid(_clock):
				final_hour = _clock.get_hour_float()
			# The last transition frame may not have aimed the lights; force the
			# final hour and light orientation so the world never wakes with stale shadows.
			_light_accumulator = 0.0
			_apply_time(final_hour, true, true, delta, true)
			return
		_apply_time(lerpf(_transition_from, _transition_to, t), true, apply_lights, delta, false)
		return
	if _override_active or not is_instance_valid(_clock):
		_apply_time(_hour, false, false, delta, false)
		return
	_apply_time(_clock.get_hour_float(), false, apply_lights, delta, false)


## Makes the cycle follow [param clock]. A null clock keeps the current reading.
func bind_clock(clock: GameClock) -> void:
	_clock = clock
	_override_active = false
	if is_instance_valid(_clock):
		_apply_time(_clock.get_hour_float(), true, true, 0.0, true)


## Pins a reading for tests and screenshots. [method bind_clock] resumes live
## time and is the normal path used by the session.
func set_time_of_day(hour: float) -> void:
	_override_active = true
	_apply_time(hour, true, true, 0.0, true)


## Plays a short sunrise over the sky while the clock is already at the new day.
## The session calls it after sleep so the player actually sees dawn at 06:00,
## even though the workday clock wakes at 08:00. The transition follows the
## frame rate so the sunrise is smooth; it is over in a few seconds.
func play_sunrise_transition(from_hour: float, to_hour: float, duration: float = 3.0) -> void:
	if not is_finite(from_hour) or not is_finite(to_hour) or duration <= 0.0:
		return
	var start := fposmod(from_hour, HOURS_PER_DAY)
	var finish := fposmod(to_hour, HOURS_PER_DAY)
	if finish <= start:
		finish += HOURS_PER_DAY
	_transition_from = start
	_transition_to = finish
	_transition_duration = maxf(duration, MIN_TRANSITION_SECONDS)
	_transition_elapsed = 0.0
	_transition_active = true
	_override_active = true
	_light_accumulator = 0.0
	_apply_time(start, true, true, 0.0, true)


## Drops the pinned reading and returns to the bound clock, if any.
func release_time_override() -> void:
	_transition_active = false
	_override_active = false
	if is_instance_valid(_clock):
		_apply_time(_clock.get_hour_float(), true, true, 0.0, true)


## Current wall-clock hour the cycle is displaying, in [0.0, 24.0).
func get_time_of_day() -> float:
	return _hour


## True while the short sleep sunrise is playing.
func is_transition_active() -> bool:
	return _transition_active


## Maps a graphics preset id to its sky quality level, or -1 for custom/unknown.
static func sky_quality_for_preset(preset: StringName) -> int:
	match preset:
		&"low":
			return SKY_QUALITY_LOW
		&"medium":
			return SKY_QUALITY_MEDIUM
		&"high":
			return SKY_QUALITY_HIGH
		&"epic":
			return SKY_QUALITY_EPIC
	return -1


## Applies one of the four authored sky costs. Weather, cloud colors and
## signature events do not change when only the quality level changes.
func set_sky_quality(level: int) -> void:
	_sky_quality = clampi(level, SKY_QUALITY_LOW, SKY_QUALITY_EPIC)
	_apply_sky_quality()


## Currently applied sky quality level (0..3).
func get_sky_quality() -> int:
	return _sky_quality


func _apply_sky_quality() -> void:
	if _environment != null:
		_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	if _sky_material == null:
		return
	var layer_count := 2
	var ray_taps := 3
	var detail := false
	var fx_quality := _sky_quality
	match _sky_quality:
		SKY_QUALITY_LOW:
			layer_count = 1
			ray_taps = 0
		SKY_QUALITY_MEDIUM:
			layer_count = 2
			ray_taps = 3
		SKY_QUALITY_HIGH:
			layer_count = 3
			ray_taps = 5
		SKY_QUALITY_EPIC:
			layer_count = 3
			ray_taps = 6
			detail = true
	_sky_material.set_shader_parameter(&"cloud_layer_count", layer_count)
	_sky_material.set_shader_parameter(&"ray_taps", ray_taps)
	_sky_material.set_shader_parameter(&"cloud_detail", detail)
	_sky_material.set_shader_parameter(&"fx_quality", fx_quality)


## Count of full colour and environment update passes written by the cycle (tests).
func get_color_write_count() -> int:
	return _color_write_count


static func _wrapped_hour_distance(a: float, b: float) -> float:
	var diff := absf(a - b)
	return minf(diff, HOURS_PER_DAY - diff)


func _apply_time(
	hour: float,
	force_sky: bool = false,
	apply_lights: bool = true,
	delta: float = 0.0,
	force_lights: bool = false,
) -> void:
	if not is_finite(hour):
		return
	var wrapped := fposmod(hour, HOURS_PER_DAY)
	var weather_day := _clock.get_day() if is_instance_valid(_clock) else 1
	var weather_changed: bool = _weather.update(weather_day, wrapped, delta)
	var hour_moved := wrapped != _hour
	var flash: float = _weather.lightning_flash
	var weather_type: int = int(_weather.weather_type)
	var color_hour_delta := _wrapped_hour_distance(wrapped, _last_color_hour) \
		if _last_color_hour >= 0.0 else HOURS_PER_DAY
	var need_color_update: bool = force_sky \
		or _last_color_hour < 0.0 \
		or color_hour_delta >= COLOR_UPDATE_HOUR_STEP \
		or weather_day != _last_color_day \
		or weather_type != _last_color_weather_type \
		or absf(flash - _last_color_flash) > 0.001
	if not force_sky and not force_lights and not hour_moved and not weather_changed and not apply_lights and not need_color_update:
		return
	_hour = wrapped

	var sun_phase := (_hour - SUNRISE_HOUR) / HOURS_PER_DAY * TAU
	var elevation := sin(sun_phase)
	var sun_direction := Vector3(cos(sun_phase) * 0.94, elevation, 0.36).normalized()
	var moon_direction := Vector3(-cos(sun_phase) * 0.90, -elevation, 0.45).normalized()

	var was_sun_visible := _sun != null and _sun.visible
	var was_moon_visible := _moon != null and _moon.visible

	if need_color_update:
		_last_color_hour = wrapped
		_last_color_day = weather_day
		_last_color_weather_type = _weather.weather_type
		_last_color_flash = flash
		_color_write_count += 1

		# 0 at night, 1 in full day. The twilight band peaks at sunrise/sunset and
		# vanishes after dark, so midnight keeps no warm glow.
		var day := smoothstep(-0.06, 0.28, elevation)
		var twilight := exp(-absf(elevation) * 6.5) * smoothstep(-0.50, -0.08, elevation)
		var star_energy := 1.0 - smoothstep(-0.18, 0.02, elevation)
		var moon_energy := PEAK_MOON_ENERGY * (1.0 - smoothstep(-0.12, 0.06, elevation))
		# Evening only: the same start, stretched down to the 19:00 sun height so
		# the night sky takes longer to settle. Dawn keeps the bounds above.
		if wrapped > 12.0:
			var dusk_floor := sin((DUSK_END_HOUR - SUNRISE_HOUR) / HOURS_PER_DAY * TAU)
			day = smoothstep(dusk_floor, 0.28, elevation)
			star_energy = 1.0 - smoothstep(dusk_floor, 0.02, elevation)
			moon_energy = PEAK_MOON_ENERGY * (1.0 - smoothstep(dusk_floor, 0.06, elevation))

		var warmth := smoothstep(0.0, 0.55, elevation)
		var sun_energy := PEAK_SUN_ENERGY * smoothstep(-0.12, 0.18, elevation)
		var east := smoothstep(-0.25, 0.25, sun_direction.x)
		var twilight_sun := DUSK_SUN_COLOR.lerp(DAWN_SUN_COLOR, east)
		var twilight_color := DUSK_TWILIGHT.lerp(DAWN_TWILIGHT, east)
		var twilight_ambient := DUSK_AMBIENT.lerp(DAWN_AMBIENT, east)
		var twilight_fog := DUSK_FOG.lerp(DAWN_FOG, east)
		var sun_color := twilight_sun.lerp(NOON_SUN_COLOR, warmth)

		var zenith := NIGHT_ZENITH.lerp(DAY_ZENITH, day).lerp(TWILIGHT_ZENITH, twilight * 0.18)
		var horizon := NIGHT_HORIZON.lerp(DAY_HORIZON, day).lerp(twilight_color, twilight * 0.55)
		var ground := NIGHT_GROUND.lerp(DAY_GROUND, day)
		var ambient := NIGHT_AMBIENT.lerp(DAY_AMBIENT, day).lerp(twilight_ambient, twilight * 0.30)
		var fog_color := NIGHT_FOG.lerp(DAY_FOG, day).lerp(twilight_fog, twilight * 0.40)
		var weather_ambient := Color(
			ambient.r * _weather.ambient_tint.r,
			ambient.g * _weather.ambient_tint.g,
			ambient.b * _weather.ambient_tint.b,
			ambient.a,
		)
		var weather_fog := Color(
			fog_color.r * _weather.fog_tint.r,
			fog_color.g * _weather.fog_tint.g,
			fog_color.b * _weather.fog_tint.b,
			fog_color.a,
		)
		var weather_ambient_energy_multiplier: float = _weather.ambient_energy_multiplier
		if _weather.weather_type == SkyWeatherScript.WeatherType.STORM:
			weather_ambient_energy_multiplier = lerpf(
				1.0,
				_weather.ambient_energy_multiplier,
				1.0 - day,
			)

		if _sun != null:
			_sun.visible = sun_energy > 0.005
			if force_lights or _sun.visible:
				_apply_grazing_shadow(_sun, elevation, SUN_SHADOW_OPACITY)
			_sun.light_color = sun_color
			_sun.light_energy = maxf(sun_energy, MIN_SUN_ENERGY)

		if _moon != null:
			var moon_light_energy := moon_energy + LIGHTNING_MOON_ENERGY * flash
			_moon.visible = moon_light_energy > 0.01
			if force_lights or _moon.visible:
				_apply_grazing_shadow(_moon, -elevation, MOON_SHADOW_OPACITY)
			_moon.light_color = MOON_LIGHT_COLOR
			_moon.light_energy = moon_light_energy

		if _environment != null:
			_environment.ambient_light_color = weather_ambient.lerp(LIGHTNING_AMBIENT_COLOR, clampf(flash, 0.0, 1.0) * 0.6)
			_environment.ambient_light_energy = (lerpf(NIGHT_AMBIENT_ENERGY, DAY_AMBIENT_ENERGY, day) + twilight * 0.10) * weather_ambient_energy_multiplier \
				+ LIGHTNING_AMBIENT_ENERGY * flash
			_environment.fog_light_color = weather_fog
			_environment.fog_density = (lerpf(NIGHT_FOG_DENSITY, DAY_FOG_DENSITY, day) + twilight * 0.0006) * _weather.fog_density_multiplier
			_environment.fog_sky_affect = lerpf(0.08, 0.40, day)
			_environment.tonemap_exposure = lerpf(NIGHT_EXPOSURE, DAY_EXPOSURE, day) + _weather.exposure_offset

		if _sky_material != null:
			_sky_material.set_shader_parameter(&"zenith_color", zenith)
			_sky_material.set_shader_parameter(&"horizon_color", horizon)
			_sky_material.set_shader_parameter(&"ground_color", ground)
			_sky_material.set_shader_parameter(&"sun_color", sun_color)
			_sky_material.set_shader_parameter(&"sun_energy", sun_energy)
			_sky_material.set_shader_parameter(&"moon_energy", moon_energy)
			_sky_material.set_shader_parameter(&"star_energy", star_energy)
			_sky_material.set_shader_parameter(&"twilight_color", twilight_color)
			_sky_material.set_shader_parameter(&"twilight_energy", twilight)
			_sky_material.set_shader_parameter(&"cloud_coverage", _weather.coverage)
			_sky_material.set_shader_parameter(&"weather_type", _weather.weather_type)
			_sky_material.set_shader_parameter(&"cloud_tint", _weather.cloud_tint)
			_sky_material.set_shader_parameter(&"event_kind", _weather.event_type)
			_sky_material.set_shader_parameter(&"event_energy", _weather.event_energy)
			_sky_material.set_shader_parameter(&"event_progress", _weather.event_progress)

	var sun_just_shown := _sun != null and not was_sun_visible and _sun.visible
	var moon_just_shown := _moon != null and not was_moon_visible and _moon.visible
	if _sun != null and (force_lights or ((apply_lights or sun_just_shown) and _sun.visible)):
		_aim_light(_sun, sun_direction)
	if _moon != null and (force_lights or ((apply_lights or moon_just_shown) and _moon.visible)):
		_aim_light(_moon, moon_direction)

	if _sky_material != null:
		if force_sky or hour_moved or need_color_update:
			_sky_material.set_shader_parameter(&"sun_direction", sun_direction)
			_sky_material.set_shader_parameter(&"moon_direction", moon_direction)
		if force_sky or _weather.wind_offset != _last_wind_offset:
			_last_wind_offset = _weather.wind_offset
			_sky_material.set_shader_parameter(&"cloud_offset", _weather.wind_offset)
		if force_sky or _weather.fx_time != _last_fx_time or absf(flash - _last_fx_flash) > 0.0001:
			_last_fx_time = _weather.fx_time
			_last_fx_flash = flash
			_sky_material.set_shader_parameter(&"lightning_flash", flash)
			_sky_material.set_shader_parameter(&"lightning_bolt", _weather.lightning_bolt)
			_sky_material.set_shader_parameter(&"lightning_bolt_seed", _weather.lightning_bolt_seed)
			_sky_material.set_shader_parameter(&"fx_time", _weather.fx_time)
			_sky_material.set_shader_parameter(&"meteor_start_a", _weather.meteor_start[0])
			_sky_material.set_shader_parameter(&"meteor_end_a", _weather.meteor_end[0])
			_sky_material.set_shader_parameter(&"meteor_state_a", _weather.meteor_state[0])
			_sky_material.set_shader_parameter(&"meteor_start_b", _weather.meteor_start[1])
			_sky_material.set_shader_parameter(&"meteor_end_b", _weather.meteor_end[1])
			_sky_material.set_shader_parameter(&"meteor_state_b", _weather.meteor_state[1])


## Points a directional light along [param direction], the unit vector from the
## scene toward the light. Godot lights emit along their local -Z axis.
func _aim_light(light: DirectionalLight3D, direction: Vector3) -> void:
	var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else UP_FALLBACK
	light.look_at(light.global_position - direction, up)


## Scales bias and opacity of [param light] by how close it is to the horizon.
## [param light_elevation] is the sine of the light's elevation angle.
func _apply_grazing_shadow(light: DirectionalLight3D, light_elevation: float, base_opacity: float) -> void:
	var high := smoothstep(GRAZING_FADE_START, GRAZING_FADE_END, light_elevation)
	light.shadow_bias = lerpf(SHADOW_BIAS_GRAZING, SHADOW_BIAS_HIGH, high)
	light.shadow_opacity = base_opacity * lerpf(GRAZING_MIN_OPACITY_SCALE, 1.0, high)


## Applies [member shadow_max_distance] to both directional lights. Safe before
## the lights are ready; [method _ready] applies it again after they exist.
func _apply_shadow_distance() -> void:
	var distance := clampf(shadow_max_distance, MIN_SHADOW_MAX_DISTANCE, MAX_SHADOW_MAX_DISTANCE)
	if is_instance_valid(_sun):
		_sun.directional_shadow_max_distance = distance
	if is_instance_valid(_moon):
		_moon.directional_shadow_max_distance = distance


func _find_environment() -> Environment:
	var world_environment := get_parent().get_node_or_null(^"WorldEnvironment") as WorldEnvironment
	return world_environment.environment if world_environment != null else null


func _find_sky_material() -> ShaderMaterial:
	if _environment == null or _environment.sky == null:
		return null
	return _environment.sky.sky_material as ShaderMaterial
