extends SceneTree
## SessionFlow leaves no global connection behind when it is freed, mounts the
## world once, frees portraits of employees who left and keeps one office video
## (T-133: A23-001, A23-002, A23-003, A23-005, A23-006, A01-021, A02-020).
## Run: godot --headless --path . -s res://game/app/session/tests/test_session_flow_teardown.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const OfficeScrolltok := preload("res://game/app/session/office_scrolltok.gd")
const SAVE_PATH := "user://session_flow_teardown_%d.save"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node("SessionFlow")

	_check_begin_play_once(app, flow)
	_check_camera_guard(flow)
	await _check_portraits_follow_team(flow)
	await _check_one_office_video(flow)

	var flow_id := flow.get_instance_id()
	app.free()
	await process_frame
	_check(not _targets(Input.joy_connection_changed, flow_id),
		"a freed SessionFlow leaves no Input.joy_connection_changed connection")
	_check(not _targets(root.size_changed, flow_id),
		"a freed SessionFlow leaves no root viewport size_changed connection")

	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures == 0:
		print("PASS test_session_flow_teardown")
	quit(0 if _failures == 0 else 1)


func _check_begin_play_once(app: AppRoot, flow: Node) -> void:
	var world: Node3D = flow._world
	var mounted := app.world_mount.get_child_count()
	flow._begin_play()
	_check(flow._world == world, "a second _begin_play keeps the mounted world")
	_check(app.world_mount.get_child_count() == mounted, "a second _begin_play mounts nothing new")


func _check_camera_guard(flow: Node) -> void:
	var surface := MeshInstance3D.new()
	surface.mesh = QuadMesh.new()
	flow._world.add_child(surface)
	var camera: Camera3D = flow._player_camera
	var surface_before: MeshInstance3D = flow._tv_surface
	flow._tv_surface = surface
	flow._tv_camera_active = true
	flow._player_camera = null
	# A size_changed during teardown reaches this with the player already freed.
	flow._frame_waste_display()
	flow._player_camera = camera
	flow._tv_camera_active = false
	flow._tv_surface = surface_before
	surface.free()


func _check_portraits_follow_team(flow: Node) -> void:
	var index := 0
	flow._office_portrait(index, flow.MANNEQUIN_AVATAR.normalize(flow.OFFICE_LOOKS[index]))
	var portrait: SubViewport = flow._office_portraits.get(index)
	_check(is_instance_valid(portrait), "the portrait viewport is built")
	_check(flow.company.get_employees().is_empty(), "the new run starts without employees")
	flow.company.team_changed.emit()
	await process_frame
	_check(not flow._office_portraits.has(index), "a team change drops the portrait of an employee not on the team")
	_check(not is_instance_valid(portrait), "the dropped portrait viewport is freed")


func _check_one_office_video(flow: Node) -> void:
	flow._mount_office_video()
	flow._mount_office_video()
	await process_frame
	var videos := 0
	for child: Node in flow.get_children():
		if child.get_script() == OfficeScrolltok:
			videos += 1
	_check(videos == 1, "re-creating the office video keeps one decoder pair (got %d)" % videos)
	_check(flow._office_video.get_parent() == flow, "the current office video is the mounted one")


func _targets(signal_ref: Signal, object_id: int) -> bool:
	for connection: Dictionary in signal_ref.get_connections():
		var callable: Callable = connection.callable
		if callable.get_object_id() == object_id:
			return true
	return false


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
