extends SceneTree
## Real-play check of the office door purchase prompt: aim at the Startup door with the
## interaction ray, buy through the player's interact path, and read what the HUD shows
## while focus stays on the door, after looking away and back, and after save + Continue.

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const OPEN_PROMPT := "Abrir o cerrar puerta"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_path := "user://office_door_price_%d.save" % OS.get_process_id()
	var app := _start(save_path, false)
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	var fee: int = flow.progression.get_promotion_fee(&"startup")

	var aim: Array = await _aim(flow)
	_check(not aim.is_empty(), "the ray reaches the Startup door")
	if aim.is_empty():
		_finish(save_path)
		return
	await _settle()
	_check(flow._prompt.text.ends_with("Comprar Startup"), "locked door prompt: %s" % flow._prompt.text)
	_check(_money_icon(flow) and _price_label(flow) == CurrencyFormat.format(fee), "locked door prompt shows the money icon and amount")
	_check(_door_target(flow).prompt_price == fee, "the interactable exposes the price as data")

	flow.economy.credit(120000, &"office_door_price_test")
	_check(flow._player.try_interact(), "interact buys the office")
	_check(flow.progression.has_reached(&"startup"), "Startup was bought")
	await physics_frame
	await _settle()
	# Focus may never leave the door: the prompt must not keep the purchase text.
	_check(not flow._prompt.text.contains("Comprar"), "prompt right after buying: %s" % flow._prompt.text)
	_check(not _money_icon(flow), "no money icon right after buying")
	for i in 60:
		await physics_frame
	await _settle()
	_check(not flow._prompt.text.contains("Comprar"), "prompt once the door settled: %s" % flow._prompt.text)
	_check(not flow.hud.get_reticle().get_prompt_text().contains("Comprar"), "reticle text after buying")

	# Look away, then back at the door.
	var head: Node3D = flow._player.get_node("Head")
	head.rotation.x = 1.2
	for i in 3:
		await physics_frame
	await process_frame
	_check(not flow._prompt.visible, "looking away hides the prompt")
	aim = await _aim(flow)
	_check(not aim.is_empty() and aim[0] == OPEN_PROMPT, "re-aimed prompt is the open/close one: %s" % [aim])
	await _settle()
	_check(not flow._prompt.text.contains("Comprar") and not _money_icon(flow), "re-aimed HUD prompt: %s" % flow._prompt.text)

	_check(flow.session.save_service.save_now() == OK, "save after buying")
	app.queue_free()
	await process_frame
	await process_frame
	app = _start(save_path, true)
	await process_frame
	flow = app.get_node(^"SessionFlow")
	_check(flow.progression.has_reached(&"startup"), "the purchase survives save + Continue")
	_check(_door_target(flow).prompt_text == OPEN_PROMPT and _door_target(flow).prompt_price == 0, "loaded door is unlocked")
	aim = await _aim(flow)
	_check(not aim.is_empty() and aim[0] == OPEN_PROMPT, "loaded run prompt: %s" % [aim])
	_finish(save_path)


func _start(save_path: String, resume: bool) -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = save_path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	if resume:
		title.continue_requested.emit()
		title.exit_transition_finished.emit()
		return app
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	return app


func _door_target(flow: Node) -> WorldInteractable:
	return flow._world.office_entrance(&"startup")._targets[0]


## Puts the player in front of the Startup door and aims the real interaction ray at its
## leaf. Returns [prompt shown by the fps controller] or [] when the ray misses.
func _aim(flow: Node) -> Array:
	var target := _door_target(flow)
	var point: Vector3 = target.get_parent().get_child(0).global_position
	var player: CharacterBody3D = flow._player
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	for direction: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
		player.global_position = Vector3(point.x, point.y - 1.5, point.z) + direction * 1.8
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		for i in 4:
			await physics_frame
		await process_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.get_parent() == target.get_parent():
			return [hit.get_prompt_text()]
	return []


## The prompt widget rebuilds in its own _process, which runs after process_frame.
func _settle() -> void:
	await process_frame
	await process_frame


func _money_icon(flow: Node) -> bool:
	var line: Control = flow._prompt.get_key_line()
	return line != null and line.find_child("MoneyIcon", true, false) != null


func _price_label(flow: Node) -> String:
	var line: Control = flow._prompt.get_key_line()
	var label: Label = line.find_child("Price", true, false) if line != null else null
	return label.text if label != null else ""


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)


func _finish(save_path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures == 0:
		print("PASS test_office_door_price")
	quit(1 if _failures > 0 else 0)
