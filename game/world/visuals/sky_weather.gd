class_name SkyWeather
extends RefCounted
## Deterministic daily weather state used by the shared visual profile.
##
## This model owns no nodes and no process loop. The cycle supplies the clock
## reading and real delta; callers read the fields below without allocating a
## per-frame result object.

enum WeatherType { CLEAR, CIRRUS, CUMULUS, OVERCAST, STORM }
enum EventType { NONE, SUN_PILLAR, HALO_22, CREPUSCULAR_RAYS, LIGHT_BREAK, LIGHTNING, SHOOTING_STARS, AURORA }

const HOURS_PER_DAY: float = 24.0
const REAL_SECONDS_PER_GAME_HOUR: float = 30.0
const WIND_UPDATE_SECONDS: float = 0.1
const RNG_SALT: int = 961748941
const RNG_MULTIPLIER: int = 104729
## Mirrors the cycle's dusk end so the cloud deck darkens with the sky.
const DUSK_END_HOUR: float = 19.0

## Real-time effects. Flashes, meteors and the aurora are scheduled from a
## per-day clock in real seconds ([member fx_time]) and hashed from the day, so
## a given day replays the same sky without consuming the weather RNG.
const FX_TIME_WRAP: float = 7200.0
const AURORA_DAY_PROBABILITY: float = 0.7
const LIGHTNING_SLOT_SECONDS: float = 5.0
const LIGHTNING_SLOT_PROBABILITY: float = 0.8
const LIGHTNING_BOLT_PROBABILITY: float = 0.6
const METEOR_CHANNELS: int = 2
const METEOR_SLOT_SECONDS: Array[float] = [12.0, 18.0]
const METEOR_EVENT_PROBABILITY: Array[float] = [0.95, 0.8]
## Share of the event rate an ordinary clear or cirrus night keeps.
const METEOR_AMBIENT_RATE: float = 0.35

var day: int = 0
var weather_type: int = WeatherType.CLEAR
var coverage: float = 0.12
var wind_offset: Vector2 = Vector2.ZERO
var cloud_tint: Color = Color.WHITE
var ambient_tint: Color = Color.WHITE
var ambient_energy_multiplier: float = 1.0
var fog_tint: Color = Color.WHITE
var fog_density_multiplier: float = 1.0
var exposure_offset: float = 0.0
var event_type: int = EventType.NONE
var event_energy: float = 0.0
var event_progress: float = 0.0
## Storm activity envelope (0 by day, 1 at night); flashes scale with it.
var lightning_energy: float = 0.0
## Current flash level (0..1) and the bolt it carries, if any.
var lightning_flash: float = 0.0
var lightning_bolt: float = 0.0
var lightning_bolt_seed: float = 0.0
## True when today's night has northern lights (clear or cirrus weather only).
var aurora_night: bool = false
## Real seconds since the day was selected, advanced only while an effect runs.
var fx_time: float = 0.0
## Up to two shooting stars: great-circle start/end directions and
## (progress 0..1 or -1 when idle, brightness).
var meteor_start := PackedVector3Array([Vector3.UP, Vector3.UP])
var meteor_end := PackedVector3Array([Vector3.UP, Vector3.UP])
var meteor_state := PackedVector2Array([Vector2(-1.0, 0.0), Vector2(-1.0, 0.0)])

var _rng := RandomNumberGenerator.new()
var _wind_accumulator: float = 0.0
var _wind_velocity: Vector2 = Vector2(4.2, 0.9)
var _initial_coverage: float = 0.12
var _transition_count: int = 0
var _transition_start_a: float = 9.0
var _transition_start_b: float = 13.5
var _transition_start_c: float = 17.5
var _transition_duration_a: float = 0.4
var _transition_duration_b: float = 0.4
var _transition_duration_c: float = 0.4
var _transition_target_a: float = 0.12
var _transition_target_b: float = 0.12
var _transition_target_c: float = 0.12
var _meteor_phase: float = 0.0


## Samples [param day] and [param hour], then advances wind at 10 Hz. Returns
## true when any public state field changed so the caller can refresh uniforms.
func update(day_number: int, hour: float, delta: float) -> bool:
	if day_number < 1 or not is_finite(hour):
		return false

	var previous_day := day
	var previous_type := weather_type
	var previous_coverage := coverage
	var previous_offset := wind_offset
	var previous_cloud_tint := cloud_tint
	var previous_ambient_tint := ambient_tint
	var previous_ambient_energy := ambient_energy_multiplier
	var previous_fog_tint := fog_tint
	var previous_fog_density := fog_density_multiplier
	var previous_exposure := exposure_offset
	var previous_event_type := event_type
	var previous_event_energy := event_energy
	var previous_event_progress := event_progress
	var previous_lightning_energy := lightning_energy
	var previous_fx_time := fx_time
	var previous_lightning_flash := lightning_flash

	if day_number != day:
		_select_day(day_number)

	var wrapped_hour := fposmod(hour, HOURS_PER_DAY)
	coverage = _coverage_at_hour(wrapped_hour)
	_update_weather_tints(wrapped_hour)
	_update_event(wrapped_hour)
	_update_fx(wrapped_hour, delta)
	_advance_wind(delta)

	return previous_day != day \
		or previous_type != weather_type \
		or previous_coverage != coverage \
		or previous_offset != wind_offset \
		or previous_cloud_tint != cloud_tint \
		or previous_ambient_tint != ambient_tint \
		or previous_ambient_energy != ambient_energy_multiplier \
		or previous_fog_tint != fog_tint \
		or previous_fog_density != fog_density_multiplier \
		or previous_exposure != exposure_offset \
		or previous_event_type != event_type \
		or previous_event_energy != event_energy \
		or previous_event_progress != event_progress \
		or previous_lightning_energy != lightning_energy \
		or previous_fx_time != fx_time \
		or previous_lightning_flash != lightning_flash


func _select_day(day_number: int) -> void:
	day = day_number
	_rng.seed = day_number * RNG_MULTIPLIER + RNG_SALT
	weather_type = _rng.randi_range(WeatherType.CLEAR, WeatherType.STORM)
	_initial_coverage = _base_coverage(weather_type)
	_transition_count = _rng.randi_range(2, 3)
	_transition_start_a = 9.0 + _rng.randf_range(0.0, 0.25)
	_transition_start_b = 13.5 + _rng.randf_range(0.0, 0.25)
	_transition_start_c = 17.25 + _rng.randf_range(0.0, 0.25)
	_transition_duration_a = _rng.randf_range(8.0, 15.0) / REAL_SECONDS_PER_GAME_HOUR
	_transition_duration_b = _rng.randf_range(8.0, 15.0) / REAL_SECONDS_PER_GAME_HOUR
	_transition_duration_c = _rng.randf_range(8.0, 15.0) / REAL_SECONDS_PER_GAME_HOUR
	_transition_target_a = _random_coverage_target(weather_type)
	_transition_target_b = _random_coverage_target(weather_type)
	_transition_target_c = _random_coverage_target(weather_type)
	_meteor_phase = _rng.randf()
	aurora_night = _hash01(day_number, 0, 77) < AURORA_DAY_PROBABILITY \
		and (weather_type == WeatherType.CLEAR or weather_type == WeatherType.CIRRUS)
	fx_time = 0.0
	_wind_accumulator = 0.0
	wind_offset = Vector2(_rng.randf_range(0.0, 4096.0), _rng.randf_range(0.0, 4096.0))
	_wind_velocity = _wind_velocity_for(weather_type)


func _coverage_at_hour(hour: float) -> float:
	var result := _initial_coverage
	if _transition_count >= 1:
		var progress_a := _transition_progress(hour, _transition_start_a, _transition_duration_a)
		result = lerpf(_initial_coverage, _transition_target_a, progress_a)
	if _transition_count >= 2 and hour >= _transition_start_b:
		var progress_b := _transition_progress(hour, _transition_start_b, _transition_duration_b)
		result = lerpf(_transition_target_a, _transition_target_b, progress_b)
	if _transition_count >= 3 and hour >= _transition_start_c:
		var progress_c := _transition_progress(hour, _transition_start_c, _transition_duration_c)
		result = lerpf(_transition_target_b, _transition_target_c, progress_c)
	return clampf(result, 0.0, 1.0)


func _transition_progress(hour: float, start_hour: float, duration_hours: float) -> float:
	return smoothstep(0.0, 1.0, clampf((hour - start_hour) / duration_hours, 0.0, 1.0))


func _random_coverage_target(type: int) -> float:
	var spread := 0.08
	match type:
		WeatherType.CLEAR:
			spread = 0.10
		WeatherType.CIRRUS:
			spread = 0.12
		WeatherType.CUMULUS:
			spread = 0.10
		WeatherType.OVERCAST:
			spread = 0.07
		WeatherType.STORM:
			spread = 0.04
	return clampf(_base_coverage(type) + _rng.randf_range(-spread, spread), 0.03, 0.99)


func _base_coverage(type: int) -> float:
	match type:
		WeatherType.CLEAR:
			return 0.14
		WeatherType.CIRRUS:
			return 0.34
		WeatherType.CUMULUS:
			return 0.61
		WeatherType.OVERCAST:
			return 0.86
		WeatherType.STORM:
			return 0.96
	return 0.14


func _wind_velocity_for(type: int) -> Vector2:
	match type:
		WeatherType.CLEAR:
			return Vector2(3.0, 0.5)
		WeatherType.CIRRUS:
			return Vector2(6.2, 1.1)
		WeatherType.CUMULUS:
			return Vector2(4.3, 1.6)
		WeatherType.OVERCAST:
			return Vector2(3.4, 1.2)
		WeatherType.STORM:
			return Vector2(8.6, 2.4)
	return Vector2(4.2, 0.9)


func _advance_wind(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	_wind_accumulator += delta
	if _wind_accumulator < WIND_UPDATE_SECONDS:
		return
	var elapsed := _wind_accumulator
	_wind_accumulator = fposmod(_wind_accumulator, WIND_UPDATE_SECONDS)
	wind_offset += _wind_velocity * elapsed
	wind_offset.x = fposmod(wind_offset.x, 4096.0)
	wind_offset.y = fposmod(wind_offset.y, 4096.0)


func _update_weather_tints(hour: float) -> void:
	var elevation := sin((hour - 6.0) / HOURS_PER_DAY * TAU)
	var twilight := exp(-absf(elevation) * 7.0)
	var night := 1.0 - smoothstep(-0.12, 0.08, elevation)
	if hour > 12.0:
		var dusk_floor := sin((DUSK_END_HOUR - 6.0) / HOURS_PER_DAY * TAU)
		night = 1.0 - smoothstep(dusk_floor, 0.08, elevation)
	var base_cloud := Color(0.86, 0.91, 0.98, 1.0)
	ambient_tint = Color(1.0, 1.0, 1.0, 1.0)
	ambient_energy_multiplier = 1.0
	fog_tint = Color(1.0, 1.0, 1.0, 1.0)
	fog_density_multiplier = 1.0
	exposure_offset = 0.0

	match weather_type:
		WeatherType.CLEAR:
			base_cloud = Color(0.91, 0.95, 1.0, 1.0)
			ambient_tint = Color(1.03, 1.0, 0.97, 1.0)
			ambient_energy_multiplier = 1.0
			fog_tint = Color(1.02, 1.0, 0.97, 1.0)
			fog_density_multiplier = 0.82
		WeatherType.CIRRUS:
			base_cloud = Color(0.90, 0.90, 0.98, 1.0)
			ambient_tint = Color(1.02, 0.97, 0.94, 1.0)
			ambient_energy_multiplier = 0.96
			fog_tint = Color(1.0, 0.97, 0.94, 1.0)
			fog_density_multiplier = 0.92
			exposure_offset = -0.02
		WeatherType.CUMULUS:
			base_cloud = Color(1.0, 0.87, 0.72, 1.0)
			ambient_tint = Color(1.0, 0.96, 0.91, 1.0)
			ambient_energy_multiplier = 1.0
			fog_tint = Color(1.0, 0.94, 0.85, 1.0)
			fog_density_multiplier = 1.05
			exposure_offset = 0.0
		WeatherType.OVERCAST:
			base_cloud = Color(0.66, 0.72, 0.82, 1.0)
			ambient_tint = Color(0.82, 0.88, 1.0, 1.0)
			ambient_energy_multiplier = 0.78
			fog_tint = Color(0.84, 0.90, 1.0, 1.0)
			fog_density_multiplier = 1.30
			exposure_offset = -0.12
		WeatherType.STORM:
			base_cloud = Color(0.44, 0.50, 0.64, 1.0)
			ambient_tint = Color(0.90, 0.94, 1.0, 1.0)
			ambient_energy_multiplier = 3.0
			fog_tint = Color(0.72, 0.81, 1.0, 1.0)
			fog_density_multiplier = 1.15
			exposure_offset = 0.02

	var warm_cloud := Color(1.0, 0.56, 0.34, 1.0)
	var night_cloud := Color(0.55, 0.47, 0.44, 1.0)
	cloud_tint = base_cloud.lerp(warm_cloud, twilight * 0.55).lerp(night_cloud, night * 0.28)
	if night > 0.5:
		cloud_tint = cloud_tint.lerp(Color(0.84, 0.52, 0.30, 1.0), night * 0.18)


func _update_event(hour: float) -> void:
	event_type = EventType.NONE
	event_energy = 0.0
	event_progress = 0.0
	lightning_energy = 0.0
	match weather_type:
		WeatherType.CLEAR:
			var pillar := _window_energy(hour, 6.0, 1.5)
			var aurora := _aurora_weight(hour)
			if pillar > 0.01:
				event_type = EventType.SUN_PILLAR
				event_energy = pillar
			elif aurora > 0.01:
				_set_aurora_event(aurora)
			else:
				var night := _night_weight(hour)
				if night > 0.01:
					event_type = EventType.SHOOTING_STARS
					event_energy = night * 0.92
					event_progress = fposmod((hour - 20.0) / 8.0 + _meteor_phase, 1.0)
		WeatherType.CIRRUS:
			event_energy = _window_energy(hour, 12.0, 4.0)
			if event_energy > 0.01:
				event_type = EventType.HALO_22
			else:
				var aurora := _aurora_weight(hour)
				if aurora > 0.01:
					_set_aurora_event(aurora)
		WeatherType.CUMULUS:
			event_energy = _window_energy(hour, 17.5, 3.0)
			if event_energy > 0.01:
				event_type = EventType.CREPUSCULAR_RAYS
		WeatherType.OVERCAST:
			event_energy = _window_energy(hour, 17.5, 2.75)
			if event_energy > 0.01:
				event_type = EventType.LIGHT_BREAK
		WeatherType.STORM:
			lightning_energy = _night_weight(hour)
			if lightning_energy > 0.01:
				event_type = EventType.LIGHTNING
				event_energy = lightning_energy


func _window_energy(hour: float, center: float, half_width: float) -> float:
	var direct_distance := absf(hour - center)
	var distance := minf(direct_distance, HOURS_PER_DAY - direct_distance)
	return 1.0 - smoothstep(0.0, half_width, distance)


func _night_weight(hour: float) -> float:
	if hour >= 20.0 or hour <= 4.0:
		return 1.0
	if hour < 6.0:
		return 1.0 - smoothstep(4.0, 6.0, hour)
	if hour > 18.0:
		return smoothstep(18.0, 20.0, hour)
	return 0.0


## Aurora strength by hour: nothing by day, full from 20:30 to 04:30. Only nights
## flagged by [member aurora_night] show it.
func _aurora_weight(hour: float) -> float:
	if not aurora_night:
		return 0.0
	if hour >= 19.0:
		return smoothstep(19.0, 20.5, hour)
	if hour <= 6.0:
		return 1.0 - smoothstep(4.5, 6.0, hour)
	return 0.0


## The aurora owns [member event_progress] as its per-day azimuth seed.
func _set_aurora_event(weight: float) -> void:
	event_type = EventType.AURORA
	event_energy = weight
	event_progress = _hash01(day, 0, 91)


func _update_fx(hour: float, delta: float) -> void:
	var meteor_rate := _meteor_rate(hour)
	var running := lightning_energy > 0.01 or meteor_rate > 0.0 or event_type == EventType.AURORA
	if running and is_finite(delta) and delta > 0.0:
		fx_time = fposmod(fx_time + delta, FX_TIME_WRAP)
	if lightning_energy > 0.01:
		_sample_lightning(fx_time)
	else:
		lightning_flash = 0.0
		lightning_bolt = 0.0
	for channel in METEOR_CHANNELS:
		if meteor_rate > 0.0:
			_sample_meteor(channel, fx_time, meteor_rate)
		else:
			meteor_state[channel] = Vector2(-1.0, 0.0)


## Multiplier on the meteor schedule: full during the SHOOTING_STARS event, a
## small share on any other clear or cirrus night, none otherwise.
func _meteor_rate(hour: float) -> float:
	if weather_type != WeatherType.CLEAR and weather_type != WeatherType.CIRRUS:
		return 0.0
	if _night_weight(hour) < 0.5:
		return 0.0
	return 1.0 if event_type == EventType.SHOOTING_STARS else METEOR_AMBIENT_RATE


## Writes [member lightning_flash] and the bolt for real second [param t].
## Each 5 s slot may hold one burst of 2-4 pulses that decay in about 0.15 s,
## so a burst reads as a flicker of 0.2-0.5 s.
func _sample_lightning(t: float) -> void:
	var slot := floori(t / LIGHTNING_SLOT_SECONDS)
	var local := t - float(slot) * LIGHTNING_SLOT_SECONDS
	var flash := 0.0
	var bolt := 0.0
	var bolt_seed := _hash01(day, slot, 5)
	if _hash01(day, slot, 1) < LIGHTNING_SLOT_PROBABILITY:
		var start := _hash01(day, slot, 2) * 3.4
		var pulses := 2 + int(_hash01(day, slot, 3) * 3.0)
		var step := 0.07 + _hash01(day, slot, 4) * 0.05
		var shows_bolt := _hash01(day, slot, 6) < LIGHTNING_BOLT_PROBABILITY
		for pulse in pulses:
			var elapsed := local - (start + float(pulse) * step)
			if elapsed < 0.0:
				continue
			var amplitude := 1.0 if pulse % 2 == 0 else 0.55
			var level := amplitude * exp(-elapsed * 14.0)
			flash = maxf(flash, level)
			if shows_bolt and pulse < 2:
				bolt = maxf(bolt, level)
		# A faint afterglow keeps the cloud deck lit between pulses.
		var since_first := local - start
		if since_first >= 0.0:
			flash = maxf(flash, 0.22 * exp(-since_first * 3.5))
	lightning_flash = flash * lightning_energy
	lightning_bolt = bolt * lightning_energy
	lightning_bolt_seed = bolt_seed


## Writes meteor [param channel] for real second [param t]: one star per slot,
## present with the channel's probability, lasting 0.5-1.2 s.
func _sample_meteor(channel: int, t: float, rate: float) -> void:
	var slot_seconds: float = METEOR_SLOT_SECONDS[channel]
	var slot := floori(t / slot_seconds)
	var local := t - float(slot) * slot_seconds
	var key := slot * 2 + channel
	var duration := 0.5 + _hash01(day, key, 11) * 0.7
	var start := _hash01(day, key, 12) * (slot_seconds - duration - 0.2)
	var progress := (local - start) / duration
	var present := _hash01(day, key, 13) < float(METEOR_EVENT_PROBABILITY[channel]) * rate
	if not present or progress < 0.0 or progress > 1.0:
		meteor_state[channel] = Vector2(-1.0, 0.0)
		return
	var azimuth := _hash01(day, key, 14) * TAU
	var elevation := 0.45 + _hash01(day, key, 15) * 0.8
	var heading := _hash01(day, key, 16) * TAU
	var arc := 0.45 + _hash01(day, key, 17) * 0.35
	var from := Vector3(cos(elevation) * cos(azimuth), sin(elevation), cos(elevation) * sin(azimuth))
	var east := Vector3(-sin(azimuth), 0.0, cos(azimuth))
	var north := Vector3(-sin(elevation) * cos(azimuth), cos(elevation), -sin(elevation) * sin(azimuth))
	var tangent := east * cos(heading) + north * sin(heading)
	meteor_start[channel] = from
	meteor_end[channel] = from * cos(arc) + tangent * sin(arc)
	meteor_state[channel] = Vector2(progress, 0.7 + 0.3 * _hash01(day, key, 18))


## Stateless integer hash of (a, b, salt) mapped to [0, 1).
func _hash01(a: int, b: int, salt: int) -> float:
	var x: int = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff
	x = (x ^ (x >> 16)) & 0xffffff
	return float(x) / 16777216.0
