extends SceneTree
## Regression test for the employees' monitors (T-535, GDD-D5, A26-003).
##
## Every computer product an employee can sit at gets a display that, while the employee works,
## paints the dashboard of its tool level on the "Vidrio frontal" surface with a project progress
## bar. It never floats a billboard label above the screen and never renders a viewport, so the
## glass costs nothing per frame; hidden, the glass returns to its own material.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_laptop_display.gd

const OfficeLayout := preload("res://game/app/session/office_layout.gd")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const OfficeLaptopDisplay := preload("res://game/app/session/office_laptop_display.gd")
const Textures := preload("res://game/app/session/office_screen_textures.gd")

const TIERS: Array[int] = [0, 1, 2, 3, 4]
const BATCHER_OPT_OUT_GROUP := &"static_mesh_batcher_opt_out"
const EXIT_SUCCESS_CODE := 0
const EXIT_FAILURE_CODE := 1

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tier_textures := {}
	for product: StringName in OfficeLayout.COMPUTERS:
		var packed := SessionFlowScript.STATION_LAPTOPS.get(product) as PackedScene
		_check(packed != null, "%s has a station model" % product)
		if packed == null:
			continue
		var computer := packed.instantiate() as Node3D
		root.add_child(computer)
		await process_frame
		_check_product(product, computer, tier_textures)
		computer.free()
	_check(tier_textures.size() == Textures.level_of_tier(TIERS.back()) + 1 and tier_textures.size() == 4,
		"each tool level paints its own dashboard (%d distinct textures)" % tier_textures.size())
	if _failures.is_empty():
		print("PASS test_office_laptop_display")
		quit(EXIT_SUCCESS_CODE)
		return
	printerr("FAIL test_office_laptop_display: %d failure(s)" % _failures.size())
	for failure in _failures:
		printerr(" - ", failure)
	quit(EXIT_FAILURE_CODE)


func _check_product(product: StringName, computer: Node3D, tier_textures: Dictionary) -> void:
	var display := OfficeLaptopDisplay.attach(computer) as OfficeLaptopDisplay
	var screen := display.get_screen()
	_check(screen != null, "%s: the display finds the glass" % product)
	if screen == null:
		return
	_check(screen.is_in_group(BATCHER_OPT_OUT_GROUP), "%s: the looked-up glass stays out of the static batch" % product)
	_check(display.find_children("*", "Label3D", true, false).is_empty(), "%s: no billboard label is left" % product)
	_check(computer.find_children("*", "SubViewport", true, false).is_empty(), "%s: no viewport renders per frame" % product)
	_check(not display.visible and screen.get_surface_override_material(0) == null,
		"%s: an idle computer keeps its own glass" % product)
	for tier in TIERS:
		display.show_work(tier, 0.5)
		var material := screen.get_surface_override_material(0) as ShaderMaterial
		_check(material != null, "%s tier %d: the glass paints a shader material" % [product, tier])
		var texture := display.get_dashboard_texture()
		_check(texture != null, "%s tier %d: a dashboard texture is shown" % [product, tier])
		if material == null or texture == null:
			continue
		_check(is_equal_approx(float(material.get_shader_parameter(&"progress")), 0.5),
			"%s tier %d: the bar shows the project progress" % [product, tier])
		tier_textures[Textures.level_of_tier(tier)] = texture.get_image().get_data()
		if tier == 0:
			_check(texture == Textures.texture_for_level(0), "%s: the contingency tier shows the level I look" % product)
	display.show_work(4, 1.7)
	_check(is_equal_approx(display.get_progress(), 1.0), "%s: progress above 100 %% is clamped" % product)
	display.show_work(4, -2.0)
	_check(is_equal_approx(display.get_progress(), 0.0), "%s: negative progress is clamped" % product)
	var distinct := {}
	for level in 4:
		distinct[Textures.texture_for_level(level).get_image().get_data()] = true
	_check(distinct.size() == 4, "%s: the four levels have four different dashboards" % product)
	display.hide()
	_check(screen.get_surface_override_material(0) == null, "%s: hiding gives the glass its own material back" % product)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
