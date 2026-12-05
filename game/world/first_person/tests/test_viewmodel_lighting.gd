extends SceneTree
## Moves the first-person hands/items with the world sun, moon and ambient.
## The viewmodel renders in a private World3D (transparent SubViewport), so it
## cannot inherit the shared profile's lighting by itself. This test proves the
## values are copied and that a night frame is at least 30 % darker.
## Run: godot --headless --path . -s res://game/world/first_person/tests/test_viewmodel_lighting.gd

const PROFILE_PATH := "res://game/world/visuals/vibeliving_visual_profile.tscn"
const VIEWMODEL_PATH := "res://game/world/first_person/viewmodel.tscn"
const LUMINANCE_DROP := 0.30
const BLEND_FRAMES := 240

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var profile := (load(PROFILE_PATH) as PackedScene).instantiate()
	root.add_child(profile)
	var host := Node3D.new()
	root.add_child(host)
	var viewmodel := (load(VIEWMODEL_PATH) as PackedScene).instantiate()
	host.add_child(viewmodel)
	await process_frame
	await process_frame

	var cycle := profile.get_node("DayNightCycle")
	_check(viewmodel.follow_visual_profile(profile, true), "the viewmodel follows the visual profile")
	cycle.set_time_of_day(12.0)
	_check(viewmodel.follow_visual_profile(profile, true), "the noon profile is readable")
	var noon: Dictionary = viewmodel.get_lighting_state()
	var noon_sun := profile.get_node("DayNightCycle/Sun") as DirectionalLight3D
	var noon_sun_energy := noon_sun.light_energy
	var noon_sun_visible := noon_sun.visible
	cycle.set_time_of_day(0.0)
	_check(viewmodel.follow_visual_profile(profile, true), "the night profile is readable")
	var night: Dictionary = viewmodel.get_lighting_state()

	var night_moon := profile.get_node("DayNightCycle/Moon") as DirectionalLight3D
	_check(noon_sun_visible and noon_sun_energy >= 1.0,
		"noon keeps the sun on (energy %.2f)" % noon_sun_energy)
	_check(night_moon.visible and night_moon.light_energy > 0.0,
		"night turns the moon on (energy %.2f)" % night_moon.light_energy)

	_check(float(noon[&"energy"]) > 1.0,
		"noon light is the warm sun (energy %.2f)" % noon[&"energy"])
	_check(float(night[&"energy"]) <= 0.35,
		"night light is the dim moon (energy %.2f)" % night[&"energy"])
	_check((night[&"color"] as Color).b > (night[&"color"] as Color).r,
		"night light is moon blue")
	_check(float(night[&"ambient_energy"]) <= float(noon[&"ambient_energy"]) * 0.5,
		"night ambient is darker (%.2f vs %.2f)" % [night[&"ambient_energy"], noon[&"ambient_energy"]])
	_check(float(night[&"exposure"]) < float(noon[&"exposure"]),
		"the world exposure is copied (%.2f vS %.2f)" % [night[&"exposure"], noon[&"exposure"]])

	var key := viewmodel.get_node("Display/Viewport/KeyLight") as DirectionalLight3D
	var environment := (viewmodel.get_node("Display/Viewport/Lighting") as WorldEnvironment).environment
	_check(is_equal_approx(key.light_energy, float(night[&"energy"])),
		"the viewmodel KeyLight is written")
	_check(environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"the viewmodel ambient is an explicit color")
	_check(is_equal_approx(environment.ambient_light_energy, float(night[&"ambient_energy"])),
		"the viewmodel ambient energy is written")
	_check(is_equal_approx(environment.tonemap_exposure, float(night[&"exposure"])),
		"the viewmodel exposure is written")

	var normal := Vector3(0.25, 1.0, 0.25).normalized()
	var noon_luminance := _illumination(noon, normal)
	var night_luminance := _illumination(night, normal)
	_check(noon_luminance > 0.2, "the noon hands receive real light (%.3f)" % noon_luminance)
	_check(night_luminance <= noon_luminance * (1.0 - LUMINANCE_DROP),
		"the night hands are at least %.0f%% darker (%.3f vs %.3f)" % [
			LUMINANCE_DROP * 100.0, night_luminance, noon_luminance])

	# A live sky step must not pop: one process frame moves partway, and the
	# blend settles exactly on the target after the smoothing window.
	cycle.set_time_of_day(12.0)
	viewmodel.follow_visual_profile(profile, true)
	cycle.set_time_of_day(0.0)
	viewmodel.follow_visual_profile(profile)
	viewmodel._process(1.0 / 60.0)
	var mid: Dictionary = viewmodel.get_lighting_state()
	_check(float(mid[&"energy"]) < float(noon[&"energy"]) and float(mid[&"energy"]) > float(night[&"energy"]),
		"the first frame blends instead of snapping (energy %.2f)" % mid[&"energy"])
	for index in BLEND_FRAMES:
		viewmodel._process(1.0 / 60.0)
	var settled: Dictionary = viewmodel.get_lighting_state()
	_check(absf(float(settled[&"energy"]) - float(night[&"energy"])) < 0.0005,
		"the blend settles on the night energy (%.4f)" % settled[&"energy"])

	_audit_items_are_lit(viewmodel)

	if _failures.is_empty():
		print("[test_viewmodel_lighting] PASS: sun/moon/ambient reach the hands and items; night is >=30% darker.")
		quit(0)
		return
	for failure in _failures:
		print("[test_viewmodel_lighting] FAIL: %s" % failure)


## Same Lambert+ambient term the renderer uses for a lit surface, so the test
## can prove a relative luminance drop without reading headless pixels.
func _illumination(state: Dictionary, normal: Vector3) -> float:
	var direction: Vector3 = state[&"direction"]
	var color: Color = state[&"color"]
	var ambient: Color = state[&"ambient_color"]
	var direct := color.get_luminance() * float(state[&"energy"]) * maxf(normal.dot(direction), 0.0)
	var bounce := ambient.get_luminance() * float(state[&"ambient_energy"])
	return (direct + bounce) * float(state[&"exposure"])


func _audit_items_are_lit(viewmodel: Node) -> void:
	var models: Dictionary = viewmodel.MODELS
	_check(models.size() >= 10, "the audit covers every viewmodel item (got %d)" % models.size())
	for item: StringName in models:
		var model := (models[item] as PackedScene).instantiate()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			# The phone display is a UI texture by design; its body must be lit.
			if mesh.name == &"phone_screen":
				continue
			if mesh.mesh == null:
				continue
			for surface in mesh.mesh.get_surface_count():
				var material: Material = mesh.get_active_material(surface)
				if material == null:
					material = mesh.mesh.surface_get_material(surface)
				if material is BaseMaterial3D:
					_check((material as BaseMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
						"%s surface %s is lit" % [item, mesh.name])
		model.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
