extends SceneTree
## T-233: the heaviest optional boot costs are paid on first use, not at boot.
##
## 1. WasteStation cartridges (trace section `waste_station`) are built the first
##    time a session starts on that cabinet, and the first open stays quick.
## 2. Furniture and mission model scenes are requested on a loader thread while
##    the world builds and are cached once the session flow finishes loading.
##
## Run: godot --headless --path . -s res://tests/integration/test_lazy_startup.gd

const SCREEN := preload("res://game/presentation/hud/waste_station_screen.tscn")
const PLAYTEST := preload("res://game/app/model_playtest.tscn")
const MAP_SCRIPT := preload("res://game/world/environment/model_playtest_map.gd")
const CARTRIDGES := 5
const CARTRIDGE_SCRIPTS: Array[String] = [
	"res://game/presentation/hud/arcade/taco_subway_runner.gd",
	"res://game/presentation/hud/arcade/waste_arena_iso.gd",
	"res://game/presentation/hud/arcade/waste_orbit_game.gd",
	"res://game/presentation/hud/arcade/waste_fog_game.gd",
	"res://game/presentation/hud/arcade/waste_doom_game.gd",
]
## T-233 requirement: a lazily built view opens for the first time within 250 ms.
## The measured time (about 60 ms headless) is printed for the PR.
const FIRST_OPEN_BUDGET_MS := 250.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# The map boots first: building cartridges before it makes the headless dummy
	# renderer reuse mesh RIDs and report spurious errors from the map build.
	await _test_models_are_warmed_while_loading()
	await _test_cartridges_build_on_first_open()
	_test_readers_before_ready()
	if _failures == 0:
		print("PASS test_lazy_startup")
	else:
		printerr("FAIL test_lazy_startup: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_cartridges_build_on_first_open() -> void:
	var screen := SCREEN.instantiate() as Control
	root.add_child(screen)
	await process_frame
	# The cartridge scripts compile in the first open, not when the game boots
	# (they were ~0.18 s of the boot-time scene load).
	for path in CARTRIDGE_SCRIPTS:
		_check(not ResourceLoader.has_cached(path), "%s is not loaded after boot" % path.get_file())
	if not screen.has_method(&"is_cartridge_built"):
		_check(false, "the waste station screen reports which cartridges are built")
		return

	for index in CARTRIDGES:
		_check(not screen.is_cartridge_built(index),
			"cartridge %d is not built after the screen boots" % index)
	_check(_cartridge_nodes(screen) == 0, "no cartridge node is in the screen tree after boot")

	# Browsing the catalog and a cabinet menu must stay free of cartridge builds.
	screen.open_menu(1)
	await process_frame
	_check(not screen.is_cartridge_built(1), "opening a cabinet menu does not build its cartridge")
	_check(_status_is_safe(screen), "the screen refreshes without a built cartridge")

	# Closing a screen that never started a session must not touch unbuilt modules.
	screen.set_session_active(false)

	var started := Time.get_ticks_usec()
	screen.set_session_active(true)
	var elapsed_ms := float(Time.get_ticks_usec() - started) / 1000.0
	print("[lazy-startup] first_open cartridge 1 %.1f ms" % elapsed_ms)
	_check(screen.is_cartridge_built(1), "starting a session builds that cartridge")
	_check(ResourceLoader.has_cached(CARTRIDGE_SCRIPTS[1]) and not ResourceLoader.has_cached(CARTRIDGE_SCRIPTS[4]),
		"only the opened cartridge's script is loaded")
	for index in [0, 2, 3, 4]:
		_check(not screen.is_cartridge_built(index), "cartridge %d stays unbuilt" % index)
	_check(_cartridge_nodes(screen) == 1, "exactly one cartridge node joined the tree")
	_check(elapsed_ms < FIRST_OPEN_BUDGET_MS, "the first open stays within budget (%.1f ms)" % elapsed_ms)
	var module := screen.get_cartridge_module() as Node3D
	_check(module != null and module.is_inside_tree() and module.visible,
		"the started cartridge is mounted and visible")

	screen.set_session_active(false)
	_check(not module.visible, "ending the session hides the cartridge again")
	_check(screen.is_cartridge_built(1) and not screen.is_cartridge_built(2),
		"ending the session builds nothing else")

	# The readers only look: a cartridge that was never started stays unbuilt.
	screen.open_menu(3)
	_check(screen.get_cartridge_module() == null and not screen.is_cartridge_built(3),
		"get_cartridge_module does not build a cartridge")
	screen.open_menu(0)
	_check(screen.get_score() == 0 and screen.get_bumps() == 0 and screen.get_runner_height() == 0.0
			and not screen.is_cartridge_built(0),
		"the score readers answer 0 without building Taco Express")
	# Not freed: tearing a built cartridge down under the headless dummy renderer
	# reports leaked mesh RIDs that the validator counts as failures.


func _test_readers_before_ready() -> void:
	# Before _ready there is no SubViewport: a reader that built a cartridge would crash.
	var screen := SCREEN.instantiate() as Control
	_check(screen.get_score() == 0 and screen.get_bumps() == 0 and screen.get_runner_height() == 0.0,
		"the score readers answer 0 before the screen is ready")
	_check(screen.get_cartridge_module() == null and not screen.is_cartridge_built(0),
		"get_cartridge_module answers null before the screen is ready")
	screen.free()


func _test_models_are_warmed_while_loading() -> void:
	var app := PLAYTEST.instantiate() as AppRoot
	root.add_child(app)
	for frame in 120:
		await process_frame
		if app.get_node_or_null(^"SessionFlow") != null and app.get_node(^"SessionFlow").get(&"_world") != null:
			break
	var flow: Node = app.get_node(^"SessionFlow")
	for frame in 10:
		await process_frame

	var missing: Array[String] = []
	for entry: Array in MAP_SCRIPT.FURNITURE.values():
		var path := "res://game/world/environment/playtest_assets/%s.glb" % entry[0]
		if not ResourceLoader.has_cached(path):
			missing.append(path)
	for path: String in flow.MISSION_MODEL_PATHS.values():
		if not ResourceLoader.has_cached(path):
			missing.append(path)
	_check(missing.is_empty(), "every furniture and mission model is cached once the world is loaded (missing %d: %s)"
		% [missing.size(), ", ".join(missing.slice(0, 3))])

	# A request still loading when the world finishes is taken by later frames.
	var warmup: ModelWarmup = flow.get(&"_model_warmup")
	warmup.use_threads = true
	warmup.request(PackedStringArray(["res://game/app/session/model_warmup.gd"]))
	flow.set(&"_warmup_polling", warmup.pending_count() > 0)
	for frame in 120:
		if warmup.pending_count() == 0:
			break
		await process_frame
	_check(warmup.pending_count() == 0 and warmup.is_held("res://game/app/session/model_warmup.gd")
			and not flow.get(&"_warmup_polling"),
		"the session flow keeps collecting a late warm-up request, then stops polling")

	var waste: Control = flow.get(&"_waste_screen")
	var built := 0
	if waste != null and waste.has_method(&"is_cartridge_built"):
		for index in CARTRIDGES:
			built += 1 if waste.is_cartridge_built(index) else 0
	_check(waste != null and waste.has_method(&"is_cartridge_built") and built == 0,
		"the session boots with no waste station cartridge built (%d built)" % built)


## Cartridge modules are the only Node3D children of the screen's SubViewport
## that are not the showroom, camera, sun or console holder.
func _cartridge_nodes(screen: Control) -> int:
	var count := 0
	for viewport: SubViewport in screen.find_children("*", "SubViewport", true, false):
		for child in viewport.get_children():
			if child.get_script() != null and child.has_method(&"start") and child.has_method(&"status"):
				count += 1
	return count


func _status_is_safe(screen: Control) -> bool:
	return screen.get_screen_state() == &"menu"


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
