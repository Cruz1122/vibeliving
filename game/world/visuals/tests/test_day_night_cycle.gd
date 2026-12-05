extends SceneTree
## Headless checks for the continuous day/night cycle (#132).
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_day_night_cycle.gd
##
## The four phases must differ in sun direction, sun energy, ambient light,
## exposure and sky uniforms. Night must show the moon and stars; dawn and dusk
## must keep the warm horizon band. The cycle follows the clock, but never more
## than once per bounded update window.

const PROFILE: PackedScene = preload("res://game/world/visuals/vibeliving_visual_profile.tscn")
const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")

const NOON_HOUR: float = 12.0
const DAWN_HOUR: float = 6.0
const DUSK_HOUR: float = 18.0
const MIDNIGHT_HOUR: float = 0.0
const NOON_ELAPSED: float = 120.0
const MIDNIGHT_ELAPSED: float = 480.0
const UPDATE_WINDOW: float = 1.0 / 2.0

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := PROFILE.instantiate()
	root.add_child(profile)
	await process_frame

	var cycle := profile.get_node_or_null("DayNightCycle") as DayNightCycle
	var sun := profile.get_node_or_null("DayNightCycle/Sun") as DirectionalLight3D
	var moon := profile.get_node_or_null("DayNightCycle/Moon") as DirectionalLight3D
	var environment_node := profile.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert(cycle != null, "the profile carries a DayNightCycle node")
	_assert(sun != null, "the cycle carries the sun")
	_assert(moon != null, "the cycle carries the moon")
	_assert(environment_node != null and environment_node.environment != null,
		"the profile carries the environment")
	if cycle == null or sun == null or moon == null or environment_node == null or environment_node.environment == null:
		profile.queue_free()
		await process_frame
		_report()
		return

	var environment := environment_node.environment
	var sky_material: ShaderMaterial = null
	if environment.sky != null:
		sky_material = environment.sky.sky_material as ShaderMaterial
	_assert(sky_material != null, "the sky uses a shader material")
	if sky_material == null:
		profile.queue_free()
		await process_frame
		_report()
		return

	_check_structure(sun, moon)
	_check_local_resources()
	_check_phase_contrast(cycle, sun, moon, environment, sky_material)
	_check_continuous_motion(cycle, sky_material)
	_check_clock_binding(cycle, sun, profile)
	_check_sunrise_transition(cycle)

	profile.queue_free()
	await process_frame
	_report()


func _check_structure(sun: DirectionalLight3D, moon: DirectionalLight3D) -> void:
	_assert(sun.shadow_enabled, "the sun keeps casting shadows")
	_assert(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"the sun keeps two shadow splits")
	_assert(moon.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"the moon also uses two shadow splits")


func _check_local_resources() -> void:
	var first := PROFILE.instantiate()
	var second := PROFILE.instantiate()
	var first_environment := (first.get_node("WorldEnvironment") as WorldEnvironment).environment
	var second_environment := (second.get_node("WorldEnvironment") as WorldEnvironment).environment
	_assert(first_environment != second_environment, "each profile owns its environment resource")
	_assert(first_environment.sky != second_environment.sky, "each profile owns its sky resource")
	_assert(first_environment.sky.sky_material != second_environment.sky.sky_material,
		"each profile owns its sky material resource")
	first_environment.ambient_light_energy = 0.01
	_assert(not is_equal_approx(second_environment.ambient_light_energy, 0.01),
		"mutating one profile does not change the other")
	first.free()
	second.free()


func _check_phase_contrast(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	environment: Environment,
	sky_material: ShaderMaterial,
) -> void:
	var noon := _snapshot(cycle, sun, moon, environment, sky_material, NOON_HOUR)
	var dawn := _snapshot(cycle, sun, moon, environment, sky_material, DAWN_HOUR)
	var dusk := _snapshot(cycle, sun, moon, environment, sky_material, DUSK_HOUR)
	var midnight := _snapshot(cycle, sun, moon, environment, sky_material, MIDNIGHT_HOUR)

	_assert(noon["sun_visible"], "the sun is visible at noon")
	_assert(noon["sun_energy"] > 1.0, "the noon sun is strong")
	_assert(noon["star_energy"] < 0.01, "no stars at noon")
	_assert(not noon["moon_visible"], "the moon is hidden at noon")

	_assert(not midnight["sun_visible"], "the sun is hidden at midnight")
	_assert(midnight["sun_energy"] < 0.01, "the sun contributes no energy at midnight")
	_assert(midnight["moon_visible"], "the moon is visible at midnight")
	_assert(midnight["moon_energy"] > 0.2, "the moon lights the night")
	_assert(midnight["star_energy"] > 0.9, "stars fill the night sky")
	_assert(midnight["ambient_energy"] < noon["ambient_energy"] * 0.5,
		"night ambient light is clearly below noon")
	_assert(midnight["exposure"] < noon["exposure"], "night uses a darker exposure")

	_assert(dawn["sun_visible"] and dusk["sun_visible"], "the sun is visible at dawn and dusk")
	_assert(dawn["sun_energy"] < noon["sun_energy"], "dawn sunlight is weaker than noon")
	_assert(dusk["sun_energy"] < noon["sun_energy"], "dusk sunlight is weaker than noon")
	_assert(dawn["twilight_energy"] > 0.9 and dusk["twilight_energy"] > 0.9,
		"dawn and dusk keep the warm horizon band")
	_assert(midnight["twilight_energy"] < 0.01, "midnight has no twilight band")

	var dawn_direction: Vector3 = dawn["sun_direction"]
	var dusk_direction: Vector3 = dusk["sun_direction"]
	_assert(dawn_direction.x > 0.5, "the dawn sun rises on the east side")
	_assert(dusk_direction.x < -0.5, "the dusk sun sets on the west side")

	_assert(not noon["zenith"].is_equal_approx(midnight["zenith"]), "the zenith color changes at night")
	_assert(not noon["ambient_color"].is_equal_approx(midnight["ambient_color"]),
		"the ambient color changes at night")
	_assert(noon["sun_rotation"] != midnight["sun_rotation"], "the sun direction changes at night")
	_assert(dawn["sun_rotation"] != dusk["sun_rotation"], "dawn and dusk point the sun opposite")
	_assert(_unique_rotations([noon["sun_rotation"], dawn["sun_rotation"], dusk["sun_rotation"], midnight["sun_rotation"]]),
		"the four phases use four different sun directions")

	var noon_direction: Vector3 = noon["sun_direction"]
	var light_axis: Vector3 = noon["light_axis"]
	_assert(light_axis.dot(noon_direction) > 0.999, "the sun light axis matches the sky sun direction")


func _check_continuous_motion(cycle: DayNightCycle, sky_material: ShaderMaterial) -> void:
	cycle.set_time_of_day(NOON_HOUR)
	var before: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	cycle.set_time_of_day(NOON_HOUR + 0.05)
	var after: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	var step := before.angle_to(after)
	_assert(step > 0.00001, "a five-minute step still moves the sun")
	_assert(step < 0.02, "a five-minute step moves the sun smoothly")
	_assert(is_equal_approx(cycle.get_time_of_day(), NOON_HOUR + 0.05),
		"the cycle stores the continuous hour")


func _check_clock_binding(cycle: DayNightCycle, sun: DirectionalLight3D, profile: Node) -> void:
	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": NOON_ELAPSED}), "the test clock reads noon")
	_assert(profile.has_method(&"bind_clock"), "the profile exposes the clock binding")
	profile.bind_clock(clock)
	_assert(is_equal_approx(cycle.get_time_of_day(), NOON_HOUR), "binding applies the clock hour")
	var noon_energy := sun.light_energy

	_assert(clock.from_save({"day": 1, "elapsed": MIDNIGHT_ELAPSED}), "the test clock reads midnight")
	cycle.advance(UPDATE_WINDOW * 0.5)
	_assert(is_equal_approx(cycle.get_time_of_day(), NOON_HOUR),
		"a half-window frame does not update the cycle")
	cycle.advance(UPDATE_WINDOW * 0.6)
	_assert(is_equal_approx(cycle.get_time_of_day(), MIDNIGHT_HOUR),
		"the next update window reads the new clock hour")
	_assert(sun.light_energy < noon_energy, "the clock drives the sun energy down at night")

	cycle.set_time_of_day(25.0)
	_assert(is_equal_approx(cycle.get_time_of_day(), 1.0), "the cycle wraps a 25:00 preview to 01:00")
	cycle.release_time_override()
	clock.free()
	cycle.advance(UPDATE_WINDOW * 1.1)
	_assert(is_equal_approx(cycle.get_time_of_day(), MIDNIGHT_HOUR),
		"a freed clock leaves the last reading without an error")


func _snapshot(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	environment: Environment,
	sky_material: ShaderMaterial,
	hour: float,
) -> Dictionary:
	cycle.set_time_of_day(hour)
	return {
		"sun_energy": sun.light_energy,
		"sun_visible": sun.visible,
		"sun_rotation": sun.rotation,
		"sun_direction": sky_material.get_shader_parameter(&"sun_direction"),
		"light_axis": sun.global_transform.basis.z.normalized(),
		"moon_energy": moon.light_energy,
		"moon_visible": moon.visible,
		"ambient_energy": environment.ambient_light_energy,
		"ambient_color": environment.ambient_light_color,
		"exposure": environment.tonemap_exposure,
		"star_energy": sky_material.get_shader_parameter(&"star_energy"),
		"twilight_energy": sky_material.get_shader_parameter(&"twilight_energy"),
		"zenith": sky_material.get_shader_parameter(&"zenith_color"),
	}


func _unique_rotations(rotations: Array) -> bool:
	for index in rotations.size():
		for other in range(index + 1, rotations.size()):
			var first: Vector3 = rotations[index]
			var second: Vector3 = rotations[other]
			if first.is_equal_approx(second):
				return false
	return true


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _report() -> void:
	if _failures.is_empty():
		print("OK: dawn, day, dusk and night differ; the cycle follows the clock at a bounded rate.")
		quit(0)
		return
	printerr("FAIL: day/night checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)

func _check_sunrise_transition(cycle: DayNightCycle) -> void:
	cycle.play_sunrise_transition(4.0, 8.0, 2.0)
	for i in 6:
		cycle.advance(0.5)
	_assert(absf(cycle.get_time_of_day() - 8.0) < 0.02, "the sleep transition reaches 08:00")
	_assert(not cycle.is_transition_active(), "the sleep transition ends")
