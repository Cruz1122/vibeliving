extends SceneTree
## Furniture and input feedback in the real session (T-313: A04-004, A04-014, A21-002).
##
## - Placed furniture that holding E stores says "Mantén E · Guardar"; the bed is never
##   stored by holding (UX-D8), the work computer is (a tap still opens it).
## - Releasing F before the assign hold on an office desk performs use_item.
## - A red placement preview names its reason and a rejected click plays the reject cue.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_furniture_prompts.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0
var _flow: Node
var _player: FpsController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = "user://furniture_prompts_%d.save" % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_flow = app.get_node(^"SessionFlow")
	_player = _flow._player as FpsController
	_player.set_physics_process(false)
	await _check_hold_to_store()
	_check_assign_tap_uses_item()
	await _check_placement_reason()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(app.save_path))
	if _failures == 0:
		print("PASS test_furniture_prompts")
	else:
		printerr("FAIL test_furniture_prompts: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_hold_to_store() -> void:
	var chair := _starter(&"silla")
	var bed := _starter(&"cama_individual")
	var laptop := _starter(&"computer_basic_laptop")
	_check(chair != null and bed != null and laptop != null, "the house starts with a chair, a bed and a laptop")
	if chair == null or bed == null or laptop == null:
		return
	_check(_holds(chair), "the chair can be stored by holding E")
	_check(not _holds(bed), "the bed is never stored by holding E")
	_check(_holds(laptop), "the work computer is stored by holding E, so the desk can be cleared")
	await _focus(chair)
	_check(_flow._prompt.text.contains("Mantén") and _flow._prompt.text.contains("Guardar"),
		"the chair prompt shows the hold gesture and its effect (got '%s')" % _flow._prompt.text)
	var poster := _starter(&"decoracion_poster_token")
	_check(poster != null, "the house starts with the token-guard poster")
	if poster != null:
		_check(_holds(poster), "the poster can be stored by holding E")
		for target: WorldInteractable in poster.find_children("*", "WorldInteractable", true, false):
			_check(not target.prompt_text.is_empty(), "the poster's target has its own prompt (A04-013)")
		await _focus(poster)
		_check(_flow._prompt.text == _flow.FurnitureFeedback.store_hint(_flow.action_glyph(&"interact")),
			"the poster prompt shows only the hold gesture (got '%s')" % _flow._prompt.text)
	await _focus(bed)
	_check(not _flow._prompt.text.contains("Guardar"),
		"the bed prompt offers no storing (got '%s')" % _flow._prompt.text)


## Releasing F on a desk before the assign hold ends replays it as use_item: with a pouf in
## hand, that starts placing the pouf.
func _check_assign_tap_uses_item() -> void:
	_flow._inventory.grant(&"pouf")
	_flow._assign_quick_item(0, &"pouf")
	_flow.hud.set_selected_quick_slot(_flow.hud.get_quick_slot_ids()[0])
	_flow._office_hold_unit = 1
	_flow._office_hold_time = 0.1
	var release := InputEventAction.new()
	release.action = &"assign"
	release.pressed = false
	_flow._input(release)
	_check(_flow._office_hold_unit == 0, "a short F tap cancels the assign hold")
	_check(_flow._is_furnishing(), "a short F tap on a desk uses the item in hand")


func _check_placement_reason() -> void:
	if not _flow._is_furnishing():
		_flow._start_furnishing(&"pouf")
	var waited := 0.0
	while _flow._viewmodel.is_equipping() and waited < 3.0:
		await process_frame
		waited += 1.0 / 60.0
	# Straight up at the ceiling: no floor to stand the pouf on.
	_player._head.rotation.x = PI * 0.45
	await physics_frame
	await physics_frame
	_flow._process(0.0)
	_check(_flow._furniture_hint.text.begins_with("Suelo"),
		"a red preview names its reason (got '%s')" % _flow._furniture_hint.text)
	_flow._furniture_placement.request_confirmation()
	await physics_frame
	await physics_frame
	_check(_flow._audio.get_last_cue() == &"ui_error", "a rejected click plays the reject cue (got %s)" % _flow._audio.get_last_cue())
	_flow._cancel_furnishing()


func _starter(product: StringName) -> Node3D:
	for unit: int in _flow._placed_furniture:
		if _flow._inventory.item_product(unit) == product:
			return _flow._placed_furniture[unit] as Node3D
	return null


func _holds(model: Node3D) -> bool:
	for target: WorldInteractable in model.find_children("*", "WorldInteractable", true, false):
		if target.has_meta(&"hold_seconds"):
			return true
	return false


## Aims the real interaction ray at the model's first interaction target.
func _focus(model: Node3D) -> void:
	var targets := model.find_children("*", "WorldInteractable", true, false)
	if targets.is_empty():
		_check(false, "%s has an interaction target" % model.name)
		return
	var point: Vector3 = (targets[0] as Node3D).global_position
	var direction := point - _player.global_position
	_player.global_position = point + Vector3(direction.x, 0.0, direction.z).normalized() * -1.2 \
		- Vector3.UP * (point.y - _player.global_position.y)
	var look := _player._head.global_position.direction_to(point)
	_player.global_rotation.y = atan2(-look.x, -look.z)
	_player._head.rotation.x = asin(look.y)
	await physics_frame
	await physics_frame
	_player._update_focus()
	_flow._process(0.0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
