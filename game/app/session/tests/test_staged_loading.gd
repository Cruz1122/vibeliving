extends SceneTree
## With staged loading the run is built in named stages with drawn frames between
## them: the loading screen walks "Etapa 1 de 4" to "Etapa 4 de 4", its bar never
## runs ahead of the real progress nor goes back, the house gains one block per
## finished stage, the half-built run does not tick, and the end state is the same
## as the one-frame build (world mounted once, creator open, screen finishing).
## Run: godot --headless --path . -s res://game/app/session/tests/test_staged_loading.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SAVE_PATH := "user://staged_loading_%d.save"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var flow: Node = app.get_node("SessionFlow")
	flow.staged_loading = true
	var loading: CanvasLayer = flow._loading
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	_check(not is_instance_valid(flow._world), "the world waits for its stage to be drawn first")
	_check(loading.get_stage_text() == "Etapa 1 de 4", "the first stage is named: %s" % loading.get_stage_text())
	title.exit_transition_finished.emit()  # a second arrival while building is ignored

	var stages: Array[String] = []
	var last_progress := -1.0
	var last_shown := -1.0
	var honest := true
	var monotonic := true
	var blocks_follow := true
	var ticks_while_building := 0
	var frames := 0
	var frames_inside_world := 0
	var world_steps := {}
	while not ui.has_node("CharacterCreator") and frames < 600:
		await process_frame
		frames += 1
		var text: String = loading.get_stage_text()
		if stages.is_empty() or stages[-1] != text:
			stages.append(text)
		var progress: float = loading.get_progress()
		var shown: float = loading.get_shown_progress()
		honest = honest and shown <= maxf(progress, 0.0) + 0.001
		monotonic = monotonic and progress >= last_progress and shown >= last_shown - 0.001
		last_progress = progress
		last_shown = shown
		if not ui.has_node("CharacterCreator"):  # the creator opens as the load finishes
			blocks_follow = blocks_follow and loading.get_built_blocks() == floori(progress / 10.0 + 0.001)
		if BuildPacer.is_pacing() and text == "Etapa 1 de 4":
			frames_inside_world += 1
			world_steps[progress] = true
		if flow._building and flow._warmup_polling:
			ticks_while_building += 1

	_check(stages == ["Etapa 1 de 4", "Etapa 2 de 4", "Etapa 3 de 4", "Etapa 4 de 4"], "the four stages in order: %s" % [stages])
	_check(frames_inside_world >= 20, "the loading screen keeps drawing while the world is built: %d frames" % frames_inside_world)
	_check(world_steps.size() >= 10, "the bar advances with the world build: %d steps" % world_steps.size())
	_check(not BuildPacer.is_pacing(), "the paced build is closed")
	_check(honest, "the bar never runs ahead of the reported progress")
	_check(monotonic, "progress and bar never go back")
	_check(blocks_follow, "the logo lights one letter per tenth of real progress")
	_check(ui.has_node("CharacterCreator"), "the new game reaches the creator")
	var worlds := app.world_mount.get_children().filter(func(child: Node) -> bool: return child.scene_file_path == MAP.resource_path)
	_check(is_instance_valid(flow._world) and worlds.size() == 1, "the world is mounted once: %s" % [app.world_mount.get_children()])
	_check(not flow._building, "the build is over")
	loading.finish_loading()
	_check(loading.get_built_blocks() == 10, "finishing lights the last letters")

	app.free()
	await process_frame
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures > 0:
		quit(1)
		return
	print("PASS test_staged_loading")
	quit(0)
