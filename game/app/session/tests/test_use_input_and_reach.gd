extends SceneTree
## Review fixes for the first-person input stack (P38: T-320, T-321, T-225).
##
## - The assign hold and its prompt follow the controller's reach-limited target, not the
##   last cast of the 8 m meeting probe left on the disabled interaction ray.
## - "Alternar en vez de mantener" latches the use only while the viewmodel really holds a
##   pose (Speedmin, vaper); any other item is a plain tap.
## - A view change resets the use latch and the press edge detector.
## - Framing the TV camera clears the head's view smoothing offset first.
##
## Run: godot --headless --path . -s res://game/app/session/tests/test_use_input_and_reach.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const DESK_UNIT := 777
## Far above the playtest map so only the fixtures below can be hit by the interaction ray.
const STAGE_ORIGIN := Vector3(0.0, 300.0, 0.0)

var _failures := 0
var _flow: Node
var _player: FpsController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://use_input_reach_%d.save" % OS.get_process_id()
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
	await _check_desk_reach()
	await _check_toggle_use()
	await _check_view_change_resets_latch()
	_check_tv_framing_clears_view_offset()
	_flow._preferences.write(&"hold_toggle", false)
	app.free()
	await process_frame
	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = "user://use_input_reach_%d.save" % OS.get_process_id() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if _failures == 0:
		print("PASS test_use_input_and_reach")
	else:
		printerr("FAIL test_use_input_and_reach: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


## An office desk beyond the 2.5 m reach never starts the assign hold, even when the last
## cast of the 8 m probe ended on it (three blockers use up the re-casts).
func _check_desk_reach() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	_player.reset_pose(Transform3D(Basis.IDENTITY, STAGE_ORIGIN))
	_player._head.rotation.x = 0.0
	var eye_y := STAGE_ORIGIN.y + _player._head.position.y
	for index in 3:
		_body(stage, "Blocker%d" % index, Vector3(0.0, eye_y, -1.0 - index * 0.5))
	var desk := _desk(stage, Vector3(0.0, eye_y, -6.0))
	await physics_frame
	await physics_frame
	_player._update_focus()
	var ray: RayCast3D = _player.get_node(^"Head/Camera3D/InteractionRay")
	_check(ray.is_colliding() and WorldInteractable.find_for_collider(ray.get_collider()) == desk,
		"the stale ray cast ends on the desk 6 m away (the setup that fooled the old read)")
	_check(_player.get_focused_interactable() == null, "nothing is within reach")
	_flow._office_layout = {"desks": {DESK_UNIT: {}}}
	_check(_flow._focused_office_desk() == 0, "a desk 6 m away is not the focused office desk")
	_press(&"assign", true)
	_check(_flow._office_hold_unit == 0, "F toward a far desk does not start assigning an employee")
	_flow._cancel_office_hold()

	for child in stage.get_children():
		if child != desk.get_parent():
			child.free()
	(desk.get_parent() as Node3D).position = Vector3(0.0, eye_y, -2.0)
	await physics_frame
	await physics_frame
	_player._update_focus()
	_flow._office_layout = {"desks": {DESK_UNIT: {}}}
	_check(_flow._focused_office_desk() == DESK_UNIT, "the same desk 2 m away is the focused office desk")
	_press(&"assign", true)
	_check(_flow._office_hold_unit == DESK_UNIT, "F toward a desk in reach starts the assign hold")
	_flow._cancel_office_hold()
	_press(&"assign", false)
	_flow._office_layout = {}
	stage.free()


func _check_toggle_use() -> void:
	_flow._preferences.write(&"hold_toggle", true)
	_flow._set_view(_flow.View.WORLD)
	await _wait_equipped()
	_check(_flow._viewmodel.get_equipped_item() == &"hands", "the hands are equipped")
	_press(&"use_item", true)
	_check(not _flow._use_held, "an item that finishes on its own does not latch the use")
	_press(&"use_item", false)

	_flow._viewmodel.equip(&"vape_tier1")
	await _wait_equipped()
	_press(&"use_item", true)
	_check(_flow._viewmodel.is_use_holding() and _flow._use_held, "the first press holds the vaper")
	_press(&"use_item", false)
	_check(_flow._viewmodel.is_use_holding() and _flow._use_held, "releasing the key keeps the toggled hold")
	_press(&"use_item", true)
	_check(not _flow._viewmodel.is_use_holding() and not _flow._use_held, "the second press ends the hold")
	_press(&"use_item", false)


func _check_view_change_resets_latch() -> void:
	_flow._preferences.write(&"hold_toggle", true)
	_flow._set_view(_flow.View.WORLD)
	_flow._viewmodel.equip(&"vape_tier1")
	await _wait_equipped()
	_press(&"use_item", true)
	_check(_flow._use_key_down, "F is down after the press")
	# The release arrives while the inventory is open and is ignored there.
	_flow._set_view(_flow.View.INVENTORY)
	_check(not _flow._use_key_down and not _flow._use_held, "a view change clears the edge detector and the latch")
	_flow._viewmodel.release_use()
	_flow._set_view(_flow.View.WORLD)
	# Returning to the world re-equips the quick slot item (the hands here).
	_flow._viewmodel.equip(&"vape_tier1")
	await _wait_equipped()
	_press(&"use_item", true)
	_check(_flow._viewmodel.is_use_holding() and _flow._use_held, "the first press after the view closes is not lost")
	_press(&"use_item", false)
	_flow._viewmodel.release_use()

	_flow._use_held = true
	_flow._use_key_down = true
	_flow._on_hold_toggle_changed(false)
	_check(not _flow._use_held and not _flow._use_key_down, "switching the option clears the latch and the edge detector")


## The camera is a child of the head: an interpolation offset left on the head would move the
## TV close-up as soon as the next frame clears it.
func _check_tv_framing_clears_view_offset() -> void:
	_flow._set_view(_flow.View.WORLD)
	_ensure_display()
	var camera: Camera3D = _flow._player_camera
	var saved := camera.transform
	_player.snap_view_smoothing()
	_player._tick_from = _player.global_position - Vector3(0.12, 0.0, 0.0)
	_player._tick_to = _player.global_position
	_player._apply_view_smoothing(0.0)
	_check(_player._view_offset.length() > 0.1, "the head carries a view offset before framing")
	_flow._tv_camera_active = true
	_flow._frame_waste_display()
	var framed := camera.global_position
	_player._clear_view_offset()
	_check(_player._view_offset == Vector3.ZERO and framed.distance_to(camera.global_position) < 0.001,
		"framing the TV leaves no head offset to move the camera later")
	_flow._tv_camera_active = false
	camera.transform = saved


func _ensure_display() -> void:
	if is_instance_valid(_flow._tv_surface):
		return
	var surface := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.36, 0.78)
	surface.mesh = quad
	surface.position = _player.global_position + Vector3(0.0, 1.5, -2.0)
	_flow._world.add_child(surface)
	_flow.assign_waste_display(surface, false)


## Waits until the viewmodel accepts a new use: not equipping and not in the middle of one.
func _wait_equipped() -> void:
	var waited := 0.0
	var animation: AnimationPlayer = _flow._viewmodel._animation
	while animation.current_animation not in [&"idle", &"locomotion/run"] and waited < 5.0:
		await process_frame
		waited += 1.0 / 60.0


func _press(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	_flow._input(event)


func _body(parent: Node, node_name: String, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 0.1)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


## A desk body with the tagged pickup the session gives every placed model.
func _desk(parent: Node, pos: Vector3) -> WorldInteractable:
	var body := _body(parent, "Desk", pos)
	var target := WorldInteractable.new()
	target.interactable_id = &"pickup"
	target.collision_layer = 0
	target.collision_mask = 0
	target.set_meta(&"furniture_unit", DESK_UNIT)
	body.add_child(target)
	return target


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  FAIL: %s" % label)
