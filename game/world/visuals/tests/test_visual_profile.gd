extends SceneTree
## Headless checks for the shared visual profile.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_visual_profile.gd
##
## The profile ships one WorldEnvironment and one shadow-casting sun, keeps the
## GL Compatibility feature set (no SSAO, no glow pass), and stays a singleton
## even when two scenes in the same tree both instance it.

const PROFILE: PackedScene = preload("res://game/world/visuals/vibeliving_visual_profile.tscn")
const STREET: PackedScene = preload("res://game/world/environment/freelancer_street.tscn")
const GROUP: StringName = &"vibeliving_visual_profile"

var _failures: Array[String] = []


func _initialize() -> void:
	_check_profile()
	_run_remaining.call_deferred()


func _run_remaining() -> void:
	await _check_preset_pixel_floor()
	await _check_street()
	await _check_singleton()


func _check_profile() -> void:
	var profile := PROFILE.instantiate()
	var environment_node := profile.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert(environment_node != null, "the profile carries a WorldEnvironment")
	_assert(profile.find_children("*", "WorldEnvironment", true, false).size() == 1,
		"the shared profile owns exactly one WorldEnvironment")
	if environment_node == null or environment_node.environment == null:
		profile.free()
		return
	var environment := environment_node.environment
	_assert(profile.has_method(&"bind_clock"), "the profile binds the session clock")
	_assert(environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"ambient light uses color instead of sampling the sky radiance map")
	_assert(environment.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED,
		"reflected light disables the unused sky radiance map")
	_assert(environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "the environment uses ACES tonemapping")
	_assert(environment.adjustment_enabled, "the environment enables adjustments")
	_assert(environment.adjustment_saturation > 1.0, "the environment raises saturation")
	_assert(environment.adjustment_contrast > 1.0, "the environment raises contrast")
	_assert(environment.fog_enabled, "the profile layers cheap depth fog")
	_assert(not environment.ssao_enabled, "SSAO stays off to protect the frame budget")
	_assert(not environment.glow_enabled, "the glow pass stays off to protect the frame budget")
	var sun := profile.get_node_or_null("DayNightCycle/Sun") as DirectionalLight3D
	_assert(sun != null, "the profile carries the sun under the day/night cycle")
	_assert(profile.find_children("*", "DirectionalLight3D", true, false).size() == 2,
		"the shared profile keeps exactly one sun and one moon")
	if sun != null:
		_assert(sun.shadow_enabled, "the sun casts real shadows")
		_assert(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			"the sun uses two shadow splits instead of four")
		_assert(sun.shadow_bias >= 0.08, "the sun bias is high enough to avoid shadow acne")
		_assert(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")) >= 2048,
			"the default directional shadow atlas is at least 2048 (epic raises it to 4096 at runtime)")
		_assert(int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size")) >= 2048,
			"the positional shadow atlas is explicitly set to at least 2048")
		var sky_code := (load("res://game/world/visuals/sky.gdshader") as Shader).code
		var stars_start := sky_code.find("void add_stars(")
		var stars_end := sky_code.find("\n}\n", stars_start)
		_assert(stars_start >= 0 and stars_end > stars_start
				and not sky_code.substr(stars_start, stars_end - stars_start).contains("atan("),
			"stars use no pole-pinching equirectangular map")
		_assert(sky_code.contains("AT_CUBEMAP_PASS"), "sub-pixel sky detail stays out of the radiance cubemap")
		_assert(sun.directional_shadow_max_distance >= 80.0, "the shadow range reaches at least 80 m")
		_assert(sun.directional_shadow_max_distance <= 160.0, "the shadow range stays bounded")
		_assert(sun.light_energy > 1.0, "the sun is strong enough to read")
	var moon := profile.get_node_or_null("DayNightCycle/Moon") as DirectionalLight3D
	_assert(moon != null, "the profile carries a moon")
	if moon != null:
		_assert(moon.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			"the moon also uses two shadow splits")
	var sky := environment.sky
	_assert(sky != null, "the environment carries a sky")
	if sky != null:
		_assert(sky.radiance_size == Sky.RADIANCE_SIZE_32, "the sky radiance cubemap stays at 32 px")
		_assert(sky.process_mode == Sky.PROCESS_MODE_INCREMENTAL, "the sky radiance updates incrementally")
		var sky_material := sky.sky_material as ShaderMaterial
		_assert(sky_material != null, "the sky uses the custom shader instead of the procedural sky")
		_assert(sky_material != null and sky_material.shader != null
			and sky_material.shader.resource_path == "res://game/world/visuals/sky.gdshader",
			"the sky shader is the shared day/night shader")
		_assert(sky_material != null and sky_material.get_shader_parameter(&"star_energy") != null,
			"the sky shader exposes the day/night uniforms")
		_assert(sky_material != null and sky_material.get_shader_parameter(&"cloud_noise") != null,
			"the shared sky samples its seamless procedural cloud texture")
		_assert(sky_material != null and sky_material.get_shader_parameter(&"cloud_coverage") != null
			and sky_material.get_shader_parameter(&"event_kind") != null,
			"the shared sky exposes weather and signature-event uniforms")
		_assert(sky_material != null and int(sky_material.get_shader_parameter(&"cloud_layer_count")) == 2
			and int(sky_material.get_shader_parameter(&"ray_taps")) == 3
			and not bool(sky_material.get_shader_parameter(&"cloud_detail")),
			"the default sky matches the medium preset cost (2 layers, 3 ray taps)")
	profile.free()


func _check_preset_pixel_floor() -> void:
	var prefs := PlayerPreferences.new("user://test_visual_profile_floor_%d.cfg" % Time.get_ticks_usec())
	var uhd_preset := prefs.recommended_preset({
		"type": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU,
		"vendor": "Intel",
		"name": "Mesa Intel(R) UHD Graphics 630 (CFL GT2)",
	})
	_assert(uhd_preset == &"low", "UHD 630 selects the low integrated-GPU preset")
	var low_values := PlayerPreferences.preset_values(uhd_preset)
	_assert(is_equal_approx(float(low_values[&"render_scale"]), 0.67),
		"the integrated-GPU preset keeps the 0.67 render-scale floor")
	var viewport := SubViewport.new()
	PlayerPreferences.apply_graphics(viewport, [], 0, 40.0, 0, 0.25, false)
	_assert(is_equal_approx(viewport.scaling_3d_scale, 0.5),
		"render scale clamps at the 0.5 minimum floor")
	viewport.free()

	var profile := PROFILE.instantiate()
	var cycle := profile.get_node_or_null("DayNightCycle") as DayNightCycle
	var env := (profile.get_node_or_null("WorldEnvironment") as WorldEnvironment).environment
	var sky_material := env.sky.sky_material as ShaderMaterial
	root.add_child(profile)
	await process_frame
	_assert(cycle != null and cycle.has_method(&"get_sky_quality")
		and int(cycle.call(&"get_sky_quality")) == DayNightCycle.SKY_QUALITY_MEDIUM,
		"a fresh cycle starts at medium sky quality")
	var expected_by_preset := {
		&"low": [DayNightCycle.SKY_QUALITY_LOW, 1, 0, false, 0],
		&"medium": [DayNightCycle.SKY_QUALITY_MEDIUM, 2, 3, false, 1],
		&"high": [DayNightCycle.SKY_QUALITY_HIGH, 3, 5, false, 2],
		&"epic": [DayNightCycle.SKY_QUALITY_EPIC, 3, 6, true, 3],
	}
	var has_mapper := cycle != null and cycle.has_method(&"sky_quality_for_preset")
	_assert(has_mapper, "DayNightCycle exposes sky_quality_for_preset")
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var spec: Array = expected_by_preset[preset]
		var level := int(cycle.call(&"sky_quality_for_preset", preset)) if has_mapper else int(spec[0])
		_assert(level == int(spec[0]), "preset %s maps to sky quality %d" % [preset, spec[0]])
		cycle.set_sky_quality(level)
		if cycle.has_method(&"get_sky_quality"):
			_assert(int(cycle.call(&"get_sky_quality")) == level, "cycle records sky quality %d" % level)
		_assert(int(sky_material.get_shader_parameter(&"cloud_layer_count")) == int(spec[1]),
			"preset %s sets %d cloud layers" % [preset, spec[1]])
		_assert(int(sky_material.get_shader_parameter(&"ray_taps")) == int(spec[2]),
			"preset %s sets %d god-ray taps" % [preset, spec[2]])
		_assert(bool(sky_material.get_shader_parameter(&"cloud_detail")) == bool(spec[3]),
			"preset %s sets cloud_detail=%s" % [preset, str(spec[3])])
		_assert(int(sky_material.get_shader_parameter(&"fx_quality")) == int(spec[4]),
			"preset %s sets fx_quality=%d" % [preset, spec[4]])
		_assert(env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED,
			"preset %s keeps the sky radiance reflection disabled" % preset)
	if has_mapper:
		_assert(int(cycle.call(&"sky_quality_for_preset", &"custom")) == -1,
			"custom preset leaves sky quality untouched")
	root.remove_child(profile)
	profile.free()


func _check_street() -> void:
	var street := STREET.instantiate()
	var profile := street.get_node_or_null("VisualProfile")
	_assert(profile != null, "the street instances the visual profile")
	_assert(street.get_node_or_null("VisualProfile/WorldEnvironment") != null, "the street gets the profile environment")
	_assert(street.get_node_or_null("VisualProfile/DayNightCycle/Sun") != null, "the street gets the profile sun")
	var blobs := street.get_node_or_null("StreetProps/LampContactShadows") as MultiMeshInstance3D
	_assert(blobs != null, "the street grounds the lamp posts with contact blobs")
	if blobs != null:
		_assert(blobs.multimesh != null and blobs.multimesh.instance_count == 6,
			"one MultiMesh holds six lamp blobs")
	var halos := street.get_node_or_null("StreetProps/LampHalos") as MultiMeshInstance3D
	_assert(halos != null, "the street accents the lamps with additive halos")
	if halos != null:
		_assert(halos.multimesh != null and halos.multimesh.instance_count == 6,
			"one MultiMesh holds six lamp halos")
		_assert(halos.material_override is ShaderMaterial, "the halos share one additive shader")
	var lamp_lights := street.get_node_or_null("StreetProps/LampLights") as Node3D
	_assert(lamp_lights != null, "the street mounts real lights under the lamp heads")
	if lamp_lights != null:
		root.add_child(street)
		await process_frame
		var omnis: Array[Node] = lamp_lights.find_children("*", "OmniLight3D", false, false)
		_assert(omnis.size() == 6, "each of the six lamp heads gets an OmniLight3D")
		for light in omnis:
			var omni := light as OmniLight3D
			_assert(omni != null and not omni.visible, "street lamp lights stay off at noon")
			_assert(omni != null and not omni.shadow_enabled, "street lamp lights stay shadowless")
		if halos != null:
			_assert(not halos.visible, "the additive halos stay off at noon")
		var head := street.get_node_or_null("StreetProps/Lamp0Head") as StaticBody3D
		_assert(head != null, "the street keeps the lamp head mesh")
		if head != null:
			var noon_material := head.get("material") as StandardMaterial3D
			_assert(noon_material != null and not noon_material.emission_enabled,
				"the lamp head does not emit at noon")
		var cycle := street.get_node_or_null("VisualProfile/DayNightCycle") as DayNightCycle
		_assert(cycle != null, "the street keeps its day/night cycle")
		if cycle != null:
			cycle.set_time_of_day(17.9)
			await process_frame
			await process_frame
			for light in omnis:
				var omni := light as OmniLight3D
				_assert(omni != null and not omni.visible,
					"street lamp lights wait for the 18:00 switch")
			cycle.set_time_of_day(18.02)
			await process_frame
			await process_frame
			for light in omnis:
				var omni := light as OmniLight3D
				_assert(omni != null and omni.visible and omni.light_energy > 0.0,
					"street lamp lights switch on at 18:00")
			cycle.set_time_of_day(22.0)
			await process_frame
			await process_frame
			for light in omnis:
				var omni := light as OmniLight3D
				_assert(omni != null and omni.visible and omni.light_energy > 0.0,
					"street lamp lights turn on at night")
			if halos != null:
				_assert(halos.visible, "the additive halos return at night")
			if head != null:
				var night_material := head.get("material") as StandardMaterial3D
				_assert(night_material != null and night_material.emission_enabled,
					"the lamp head emits at night")
		street.get_parent().remove_child(street)
	street.free()


func _check_singleton() -> void:
	var first := PROFILE.instantiate()
	root.add_child(first)
	var second := PROFILE.instantiate()
	root.add_child(second)
	await process_frame
	await process_frame
	_assert(get_nodes_in_group(GROUP).size() == 1, "a duplicate profile frees itself")
	_assert(is_instance_valid(first), "the first profile stays in the tree")
	_assert(not is_instance_valid(second), "the second profile is gone")
	first.queue_free()
	await process_frame
	await _check_same_frame()
	await _check_queued_replacement()
	await _check_late_older()
	_report()


## Two profiles added under one wrapper before it enters the tree must leave one
## survivor, not two profiles that free each other.
func _check_same_frame() -> void:
	var wrapper := Node3D.new()
	var first := PROFILE.instantiate()
	var second := PROFILE.instantiate()
	wrapper.add_child(first)
	wrapper.add_child(second)
	root.add_child(wrapper)
	await process_frame
	await process_frame
	_assert(get_nodes_in_group(GROUP).size() == 1, "same-frame profiles leave one survivor")
	var live: Node = get_nodes_in_group(GROUP)[0] if get_nodes_in_group(GROUP).size() == 1 else null
	_assert(live != null and live.get_parent() == wrapper, "the survivor is the wrapper profile")
	_assert(live != null and live.get_node_or_null("WorldEnvironment") != null,
		"the survivor keeps its environment")
	wrapper.queue_free()
	await process_frame


## A profile queued for deletion must not make its replacement free itself.
func _check_queued_replacement() -> void:
	var old := PROFILE.instantiate()
	root.add_child(old)
	old.queue_free()
	var replacement := PROFILE.instantiate()
	root.add_child(replacement)
	await process_frame
	await process_frame
	_assert(is_instance_valid(replacement), "the replacement survives a queued profile")
	_assert(get_nodes_in_group(GROUP).size() == 1, "the queued replacement leaves one profile")
	replacement.queue_free()
	await process_frame


## An older profile added after a newer one must still win: the tree ends with
## one profile and it is the first created.
func _check_late_older() -> void:
	var older := PROFILE.instantiate()
	var newer := PROFILE.instantiate()
	root.add_child(newer)
	await process_frame
	await process_frame
	root.add_child(older)
	await process_frame
	await process_frame
	_assert(get_nodes_in_group(GROUP).size() == 1, "a late older profile leaves one survivor")
	_assert(is_instance_valid(older), "the older profile is the survivor")
	_assert(not is_instance_valid(newer), "the newer profile is retired")
	older.queue_free()
	await process_frame


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _report() -> void:
	if _failures.is_empty():
		print("OK: visual profile structure, budget guards and singleton behaviour validated.")
		quit(0)
		return
	printerr("FAIL: visual profile checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)
