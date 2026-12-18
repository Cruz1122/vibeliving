extends SceneTree
## The boot scene plays the 3D opening while it loads its target on a thread, then
## switches the tree to that target (so reload_current_scene keeps reloading the
## game, not the boot). The intro always plays out (or is skipped); the logo idles
## for as long as the load still needs; there is no progress bar.
##
## Run with:
##   godot --headless --path . -s res://game/app/tests/test_boot.gd

const BOOT: PackedScene = preload("res://game/app/boot.tscn")
const TARGET_PATH := "user://test_boot_target.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_defaults()
	await _test_waits_for_the_show_then_switches()
	await _test_idles_while_loading()
	await _test_thread_load_holds_the_close()
	await _test_key_skips()
	await _test_reduce_motion()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TARGET_PATH))
	if _failures.is_empty():
		print("PASS test_boot")
		quit(0)
	else:
		for failure in _failures:
			print("FAIL: " + failure)
		quit(1)


func _test_defaults() -> void:
	var boot := BOOT.instantiate()
	_check(boot.target_scene == "res://game/app/main.tscn", "the boot loads the game composition root")
	_check(boot.find_children("*", "ProgressBar", true, false).is_empty(), "there is no progress bar")
	boot.free()


func _test_waits_for_the_show_then_switches() -> void:
	_save_target()
	var boot := BOOT.instantiate()
	boot.target_scene = TARGET_PATH
	var emitted: Array[PackedScene] = []
	boot.finished.connect(func(scene: PackedScene) -> void: emitted.append(scene))
	root.add_child(boot)
	current_scene = boot
	var intro: Control = boot.get_node("%Intro")
	_check(intro._letters.size() == 10, "the name has its ten 3D letters (got %d)" % intro._letters.size())
	_check(intro._tiles.size() == 4, "the four characters are on stage")
	_check(intro.find_children("*", "Camera3D", true, false).size() == 1, "the intro is a 3D scene with its own camera")
	for _frame in 20:
		await process_frame
	_check(boot.is_loaded(), "the small target is loaded early")
	_check(not intro.is_settled() and emitted.is_empty(), "the show is not cut short by a fast load")
	_check(not intro._voices.is_empty() and intro._voices[0].bus == &"SFX", "the show has its sounds, on the effects bus")
	intro.skip()
	_check(intro._voices.is_empty(), "skip cuts the sounds")
	_check(intro.is_settled(), "skip jumps to the idle pose")
	var waited := 0
	while emitted.is_empty() and waited < 300:
		await process_frame
		waited += 1
	_check(emitted.size() == 1 and emitted[0] != null and emitted[0].resource_path == TARGET_PATH,
		"the boot reports the loaded target once")
	for _frame in 3:
		await process_frame
	_check(current_scene != null and current_scene.name == "BootTarget",
		"the tree switched to the target (current scene: %s)" % (current_scene.name if current_scene else "none"))
	_check(not is_instance_valid(boot), "the boot scene is freed after the switch")
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame


## With nothing loaded yet the logo keeps idling (shine, bob) instead of leaving.
func _test_idles_while_loading() -> void:
	var boot := BOOT.instantiate()
	boot.target_scene = ""
	root.add_child(boot)
	var intro: Control = boot.get_node("%Intro")
	intro.skip()
	var glows: Array[float] = []
	for _frame in 120:
		await process_frame
		glows.append(intro._letter_materials[4].emission_energy_multiplier)
	_check(intro.is_settled() and not intro.is_leaving(), "the logo idles while the game still loads")
	_check(glows.max() > glows.min() + 0.2, "the idle shine sweeps across the name")
	boot.free()


## On a thread the target arrives the same, and closing the window waits for it: the tree
## must not be torn down under the loader.
func _test_thread_load_holds_the_close() -> void:
	var boot := BOOT.instantiate()
	_check(not boot.use_thread, "the dummy renderer loads on the main thread")
	boot.target_scene = TARGET_PATH
	boot.use_thread = true
	boot.auto_switch = false
	_save_target()
	root.add_child(boot)
	_check(not auto_accept_quit, "a close during the load waits for the loader")
	var waited := 0
	while not boot.is_loaded() and waited < 300:
		await process_frame
		waited += 1
	_check(boot.is_loaded(), "the thread loads the target")
	_check(auto_accept_quit, "once loaded, closing the window quits at once")
	boot.free()


func _test_key_skips() -> void:
	var boot := BOOT.instantiate()
	boot.target_scene = ""
	root.add_child(boot)
	var intro: Control = boot.get_node("%Intro")
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await process_frame
	_check(intro.is_settled(), "a key skips the show to the idle pose")
	boot.free()


func _test_reduce_motion() -> void:
	var boot := BOOT.instantiate()
	boot.target_scene = ""
	boot.reduce_motion = true
	root.add_child(boot)
	var intro: Control = boot.get_node("%Intro")
	_check(intro.reduce_motion and intro.is_settled(), "reduced motion goes straight to the still logo")
	_check(intro._voices.is_empty(), "with no show there are no sounds")
	var glows: Array[float] = []
	for _frame in 90:
		await process_frame
		glows.append(intro._letter_materials[4].emission_energy_multiplier)
	_check(is_equal_approx(glows.max(), glows.min()), "reduced motion plays no shine")
	boot.free()


func _save_target() -> void:
	var target := Node.new()
	target.name = "BootTarget"
	var packed := PackedScene.new()
	packed.pack(target)
	target.free()
	_check(ResourceSaver.save(packed, TARGET_PATH) == OK, "the test target scene is saved")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
