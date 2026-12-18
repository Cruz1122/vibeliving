extends SceneTree
## Headless checks for the continuous day/night cycle (#132).
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_day_night_cycle.gd
##
## The four phases must differ in sun direction, sun energy, ambient light,
## exposure and sky uniforms. Night must show the moon and stars; dawn and dusk
## must keep the warm horizon band. The visible sun/moon disk follows every
## rendered frame (every rendered frame) while the expensive
## directional-light aim stays on its bounded cadence. The default shadow draw
## distance is 100 m, at least 80 m, and shared by the sun and the moon.

const PROFILE: PackedScene = preload("res://game/world/visuals/vibeliving_visual_profile.tscn")
const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")

const NOON_HOUR: float = 12.0
const DAWN_HOUR: float = 6.0
const DUSK_HOUR: float = 18.0
const MIDNIGHT_HOUR: float = 0.0
const NOON_ELAPSED: float = 120.0
const MIDNIGHT_ELAPSED: float = 480.0

## One rendered frame at 60 Hz, three seconds of samples. The sun moves
## 14.9 deg per game hour and one game hour is 30 real seconds, so a 60 Hz
## frame moves it ~0.0083 deg: six times inside the 0.05 deg budget.
const FRAME_SECONDS: float = 1.0 / 60.0
const SAMPLE_FRAMES: int = 180
const MAX_FRAME_STEP_DEG: float = 0.05
const MIN_CHANGED_FRAME_RATIO: float = 0.95
const MIN_SHADOW_AIM_STEPS: int = 14
const MAX_SHADOW_AIM_STEPS: int = 16
const SHADOW_MIN_DISTANCE: float = 40.0
const SHADOW_MAX_DISTANCE: float = 160.0
const SHADOW_DEFAULT_DISTANCE: float = 100.0
const BASELINE_NIGHT_FOG_DENSITY: float = 0.0026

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

	_check_structure(cycle, sun, moon)
	_check_local_resources()
	_check_weather_and_quality(cycle, environment, sky_material)
	_check_weather_readability(cycle, environment, sky_material)
	_check_lightning_lights_the_scene(cycle, environment, sky_material, moon)
	_check_shadow_distance(cycle, sun, moon, profile)
	_check_phase_contrast(cycle, sun, moon, environment, sky_material)
	_check_continuous_motion(cycle, sun, moon, sky_material)
	_check_color_threshold_and_aim_cadence(cycle, sun, environment, sky_material)
	_check_shadow_quality(cycle, sun, moon, sky_material)
	_check_clock_binding(cycle, sun, profile)
	_check_sunrise_transition(cycle, sun, moon, sky_material)

	profile.queue_free()
	await process_frame
	_report()


func _check_structure(cycle: DayNightCycle, sun: DirectionalLight3D, moon: DirectionalLight3D) -> void:
	_assert(sun.shadow_enabled, "the sun keeps casting shadows")
	_assert(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"the sun keeps two shadow splits")
	_assert(moon.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"the moon also uses two shadow splits")
	_assert(moon.shadow_enabled, "the moon keeps casting shadows")
	_assert(is_equal_approx(cycle.shadow_max_distance, SHADOW_DEFAULT_DISTANCE),
		"the profile defaults to a 100 m shadow range")
	_assert(is_equal_approx(sun.directional_shadow_max_distance, cycle.shadow_max_distance),
		"the sun follows the profile shadow range")
	_assert(is_equal_approx(moon.directional_shadow_max_distance, cycle.shadow_max_distance),
		"the moon follows the profile shadow range")
	_assert(sun.directional_shadow_max_distance >= 80.0, "the default shadow range reaches 80 m")


## Regression for shadow artifacts: a fixed 0.04 bias caused acne, splits had
## visible seams, and grazing sun angles striped the ground.
func _check_shadow_quality(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	sky_material: ShaderMaterial
) -> void:
	_assert(sun.directional_shadow_blend_splits and moon.directional_shadow_blend_splits,
		"shadow splits blend so the cascade seam is not visible")
	var min_horizontal := 1.0
	var finite := true
	for step in range(0, 97):
		var hour := step * 0.25
		cycle.set_time_of_day(hour)
		var sun_dir: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
		var moon_dir: Vector3 = sky_material.get_shader_parameter(&"moon_direction")
		finite = finite and sun_dir.is_finite() and moon_dir.is_finite()
		# The shader builds the moon basis from cross(UP, moon_dir); it must never
		# collapse to a zero vector (NaN after normalize).
		min_horizontal = minf(min_horizontal, Vector2(moon_dir.x, moon_dir.z).length())
		finite = finite and sun.shadow_bias >= 0.1 and sun.shadow_bias <= 0.4
		finite = finite and moon.shadow_bias >= 0.1 and moon.shadow_bias <= 0.4
	_assert(finite, "sky directions are finite and shadow bias stays in 0.1-0.4 all day")
	_assert(min_horizontal > 0.1, "the moon basis never degenerates at the zenith")
	cycle.set_time_of_day(12.0)
	var noon_bias := sun.shadow_bias
	var noon_opacity := sun.shadow_opacity
	cycle.set_time_of_day(6.25)
	_assert(sun.shadow_bias > noon_bias, "a grazing sun raises the shadow bias")
	_assert(sun.shadow_opacity < noon_opacity, "a grazing sun fades the shadow")
	cycle.set_time_of_day(12.0)


func _check_local_resources() -> void:
	var first := PROFILE.instantiate()
	var second := PROFILE.instantiate()
	var first_environment := (first.get_node("WorldEnvironment") as WorldEnvironment).environment
	var second_environment := (second.get_node("WorldEnvironment") as WorldEnvironment).environment
	_assert(first_environment != second_environment, "each profile owns its environment resource")
	# The sky is shared on purpose. In GL Compatibility a Sky that is set up but
	# freed before its first draw stays on the renderer's dirty list, which later
	# allocates radiance for it that is never freed ("Texture ... leaked" on exit).
	# A per-instance sky did exactly that for the duplicate profile the street
	# carries; the profile is a singleton, so one sky serves every instance.
	_assert(first_environment.sky == second_environment.sky, "profiles share the one sky resource")
	first_environment.ambient_light_energy = 0.01
	_assert(not is_equal_approx(second_environment.ambient_light_energy, 0.01),
		"mutating one profile does not change the other")
	first.free()
	second.free()


func _check_weather_and_quality(
	cycle: DayNightCycle,
	environment: Environment,
	sky_material: ShaderMaterial,
) -> void:
	_assert(cycle.has_method(&"set_sky_quality"), "the cycle accepts the graphics preset's sky level")
	cycle.set_time_of_day(NOON_HOUR)
	var weather_type: int = sky_material.get_shader_parameter(&"weather_type")
	var cloud_coverage: float = sky_material.get_shader_parameter(&"cloud_coverage")
	var cloud_tint: Color = sky_material.get_shader_parameter(&"cloud_tint")
	var event_kind: int = sky_material.get_shader_parameter(&"event_kind")
	var ambient_color := environment.ambient_light_color
	var ambient_energy := environment.ambient_light_energy
	var fog_color := environment.fog_light_color
	var fog_density := environment.fog_density
	var expected_layers: Array[int] = [1, 2, 3, 3]
	var expected_taps: Array[int] = [0, 3, 5, 6]
	for quality in 4:
		cycle.set_sky_quality(quality)
		_assert(sky_material.get_shader_parameter(&"cloud_layer_count") == expected_layers[quality],
			"sky quality %d selects its documented cloud layers" % quality)
		_assert(sky_material.get_shader_parameter(&"ray_taps") == expected_taps[quality],
			"sky quality %d selects its documented event tap count" % quality)
		_assert(sky_material.get_shader_parameter(&"cloud_detail") == (quality == 3),
			"only epic adds detail noise")
		_assert(sky_material.get_shader_parameter(&"weather_type") == weather_type
			and is_equal_approx(sky_material.get_shader_parameter(&"cloud_coverage"), cloud_coverage)
			and sky_material.get_shader_parameter(&"cloud_tint") == cloud_tint
			and sky_material.get_shader_parameter(&"event_kind") == event_kind,
			"quality %d preserves the selected weather, colors, and event" % quality)
		_assert(environment.ambient_light_color == ambient_color
			and is_equal_approx(environment.ambient_light_energy, ambient_energy)
			and environment.fog_light_color == fog_color
			and is_equal_approx(environment.fog_density, fog_density),
			"quality %d preserves weather-driven ambient and fog" % quality)
	cycle.set_sky_quality(2)

	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": NOON_ELAPSED}), "the weather test clock reads day one noon")
	cycle.bind_clock(clock)
	var day_one_type: int = sky_material.get_shader_parameter(&"weather_type")
	var day_one_ambient := environment.ambient_light_color
	_assert(clock.from_save({"day": 2, "elapsed": NOON_ELAPSED}), "the weather test clock reads day two noon")
	cycle.advance(FRAME_SECONDS)
	var day_two_type: int = sky_material.get_shader_parameter(&"weather_type")
	_assert(day_one_type != day_two_type, "a new clock day selects a different deterministic weather arc")
	_assert(environment.ambient_light_color != day_one_ambient,
		"the weather change reaches the shared ambient light indoors")
	cycle.bind_clock(null)
	clock.free()


func _check_weather_readability(
	cycle: DayNightCycle,
	environment: Environment,
	sky_material: ShaderMaterial,
) -> void:
	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": 120.0}), "the baseline dusk clock is valid")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(DUSK_HOUR)
	var clear_dusk_energy := environment.ambient_light_energy
	var clear_dusk_exposure := environment.tonemap_exposure

	_assert(clock.from_save({"day": 6, "elapsed": 120.0}), "the cumulus dusk clock is valid")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(DUSK_HOUR)
	_assert(sky_material.get_shader_parameter(&"weather_type") == 2,
		"day six keeps its authored cumulus arc at dusk")
	_assert(environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"non-storm weather preserves the profile's original color ambient source")
	_assert(environment.ambient_light_energy >= clear_dusk_energy * 0.98,
		"cumulus dusk does not materially reduce world ambient light")
	_assert(environment.tonemap_exposure >= clear_dusk_exposure - 0.01,
		"cumulus dusk keeps baseline exposure for readable ground")

	_assert(clock.from_save({"day": 1, "elapsed": 120.0}), "the baseline night clock is valid")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(MIDNIGHT_HOUR)
	var clear_night_energy := environment.ambient_light_energy
	var clear_night_exposure := environment.tonemap_exposure
	var clear_night_source := environment.ambient_light_source

	_assert(clock.from_save({"day": 3, "elapsed": 120.0}), "the storm night clock is valid")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(MIDNIGHT_HOUR)
	_assert(sky_material.get_shader_parameter(&"weather_type") == 4,
		"day three keeps its authored storm arc at midnight")
	_assert(environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"storm keeps the profile's weather-tinted color ambient for readable surfaces")
	_assert(environment.ambient_light_energy >= clear_night_energy * 2.80,
		"storm night raises cool ambient fill enough to reveal street details")
	_assert(environment.ambient_light_energy <= clear_night_energy * 3.20,
		"storm night fill stays within its authored cap")
	_assert(environment.tonemap_exposure >= clear_night_exposure - 0.06,
		"storm night stays within a readable exposure range")
	_assert(environment.tonemap_exposure <= clear_night_exposure + 0.05,
		"storm exposure does not wash out the night sky")
	_assert(environment.fog_density <= BASELINE_NIGHT_FOG_DENSITY * 1.35,
		"storm fog does not erase nearby street details")
	_assert(environment.ambient_light_color.b > environment.ambient_light_color.r,
		"storm keeps a cool ambient tint while preserving readability")

	_assert(clock.from_save({"day": 3, "elapsed": 120.0}), "the storm day clock is valid")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(NOON_HOUR)
	var clear_noon_clock: GameClock = GameClockScript.new()
	_assert(clear_noon_clock.from_save({"day": 1, "elapsed": 120.0}), "the clear noon clock is valid")
	cycle.bind_clock(clear_noon_clock)
	cycle.set_time_of_day(NOON_HOUR)
	var clear_noon_energy := environment.ambient_light_energy
	_assert(clock.from_save({"day": 3, "elapsed": 120.0}), "the storm noon clock can be restored")
	cycle.bind_clock(clock)
	cycle.set_time_of_day(NOON_HOUR)
	_assert(is_equal_approx(environment.ambient_light_energy, clear_noon_energy),
		"storm's extra ambient fill fades out during daylight")
	clear_noon_clock.free()

	_assert(clock.from_save({"day": 1, "elapsed": 120.0}), "the cycle can restore its baseline weather")
	cycle.bind_clock(clock)
	_assert(environment.ambient_light_source == clear_night_source,
		"leaving storm restores the baseline ambient source")
	cycle.bind_clock(null)
	clock.free()


func _check_lightning_lights_the_scene(
	cycle: DayNightCycle,
	environment: Environment,
	sky_material: ShaderMaterial,
	moon: DirectionalLight3D,
) -> void:
	var weather_script: GDScript = load("res://game/world/visuals/sky_weather.gd")
	var original_weather = cycle._weather
	var storm = weather_script.new()
	for day in range(1, 128):
		storm._select_day(day)
		if storm.weather_type == weather_script.WeatherType.STORM:
			break
	storm.day = 1
	cycle._weather = storm
	cycle.set_time_of_day(MIDNIGHT_HOUR)
	var calm_ambient := INF
	var flash_ambient := 0.0
	var flash_uniform := 0.0
	var moon_flash_energy := 0.0
	var moon_calm_energy := INF
	for frame in 60 * 30:
		cycle.advance(FRAME_SECONDS)
		calm_ambient = minf(calm_ambient, environment.ambient_light_energy)
		flash_ambient = maxf(flash_ambient, environment.ambient_light_energy)
		flash_uniform = maxf(flash_uniform, float(sky_material.get_shader_parameter(&"lightning_flash")))
		moon_flash_energy = maxf(moon_flash_energy, moon.light_energy)
		moon_calm_energy = minf(moon_calm_energy, moon.light_energy)
	_assert(flash_uniform > 0.9, "a storm night feeds flashes to the sky shader (%.2f)" % flash_uniform)
	_assert(flash_ambient > calm_ambient + 0.5, "a lightning flash lifts the ambient light so the ground lights up")
	_assert(moon_flash_energy > moon_calm_energy + 0.5, "a lightning flash lifts the moon light")
	cycle.set_sky_quality(0)
	_assert(sky_material.get_shader_parameter(&"fx_quality") == 0, "low quality tells the sky to drop bolt and aurora detail")
	cycle.set_sky_quality(2)
	cycle.set_time_of_day(NOON_HOUR)
	cycle.advance(FRAME_SECONDS)
	_assert(is_equal_approx(sky_material.get_shader_parameter(&"lightning_flash"), 0.0), "noon storms do not flash")
	cycle._weather = original_weather


func _check_shadow_distance(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	profile: Node,
) -> void:
	_assert(profile.has_method(&"set_shadow_distance"),
		"the profile exposes the shadow-distance setting")
	profile.set_shadow_distance(120.0)
	_assert(is_equal_approx(sun.directional_shadow_max_distance, 120.0)
		and is_equal_approx(moon.directional_shadow_max_distance, 120.0),
		"the profile setter moves both directional shadows")
	cycle.shadow_max_distance = 999.0
	_assert(is_equal_approx(sun.directional_shadow_max_distance, SHADOW_MAX_DISTANCE)
		and is_equal_approx(moon.directional_shadow_max_distance, SHADOW_MAX_DISTANCE),
		"the profile clamps an oversized shadow range")
	cycle.shadow_max_distance = -10.0
	_assert(is_equal_approx(sun.directional_shadow_max_distance, SHADOW_MIN_DISTANCE)
		and is_equal_approx(moon.directional_shadow_max_distance, SHADOW_MIN_DISTANCE),
		"the profile clamps a negative shadow range to the minimum")
	cycle.shadow_max_distance = SHADOW_DEFAULT_DISTANCE
	_assert(is_equal_approx(sun.directional_shadow_max_distance, SHADOW_DEFAULT_DISTANCE)
		and is_equal_approx(moon.directional_shadow_max_distance, SHADOW_DEFAULT_DISTANCE),
		"the profile restores the default shadow range")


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
	var late_dusk := _snapshot(cycle, sun, moon, environment, sky_material, DUSK_HOUR + 0.5)
	var nightfall := _snapshot(cycle, sun, moon, environment, sky_material, 19.0)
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

	_assert(late_dusk["star_energy"] < 0.9 and late_dusk["moon_energy"] < midnight["moon_energy"],
		"the night sky is still arriving at 18:30")
	_assert(nightfall["star_energy"] > 0.99 and nightfall["moon_energy"] > 0.2,
		"stars and moon are fully up at 19:00")
	_assert(nightfall["zenith"].get_luminance() < late_dusk["zenith"].get_luminance(),
		"the sky keeps darkening from 18:30 to 19:00")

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


func _check_continuous_motion(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	sky_material: ShaderMaterial,
) -> void:
	# GameClock only visits 08:00-04:00, so 06:00 is a pinned preview: step the
	# same hour math one 60 Hz game frame at a time. The live path is sampled at
	# dusk and midnight with the bound clock.
	_check_pinned_dawn(cycle, sky_material)
	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": _elapsed_at_hour(DUSK_HOUR)}),
		"the test clock reaches dusk")
	cycle.bind_clock(clock)
	var dusk_samples := _sample_live_motion(cycle, clock, sun, sky_material, &"sun_direction")
	_assert(dusk_samples["changed"] >= int(SAMPLE_FRAMES * MIN_CHANGED_FRAME_RATIO),
		"the visible sun moves on at least 30 frames per second at dusk")
	_assert(dusk_samples["max_step_deg"] > 0.0 and dusk_samples["max_step_deg"] < MAX_FRAME_STEP_DEG,
		"the visible sun never jumps more than 0.05 deg per frame at dusk (max %.5f)" % dusk_samples["max_step_deg"])
	_assert(dusk_samples["light_changes"] >= MIN_SHADOW_AIM_STEPS and dusk_samples["light_changes"] <= MAX_SHADOW_AIM_STEPS,
		"the shadow aim stays on its 5 Hz cadence at dusk (got %d)" % dusk_samples["light_changes"])

	var fast_updates := _count_sky_updates(cycle, clock, sky_material, 1.0 / 240.0, 240)
	_assert(fast_updates >= 240,
		"a 240 Hz renderer moves the visible sky every rendered frame")

	_assert(clock.from_save({"day": 1, "elapsed": _elapsed_at_hour(MIDNIGHT_HOUR)}),
		"the test clock reaches midnight")
	cycle.bind_clock(clock)
	var moon_samples := _sample_live_motion(cycle, clock, moon, sky_material, &"moon_direction")
	_assert(moon_samples["changed"] >= int(SAMPLE_FRAMES * MIN_CHANGED_FRAME_RATIO),
		"the visible moon moves on at least 30 frames per second at midnight")
	_assert(moon_samples["max_step_deg"] > 0.0 and moon_samples["max_step_deg"] < MAX_FRAME_STEP_DEG,
		"the visible moon never jumps more than 0.05 deg per frame (max %.5f)" % moon_samples["max_step_deg"])
	_assert(moon_samples["light_changes"] >= MIN_SHADOW_AIM_STEPS and moon_samples["light_changes"] <= MAX_SHADOW_AIM_STEPS,
		"the moon shadow aim stays on its 5 Hz cadence (got %d)" % moon_samples["light_changes"])

	cycle.bind_clock(null)
	clock.free()


func _check_color_threshold_and_aim_cadence(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	environment: Environment,
	sky_material: ShaderMaterial,
) -> void:
	_assert(DayNightCycle.LIGHT_UPDATE_HERTZ >= 5.0,
		"directional light aim cadence is at least 5 Hz (got %.2f)" % DayNightCycle.LIGHT_UPDATE_HERTZ)
	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": _elapsed_at_hour(NOON_HOUR)}),
		"threshold test clock reaches noon")
	cycle.bind_clock(clock)
	var writes_before := cycle.get_color_write_count()
	var ambient_before := environment.ambient_light_color
	var zenith_before: Color = sky_material.get_shader_parameter(&"zenith_color")
	# 5 frames at 60 Hz = 5/1800 game hours = 1/360 < 1/240 threshold.
	for _frame in 5:
		clock.advance(FRAME_SECONDS)
		cycle.advance(FRAME_SECONDS)
	_assert(cycle.get_color_write_count() == writes_before,
		"sub-threshold hour movement skips sky/environment colour writes (got %d extra)" % [cycle.get_color_write_count() - writes_before])
	_assert(environment.ambient_light_color == ambient_before
		and sky_material.get_shader_parameter(&"zenith_color") == zenith_before,
		"sub-threshold frames keep cached ambient and zenith colours")
	# Advance past 1/240 game hour (10 more frames -> 15/1800 = 1/120 > 1/240).
	for _frame in 10:
		clock.advance(FRAME_SECONDS)
		cycle.advance(FRAME_SECONDS)
	_assert(cycle.get_color_write_count() > writes_before,
		"crossing the 1/240 game-hour threshold writes sky/environment colours")
	# Over 1 real second (60 frames), colour writes stay quantized (<= 10) while sun aims >= 5 times.
	var sec_writes_before := cycle.get_color_write_count()
	var prev_rot := sun.rotation
	var aims := 0
	for _frame in 60:
		clock.advance(FRAME_SECONDS)
		cycle.advance(FRAME_SECONDS)
		if sun.rotation != prev_rot:
			aims += 1
			prev_rot = sun.rotation
	var sec_writes := cycle.get_color_write_count() - sec_writes_before
	_assert(sec_writes > 0 and sec_writes <= 10,
		"one second of 60 Hz frames quantizes colour writes to ~8/s (got %d)" % sec_writes)
	_assert(aims >= 5,
		"the sun aims at least 5 times per second (got %d)" % aims)
	cycle.bind_clock(null)
	clock.free()


## Steps a pinned 06:00 preview one 60 Hz game frame at a time. This is the
## same direction math the live cycle runs; at 06:00 the bound clock cannot
## reach (the contract skips 04:00-08:00) and sleep plays it as a transition.
func _check_pinned_dawn(cycle: DayNightCycle, sky_material: ShaderMaterial) -> void:
	var hour := DAWN_HOUR
	var hours_per_frame := FRAME_SECONDS / GameClock.REAL_SECONDS_PER_GAME_HOUR
	cycle.set_time_of_day(hour)
	var previous_direction: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	var previous_horizon: Color = sky_material.get_shader_parameter(&"horizon_color")
	var max_step := 0.0
	var moved := 0
	var colours_moved := 0
	for frame in SAMPLE_FRAMES:
		hour += hours_per_frame
		cycle.set_time_of_day(hour)
		var direction: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
		var horizon: Color = sky_material.get_shader_parameter(&"horizon_color")
		max_step = maxf(max_step, rad_to_deg(previous_direction.angle_to(direction)))
		if direction != previous_direction:
			moved += 1
		if horizon != previous_horizon:
			colours_moved += 1
		previous_direction = direction
		previous_horizon = horizon
	_assert(moved >= int(SAMPLE_FRAMES * MIN_CHANGED_FRAME_RATIO),
		"the 06:00 sun moves on at least 30 frames per second")
	_assert(colours_moved >= int(SAMPLE_FRAMES * MIN_CHANGED_FRAME_RATIO),
		"the 06:00 sky colours move on at least 30 frames per second")
	_assert(max_step > 0.0 and max_step < MAX_FRAME_STEP_DEG,
		"the 06:00 sun never jumps more than 0.05 deg per frame (max %.5f)" % max_step)


## Counts visible-sky updates over [param frames] rendered at [param delta].
## The visible sun/moon follows the renderer every frame; only the shadow aim
## stays on its bounded cadence.
func _count_sky_updates(
	cycle: DayNightCycle,
	clock: GameClock,
	sky_material: ShaderMaterial,
	delta: float,
	frames: int,
) -> int:
	var previous: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	var updates := 0
	for frame in frames:
		clock.advance(delta)
		cycle.advance(delta)
		var current: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
		if current != previous:
			updates += 1
		previous = current
	return updates


## Advances the bound clock and the cycle one rendered frame at a time and
## measures how far the shader direction moves and how often the light aim is
## rewritten. The shadow aim is the expensive branch, so it must stay capped.
func _sample_live_motion(
	cycle: DayNightCycle,
	clock: GameClock,
	light: DirectionalLight3D,
	sky_material: ShaderMaterial,
	uniform: StringName,
) -> Dictionary:
	var previous: Vector3 = sky_material.get_shader_parameter(uniform)
	var previous_rotation := light.rotation
	var max_step := 0.0
	var changed := 0
	var light_changes := 0
	for frame in SAMPLE_FRAMES:
		clock.advance(FRAME_SECONDS)
		cycle.advance(FRAME_SECONDS)
		var current: Vector3 = sky_material.get_shader_parameter(uniform)
		max_step = maxf(max_step, rad_to_deg(previous.angle_to(current)))
		if current != previous:
			changed += 1
		if light.rotation != previous_rotation:
			light_changes += 1
			previous_rotation = light.rotation
		previous = current
	return {"max_step_deg": max_step, "changed": changed, "light_changes": light_changes}


## Real seconds after WAKE_HOUR that make GameClock read [param hour].
func _elapsed_at_hour(hour: float) -> float:
	return fposmod(hour - float(GameClock.WAKE_HOUR), float(GameClock.HOURS_PER_DAY)) \
		* GameClock.REAL_SECONDS_PER_GAME_HOUR


func _check_clock_binding(cycle: DayNightCycle, sun: DirectionalLight3D, profile: Node) -> void:
	var clock: GameClock = GameClockScript.new()
	_assert(clock.from_save({"day": 1, "elapsed": NOON_ELAPSED}), "the test clock reads noon")
	_assert(profile.has_method(&"bind_clock"), "the profile exposes the clock binding")
	profile.bind_clock(clock)
	_assert(is_equal_approx(cycle.get_time_of_day(), NOON_HOUR), "binding applies the clock hour")
	var noon_energy := sun.light_energy

	_assert(clock.from_save({"day": 1, "elapsed": MIDNIGHT_ELAPSED}), "the test clock reads midnight")
	cycle.advance(FRAME_SECONDS)
	_assert(is_equal_approx(cycle.get_time_of_day(), MIDNIGHT_HOUR),
		"the next rendered frame reads the new clock hour")
	_assert(sun.light_energy < noon_energy, "the clock drives the sun energy down at night")

	cycle.set_time_of_day(25.0)
	_assert(is_equal_approx(cycle.get_time_of_day(), 1.0), "the cycle wraps a 25:00 preview to 01:00")
	cycle.release_time_override()
	clock.free()
	cycle.advance(FRAME_SECONDS)
	_assert(is_equal_approx(cycle.get_time_of_day(), MIDNIGHT_HOUR),
		"a freed clock leaves the last reading without an error")
	cycle.bind_clock(null)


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
		"weather_type": sky_material.get_shader_parameter(&"weather_type"),
		"cloud_coverage": sky_material.get_shader_parameter(&"cloud_coverage"),
		"cloud_tint": sky_material.get_shader_parameter(&"cloud_tint"),
		"event_kind": sky_material.get_shader_parameter(&"event_kind"),
		"event_energy": sky_material.get_shader_parameter(&"event_energy"),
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
		print("OK: dawn, day, dusk and night differ; the visible sky moves every frame while shadow aim and distance stay bounded.")
		quit(0)
		return
	printerr("FAIL: day/night checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)


func _check_sunrise_transition(
	cycle: DayNightCycle,
	sun: DirectionalLight3D,
	moon: DirectionalLight3D,
	sky_material: ShaderMaterial,
) -> void:
	# The accelerated sunrise updates the visible sky every frame, while the
	# directional-light aim stays on the 5 Hz cadence and is forced only at the
	# start and end of the transition.
	cycle.set_time_of_day(8.0)
	var expected_rotation := sun.rotation
	cycle.set_time_of_day(4.0)
	cycle.play_sunrise_transition(4.0, 8.0, 2.0)
	var previous_axis := sun.global_transform.basis.z.normalized()
	var was_sun_visible := sun.visible
	var prev_sun_rot := sun.rotation
	var prev_moon_rot := moon.rotation
	var prev_sky_dir: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	var max_light_step := 0.0
	var dawn_sun_aims := 0
	var dawn_moon_aims := 0
	var dawn_sky_updates := 0
	var halfway_checked := false
	for frame in 180:
		var active_before := cycle.is_transition_active()
		cycle.advance(FRAME_SECONDS)
		var axis := sun.global_transform.basis.z.normalized()
		if was_sun_visible and sun.visible:
			max_light_step = maxf(max_light_step, rad_to_deg(previous_axis.angle_to(axis)))
		was_sun_visible = sun.visible
		previous_axis = axis
		if active_before:
			if sun.rotation != prev_sun_rot:
				dawn_sun_aims += 1
				prev_sun_rot = sun.rotation
			if moon.rotation != prev_moon_rot:
				dawn_moon_aims += 1
				prev_moon_rot = moon.rotation
			var sky_dir: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
			if sky_dir != prev_sky_dir:
				dawn_sky_updates += 1
				prev_sky_dir = sky_dir
		if not halfway_checked and frame == 29:
			var halfway := cycle.get_time_of_day()
			_assert(halfway > 4.0 and halfway < 8.0, "the sunrise advances between frames")
			_assert(cycle.is_transition_active(), "the sunrise is still running halfway through")
			halfway_checked = true
	_assert(max_light_step < 7.5,
		"the shadow aim follows the accelerated sunrise in bounded steps (max %.2f deg)" % max_light_step)
	_assert(dawn_sky_updates >= 115,
		"the accelerated sunrise updates the visible sky every frame (got %d)" % dawn_sky_updates)
	_assert(dawn_sun_aims <= 12 and dawn_moon_aims <= 12,
		"the 4:00->8:00 sunrise keeps sun/moon re-aims on the 5 Hz cadence (sun=%d, moon=%d)" % [dawn_sun_aims, dawn_moon_aims])
	_assert(sun.rotation.is_equal_approx(expected_rotation),
		"the sunrise leaves the shadow aim on the final hour")
	_assert(absf(cycle.get_time_of_day() - 8.0) < 0.02, "the sleep transition reaches 08:00")
	_assert(not cycle.is_transition_active(), "the sleep transition ends")

	# Dedicated cadence count over a 2.1 s sunlit transition (non-multiple of 0.2 s):
	# 1 forced start + ~10 at 5 Hz + 1 forced end = ~12 light re-aims (never ~126).
	cycle.set_time_of_day(10.5)
	var expected_late_rotation := sun.rotation
	cycle.set_time_of_day(4.0)
	var prev_lit_rot := sun.rotation
	var lit_re_aims := 0
	cycle.play_sunrise_transition(6.5, 10.5, 2.1)
	if sun.rotation != prev_lit_rot:
		lit_re_aims += 1
		prev_lit_rot = sun.rotation
	_assert(lit_re_aims == 1, "starting the transition forces an immediate light re-aim")
	var prev_lit_sky: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
	var lit_sky_updates := 0
	for _frame in 130:
		var was_active := cycle.is_transition_active()
		cycle.advance(FRAME_SECONDS)
		if sun.rotation != prev_lit_rot:
			lit_re_aims += 1
			prev_lit_rot = sun.rotation
		if was_active:
			var sky_dir: Vector3 = sky_material.get_shader_parameter(&"sun_direction")
			if sky_dir != prev_lit_sky:
				lit_sky_updates += 1
				prev_lit_sky = sky_dir
	_assert(not cycle.is_transition_active(), "the 2.1 s accelerated transition completes")
	_assert(lit_sky_updates >= 120,
		"the accelerated transition keeps per-frame sky direction updates (got %d)" % lit_sky_updates)
	_assert(lit_re_aims >= 11 and lit_re_aims <= 13,
		"the accelerated transition re-aims the light at ~5 Hz plus start and end (got %d)" % lit_re_aims)
	_assert(sun.rotation.is_equal_approx(expected_late_rotation),
		"the end of the transition forces the final light orientation")
