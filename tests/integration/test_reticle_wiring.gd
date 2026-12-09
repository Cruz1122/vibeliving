extends SceneTree
## Headless wiring test for the adaptive reticle (SECTION F): the real session flow must
## show it only in View.WORLD, focus it from the interaction raycast and hide it in the
## pause menu, the phone and the computer while the HUD stays visible.
## Run: godot --headless --path . -s res://tests/integration/test_reticle_wiring.gd

const MAIN := preload("res://game/app/app_root.tscn")

var _failures: int = 0
var _save_path: String = "user://reticle_wiring_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var ui: CanvasLayer = app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	var hud: Control = ui.get_node("Hud")
	var reticle: Control = hud.get_reticle()
	_check(not reticle.is_visible_in_tree(), "the title screen hides the reticle")
	_check(not hud.is_reticle_visible(), "the title view leaves the reticle flag off")

	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(hud.is_reticle_visible() and reticle.is_visible_in_tree(), "the world view shows the reticle")

	var expected: String = await _aim(app, &"computer")
	_check(reticle.is_focused(), "aiming at the computer focuses the reticle")
	_check(not reticle.is_label_visible(), "the focus ring hides the duplicate upper prompt")
	var prompt: Label = ui.get_node("InteractionPrompt")
	var flow: Node = app.get_node("SessionFlow")
	_check(prompt.visible and prompt.text == "%s · %s" % [flow.action_glyph(&"interact"), expected],
		"the lower prompt keeps the interaction key")

	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	_check(player.try_interact(), "the focused computer opens its screen")
	await process_frame
	var computer: Control = ui.get_node("ComputerScreen")
	_check(computer.visible and hud.visible, "the computer opens over a visible HUD")
	_check(not hud.is_reticle_visible() and not reticle.is_visible_in_tree(), "the computer hides the reticle even though the HUD stays visible")
	computer.computer_close_requested.emit()
	await process_frame
	_check(reticle.is_visible_in_tree(), "closing the computer shows the reticle again")

	_press_action(&"pause")
	await process_frame
	var pause: Control = ui.get_node("PauseMenu")
	_check(pause.visible and not reticle.is_visible_in_tree(), "the pause menu hides the reticle")
	pause.resume_requested.emit()
	await process_frame
	_check(reticle.is_visible_in_tree(), "resuming shows the reticle again")

	_press_action(&"open_phone")
	await process_frame
	var phone: Control = ui.get_node("Phone")
	_check(phone.visible and hud.visible, "the phone opens over a visible HUD")
	_check(not reticle.is_visible_in_tree(), "the phone hides the reticle even though the HUD stays visible")
	phone.request_close()
	await process_frame
	_check(reticle.is_visible_in_tree(), "closing the phone shows the reticle again")

	# Let the audio director release its one-shot playbacks before tearing the game down.
	_stop_audio(app)
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_reticle_wiring")
	quit(1 if _failures > 0 else 0)


## Positions the player in front of [param id] until the interaction ray hits it and
## returns the prompt text the reticle must show. It never triggers the interaction.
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
		_check(false, "the ray reaches %s" % id)
		return ""
	_check(false, "the world exposes interaction %s" % id)
	return ""


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _stop_audio(app: AppRoot) -> void:
	for player: Node in app.find_children("*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()
	for player: Node in app.find_children("*", "AudioStreamPlayer3D", true, false):
		(player as AudioStreamPlayer3D).stop()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_reticle_wiring: %s" % message)
