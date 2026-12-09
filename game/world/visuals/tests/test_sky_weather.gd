extends SceneTree
## Headless behavior checks for deterministic daily sky weather.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_sky_weather.gd

const WeatherScript: GDScript = preload("res://game/world/visuals/sky_weather.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_check_same_day_is_reproducible()
	_check_adjacent_days_change_weather()
	_check_wind_moves_at_a_fixed_hour()
	_check_signature_events_match_the_weather()
	_check_event_enum_order_is_stable()
	_check_aurora_is_night_only_and_clear_or_cirrus()
	_check_lightning_schedule_flickers()
	_check_shooting_star_schedule()
	_report()


func _check_same_day_is_reproducible() -> void:
	var first = WeatherScript.new()
	var second = WeatherScript.new()
	first.update(7, 12.0, 0.0)
	second.update(7, 12.0, 0.0)
	_assert(first.weather_type == second.weather_type, "the same day selects the same weather arc")
	_assert(is_equal_approx(first.coverage, second.coverage), "the same day and hour reproduce cloud coverage")
	_assert(first.cloud_tint == second.cloud_tint, "the same day and hour reproduce cloud tint")
	_assert(first.ambient_tint == second.ambient_tint, "the same day and hour reproduce ambient tint")
	_assert(first.wind_offset == second.wind_offset, "the same day reproduces its initial wind offset")
	_assert(first.event_type == second.event_type and is_equal_approx(first.event_energy, second.event_energy),
		"the same day and hour reproduce the signature event")


func _check_adjacent_days_change_weather() -> void:
	var weather = WeatherScript.new()
	weather.update(1, 12.0, 0.0)
	var day_one_type: int = weather.weather_type
	weather.update(2, 12.0, 0.0)
	_assert(weather.weather_type != day_one_type, "day one and day two select different weather")


func _check_wind_moves_at_a_fixed_hour() -> void:
	var weather = WeatherScript.new()
	weather.update(19, 12.0, 0.0)
	var before: Vector2 = weather.wind_offset
	weather.update(19, 12.0, 0.1)
	_assert(weather.wind_offset != before, "cloud wind advances while the displayed hour is fixed")


func _check_signature_events_match_the_weather() -> void:
	_check_event(WeatherScript.WeatherType.CLEAR, 6.0, WeatherScript.EventType.SUN_PILLAR,
		"clear sunrise shows a sun pillar")
	_check_event(WeatherScript.WeatherType.CLEAR, 0.0, WeatherScript.EventType.SHOOTING_STARS,
		"clear midnight shows shooting stars")
	_check_event(WeatherScript.WeatherType.CIRRUS, 12.0, WeatherScript.EventType.HALO_22,
		"cirrus noon shows a 22 degree halo")
	_check_event(WeatherScript.WeatherType.CUMULUS, 18.0, WeatherScript.EventType.CREPUSCULAR_RAYS,
		"cumulus sunset shows crepuscular rays")
	_check_event(WeatherScript.WeatherType.OVERCAST, 18.0, WeatherScript.EventType.LIGHT_BREAK,
		"overcast sunset shows a light break")
	_check_event(WeatherScript.WeatherType.STORM, 0.0, WeatherScript.EventType.LIGHTNING,
		"storm midnight shows distant lightning")
	_check_no_event(WeatherScript.WeatherType.CIRRUS, 18.0, "a cirrus halo stays out of sunset")
	_check_no_event(WeatherScript.WeatherType.STORM, 12.0, "storm lightning stays out of daytime")


func _check_event_enum_order_is_stable() -> void:
	var order := [
		WeatherScript.EventType.NONE, WeatherScript.EventType.SUN_PILLAR,
		WeatherScript.EventType.HALO_22, WeatherScript.EventType.CREPUSCULAR_RAYS,
		WeatherScript.EventType.LIGHT_BREAK, WeatherScript.EventType.LIGHTNING,
		WeatherScript.EventType.SHOOTING_STARS, WeatherScript.EventType.AURORA,
	]
	for index in order.size():
		_assert(order[index] == index, "event enum value %d keeps its meaning (AURORA appended last)" % index)


func _check_aurora_is_night_only_and_clear_or_cirrus() -> void:
	var aurora_days := 0
	var total_days := 200
	for day in range(1, total_days + 1):
		var weather = WeatherScript.new()
		for hour in [0.0, 2.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0, 22.0, 23.5]:
			weather.update(day, hour, 0.0)
			if weather.event_type != WeatherScript.EventType.AURORA:
				continue
			_assert(weather.weather_type == WeatherScript.WeatherType.CLEAR
				or weather.weather_type == WeatherScript.WeatherType.CIRRUS,
				"day %d: the aurora only appears under clear or cirrus weather" % day)
			_assert(hour >= 21.0 or hour <= 3.0, "day %d: the aurora only appears at night (hour %.1f)" % [day, hour])
			_assert(weather.event_energy > 0.0 and weather.event_progress >= 0.0 and weather.event_progress < 1.0,
				"day %d: the aurora carries energy and an azimuth seed" % day)
		weather.update(day, 22.0, 0.0)
		if weather.event_type == WeatherScript.EventType.AURORA:
			aurora_days += 1
	_assert(aurora_days > 0 and aurora_days < total_days / 2,
		"auroras are a minority of days (%d of %d)" % [aurora_days, total_days])
	var day := _find_day(WeatherScript.WeatherType.CLEAR, true)
	_assert(day > 0, "a clear aurora day exists")
	if day > 0:
		var weather = WeatherScript.new()
		for hour in [22.0, 0.0, 2.0]:
			weather.update(day, hour, 0.0)
			_assert(weather.event_type == WeatherScript.EventType.AURORA and weather.event_energy > 0.99,
				"a clear aurora night shows the aurora at %.1f" % hour)
		weather.update(day, 12.0, 0.0)
		_assert(weather.event_type != WeatherScript.EventType.AURORA, "the aurora is absent at noon")
	var cirrus_day := _find_day(WeatherScript.WeatherType.CIRRUS, true)
	_assert(cirrus_day > 0, "a cirrus aurora day exists")
	if cirrus_day > 0:
		var cirrus = WeatherScript.new()
		cirrus.update(cirrus_day, 0.0, 0.0)
		_assert(cirrus.event_type == WeatherScript.EventType.AURORA, "a cirrus aurora night shows the aurora")


func _check_lightning_schedule_flickers() -> void:
	var day := _find_day_for_type(WeatherScript.WeatherType.STORM)
	var weather = WeatherScript.new()
	var flashes := 0
	var peak := 0.0
	var was_lit := false
	var lit_frames := 0
	var frames := 60 * 60
	for frame in frames:
		weather.update(day, 0.0, 1.0 / 60.0)
		var lit: bool = weather.lightning_flash > 0.3
		if lit and not was_lit:
			flashes += 1
		if lit:
			lit_frames += 1
		was_lit = lit
		peak = maxf(peak, weather.lightning_flash)
	_assert(flashes >= 8, "a storm minute holds several separate flashes (%d)" % flashes)
	_assert(peak > 0.9, "a storm flash reaches full brightness (%.2f)" % peak)
	_assert(lit_frames < frames / 4, "the storm sky is mostly dark between flashes")

	var replay = WeatherScript.new()
	var matches := true
	var again = WeatherScript.new()
	for frame in 600:
		replay.update(day, 0.0, 1.0 / 60.0)
		again.update(day, 0.0, 1.0 / 60.0)
		matches = matches and is_equal_approx(replay.lightning_flash, again.lightning_flash)
	_assert(matches, "the flash schedule is deterministic for a day")

	var bolts := 0
	var by_day = WeatherScript.new()
	for frame in frames:
		by_day.update(day, 0.0, 1.0 / 60.0)
		if by_day.lightning_bolt > 0.9:
			bolts += 1
	_assert(bolts > 0, "some flashes carry a visible bolt")

	var noon = WeatherScript.new()
	for frame in 600:
		noon.update(day, 12.0, 1.0 / 60.0)
		_assert(noon.lightning_flash == 0.0, "no flashes at noon")
		if noon.lightning_flash != 0.0:
			break
	var clear = WeatherScript.new()
	clear.update(_find_day_for_type(WeatherScript.WeatherType.CLEAR), 0.0, 1.0)
	_assert(clear.lightning_flash == 0.0, "clear weather never flashes")


func _check_shooting_star_schedule() -> void:
	var day := _find_day(WeatherScript.WeatherType.CLEAR, false)
	var event_night = WeatherScript.new()
	var appearances := 0
	var active_frames := 0
	var longest := 0
	var seconds := 120
	# Measured per channel, and a progress reset starts a new streak: with dense
	# showers one streak can begin on the frame after another ends.
	var runs := [0, 0]
	var last_progress := [-1.0, -1.0]
	for frame in seconds * 30:
		event_night.update(day, 0.0, 1.0 / 30.0)
		var active := false
		for channel in 2:
			var progress: float = event_night.meteor_state[channel].x
			if progress >= 0.0:
				active = true
				if runs[channel] > 0 and progress < last_progress[channel]:
					appearances += 1
					runs[channel] = 0
				runs[channel] += 1
				longest = maxi(longest, runs[channel])
			elif runs[channel] > 0:
				appearances += 1
				runs[channel] = 0
			last_progress[channel] = progress
		if active:
			active_frames += 1
	_assert(event_night.event_type == WeatherScript.EventType.SHOOTING_STARS, "the test night is a shooting star night")
	_assert(appearances >= 4, "a shooting star night has several streaks per two minutes (%d)" % appearances)
	_assert(float(longest) / 30.0 <= 1.3, "a streak lasts about a second (%.2f s)" % (float(longest) / 30.0))

	var quiet_day := _find_day(WeatherScript.WeatherType.CLEAR, true)
	var quiet = WeatherScript.new()
	var quiet_active := 0
	for frame in seconds * 30:
		quiet.update(quiet_day, 0.0, 1.0 / 30.0)
		if quiet.meteor_state[0].x >= 0.0 or quiet.meteor_state[1].x >= 0.0:
			quiet_active += 1
	_assert(quiet_active < active_frames, "an aurora night has fewer meteors than a shooting star night")

	var storm = WeatherScript.new()
	var storm_day := _find_day_for_type(WeatherScript.WeatherType.STORM)
	for frame in 600:
		storm.update(storm_day, 0.0, 1.0 / 30.0)
		_assert(storm.meteor_state[0].x < 0.0 and storm.meteor_state[1].x < 0.0, "no meteors through a storm")
		if storm.meteor_state[0].x >= 0.0 or storm.meteor_state[1].x >= 0.0:
			break
	var noon = WeatherScript.new()
	noon.update(day, 12.0, 20.0)
	_assert(noon.meteor_state[0].x < 0.0 and noon.meteor_state[1].x < 0.0, "no meteors at noon")


func _check_event(weather_type: int, hour: float, expected_event: int, message: String) -> void:
	# Ordinary nights: an aurora night would replace the shooting-star event.
	var day := _find_day(weather_type, false)
	_assert(day > 0, "a deterministic test day exists for weather type %d" % weather_type)
	if day <= 0:
		return
	var weather = WeatherScript.new()
	weather.update(day, hour, 0.0)
	_assert(weather.event_type == expected_event, message)
	_assert(weather.event_energy > 0.8, "%s with strong energy" % message)
	if expected_event == WeatherScript.EventType.LIGHTNING:
		_assert(weather.lightning_energy > 0.8, "the storm signature raises lightning energy")


func _check_no_event(weather_type: int, hour: float, message: String) -> void:
	var day := _find_day_for_type(weather_type)
	if day <= 0:
		_assert(false, "a deterministic test day exists for weather type %d" % weather_type)
		return
	var weather = WeatherScript.new()
	weather.update(day, hour, 0.0)
	_assert(weather.event_type == WeatherScript.EventType.NONE, message)
	_assert(weather.event_energy < 0.01, "%s with no event energy" % message)


func _find_day_for_type(expected_type: int) -> int:
	var weather = WeatherScript.new()
	for day in range(1, 128):
		weather.update(day, 12.0, 0.0)
		if weather.weather_type == expected_type:
			return day
	return 0


func _find_day(expected_type: int, with_aurora: bool) -> int:
	var weather = WeatherScript.new()
	for day in range(1, 400):
		weather.update(day, 12.0, 0.0)
		if weather.weather_type == expected_type and weather.aurora_night == with_aurora:
			return day
	return 0


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _report() -> void:
	if _failures.is_empty():
		print("OK: daily sky weather is repeatable, changes by day, drifts at fixed time, and gates signature events by weather.")
		quit(0)
		return
	printerr("FAIL: sky weather checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)
