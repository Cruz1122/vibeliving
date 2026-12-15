extends SceneTree
## The laptop RGB driver animates only while a camera can see its laptop (T-222: A21-018).
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_laptop_rgb_driver.gd

const LaptopRgb := preload("res://game/world/visuals/laptop_rgb.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	holder.add_child(mesh)
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission = Color("2dff55")
	var animated: Array[Material] = [material]
	LaptopRgb.attach_driver(holder, animated)
	await process_frame
	var driver: Node = holder.get_child(holder.get_child_count() - 1)
	var notifier := driver.get_node_or_null(^"SeenNotifier") as VisibleOnScreenNotifier3D
	_check(notifier != null, "the driver watches whether its laptop is on screen")
	if notifier == null:
		_finish()
		return
	_check(notifier.aabb.size.x > 0.0 and notifier.aabb.encloses(AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)), "the watched box covers the laptop mesh")
	_check(not driver.is_processing(), "a laptop nobody has seen yet does not animate")
	var before := material.emission
	await process_frame
	_check(material.emission == before, "an unseen laptop keeps its colour")
	notifier.screen_entered.emit()
	_check(driver.is_processing(), "a laptop on screen animates")
	await process_frame
	await process_frame
	_check(material.emission != before, "an animated laptop changes colour")
	notifier.screen_exited.emit()
	_check(not driver.is_processing(), "a laptop that leaves the screen stops animating")
	var frozen := material.emission
	await process_frame
	_check(material.emission == frozen, "the colour stays when the laptop is off screen")
	_finish()


func _finish() -> void:
	if _failures == 0:
		print("PASS test_laptop_rgb_driver")
	else:
		printerr("FAIL test_laptop_rgb_driver: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
