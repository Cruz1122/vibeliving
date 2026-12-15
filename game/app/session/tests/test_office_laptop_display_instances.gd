extends SceneTree
## Two OfficeLaptopDisplay instances show their own progress bar: the bar is a per-instance
## shader parameter, so one computer's progress must never leak into another's (T-535 review).
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_laptop_display_instances.gd

const OfficeLayout := preload("res://game/app/session/office_layout.gd")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const OfficeLaptopDisplay := preload("res://game/app/session/office_laptop_display.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var product: StringName = OfficeLayout.COMPUTERS[0]
	var packed := SessionFlowScript.STATION_LAPTOPS.get(product) as PackedScene
	_check(packed != null, "%s has a station model" % product)
	if packed == null:
		_finish()
		return
	var first_computer := packed.instantiate() as Node3D
	var second_computer := packed.instantiate() as Node3D
	root.add_child(first_computer)
	root.add_child(second_computer)
	await process_frame
	var first := OfficeLaptopDisplay.attach(first_computer) as OfficeLaptopDisplay
	var second := OfficeLaptopDisplay.attach(second_computer) as OfficeLaptopDisplay
	first.show_work(2, 0.25)
	second.show_work(2, 0.75)
	var first_material := first.get_screen().get_surface_override_material(0) as ShaderMaterial
	var second_material := second.get_screen().get_surface_override_material(0) as ShaderMaterial
	_check(first_material != null and second_material != null, "both glasses paint a shader material")
	if first_material != null and second_material != null:
		_check(first_material != second_material, "each display owns its own material")
		_check(is_equal_approx(float(first_material.get_shader_parameter(&"progress")), 0.25), "the first bar shows 25 %")
		_check(is_equal_approx(float(second_material.get_shader_parameter(&"progress")), 0.75), "the second bar shows 75 %")
	_check(is_equal_approx(first.get_progress(), 0.25) and is_equal_approx(second.get_progress(), 0.75),
		"each display reports its own progress")
	# Moving one bar leaves the other untouched.
	second.show_work(2, 1.0)
	_check(is_equal_approx(first.get_progress(), 0.25), "updating the second display does not move the first bar")
	if first_material != null:
		_check(is_equal_approx(float(first_material.get_shader_parameter(&"progress")), 0.25),
			"the first material keeps 25 % after the second display changes")
	first_computer.free()
	second_computer.free()
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("PASS test_office_laptop_display_instances")
		quit(0)
		return
	printerr("FAIL test_office_laptop_display_instances: %d failure(s)" % _failures.size())
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
