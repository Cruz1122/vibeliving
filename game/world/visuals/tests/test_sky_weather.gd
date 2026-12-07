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


func _check_event(weather_type: int, hour: float, expected_event: int, message: String) -> void:
	var day := _find_day_for_type(weather_type)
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
