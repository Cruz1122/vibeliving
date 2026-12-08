extends SceneTree
## Captures the SECTION F evidence screenshots from the real game: neutral reticle in
## the world, focused on the computer, and hidden while the phone is open.
## Needs a real rendering driver (no --headless).
## Run:
##   godot --path . --resolution 1280x720 \
##     -s res://tests/integration/capture_reticle.gd \
##     -- --out-dir=/tmp/opencode/vibeliving-immersion

const MAIN := preload("res://game/app/app_root.tscn")
const DEFAULT_OUT := "/tmp/opencode/vibeliving-immersion"

var _out_dir: String = DEFAULT_OUT
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out-dir="):
			_out_dir = argument.trim_prefix("--out-dir=")
	var error := DirAccess.make_dir_recursive_absolute(_out_dir)
	if error != OK and error != ERR_ALREADY_EXISTS:
		printerr("capture_reticle: cannot create %s (error %d)" % [_out_dir, error])
		quit(1)
		return
	root.size = Vector2i(1280, 720)
	var app := MAIN.instantiate() as AppRoot
	app.save_path = "user://reticle_capture_%d.save" % OS.get_process_id()
	root.add_child(app)
	var ui: CanvasLayer = app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	await process_frame

	var hud: Control = ui.get_node("Hud")
	var reticle: Control = hud.get_reticle()
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	var head: Node3D = player.get_node("Head")
	# Look up and away from every interactable: the ray hits no WorldInteractable.
	head.rotation.x = 1.2
	await physics_frame
	await physics_frame
	_require(not reticle.is_focused(), "the neutral shot has nothing focused")
	await _snap("01-reticle-neutral.png")

	var expected: String = await _aim(app, &"computer")
	_require(reticle.is_focused() and reticle.get_prompt_text() == expected, "the focused shot shows the computer prompt")
	await _snap("02-reticle-focused.png")

	_press_action(&"open_phone")
	await process_frame
	_require((ui.get_node("Phone") as Control).visible and not reticle.is_visible_in_tree(), "the phone hides the reticle")
	await _snap("03-reticle-phone-hidden.png")

	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = app.save_path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("PASS capture_reticle: %s" % _out_dir)
	quit(1 if _failures > 0 else 0)


func _aim(app: AppRoot, id: StringName) -> String:
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point: Vector3 = target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		var head: Node3D = player.get_node("Head")
		var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
		for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
			player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
			player.velocity = Vector3.ZERO
			player.rotation.y = 0.0
			head.look_at(point)
			await physics_frame
			await physics_frame
			var hit := WorldInteractable.find_for_collider(ray.get_collider())
			if hit != null and hit.interactable_id == id:
				return hit.get_prompt_text()
		_require(false, "the ray reaches %s" % id)
		return ""
	_require(false, "the world exposes interaction %s" % id)
	return ""


func _snap(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out_dir.path_join(file_name)
	var error := image.save_png(path)
	if error != OK:
		_require(false, "save %s (error %d)" % [path, error])


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _require(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL capture_reticle: %s" % message)
