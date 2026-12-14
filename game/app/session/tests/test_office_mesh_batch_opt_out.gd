extends SceneTree
## Regression test for office meshes retained by name after furniture batching.

const LAPTOP_SCENE: PackedScene = preload("res://game/world/environment/playtest_assets/laptop.glb")
const OfficeLaptopDisplay := preload("res://game/app/session/office_laptop_display.gd")
const OfficeWorker := preload("res://game/app/session/office_worker.gd")
const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const StaticMeshBatcher := preload("res://game/world/performance/static_mesh_batcher.gd")
const BATCHER_OPT_OUT_GROUP := &"static_mesh_batcher_opt_out"
const ModelPlaytestMap := preload("res://game/world/environment/model_playtest_map.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var laptop := LAPTOP_SCENE.instantiate() as Node3D
	root.add_child(laptop)
	await process_frame
	var screen := laptop.find_child("Vidrio frontal*", true, false) as MeshInstance3D
	OfficeLaptopDisplay.attach(laptop)
	var office := Node3D.new()
	root.add_child(office)
	var desk := Node3D.new()
	var chair := Node3D.new()
	office.add_child(desk)
	office.add_child(chair)
	var marker := Node3D.new()
	marker.set_meta(&"employee", &"employee_0")
	office.add_child(marker)
	var worker := OfficeWorker.new()
	marker.add_child(worker)
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	worker.setup(office, desk, chair, laptop, &"startup_f0_front",
		Avatar.normalize({"sex": "male"}), ImageTexture.create_from_image(image))
	var keyboard := worker.get("_keyboard") as MeshInstance3D
	_check(screen != null and screen.is_in_group(BATCHER_OPT_OUT_GROUP),
		"the laptop display marks its looked-up screen as a batch opt-out")
	_check(keyboard != null and keyboard.is_in_group(BATCHER_OPT_OUT_GROUP),
		"the office worker marks its looked-up keyboard as a batch opt-out")

	var stats: Dictionary = StaticMeshBatcher.batch(laptop, {"cell_size": 0.0})
	_check(int(stats.get(StaticMeshBatcher.STAT_MERGED_MESHES, 0)) > 0,
		"other laptop meshes still batch")
	await process_frame
	_check(is_instance_valid(screen) and laptop.find_child("Vidrio frontal*", true, false) == screen,
		"the looked-up screen remains available after batching")
	_check(is_instance_valid(keyboard) and laptop.find_child("Teclado*", true, false) == keyboard,
		"the looked-up keyboard remains available after batching")
	laptop.free()

	# Real office order: the furniture batch runs a frame after the computer is mounted, and
	# the display and keyboard are looked up only when an employee starts working.
	var placed := LAPTOP_SCENE.instantiate() as Node3D
	root.add_child(placed)
	StaticMeshBatcher.opt_out_named(placed, ModelPlaytestMap.COMPUTER_LOOKED_UP_MESHES)
	StaticMeshBatcher.batch(placed, {"cell_size": 0.0})
	await process_frame
	_check(placed.find_child("Vidrio frontal*", true, false) != null,
		"a screen opted out at mount survives a batch that runs before the display attaches")
	_check(placed.find_child("Teclado*", true, false) != null,
		"a keyboard opted out at mount survives a batch that runs before the worker sits")
	var late_display := OfficeLaptopDisplay.attach(placed)
	_check(late_display.get("_label") != null, "a display attached after the batch still finds its screen")
	placed.free()
	if _failures.is_empty():
		print("[test_office_mesh_batch_opt_out] PASS: office display and keyboard survive batching.")
		quit(0)
		return
	for failure in _failures:
		printerr("[test_office_mesh_batch_opt_out] FAIL: ", failure)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
