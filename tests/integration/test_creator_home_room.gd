extends SceneTree
## Integration test: both creator entry points of the session (the new-game
## character creator and the in-world wardrobe) render the live house of the
## running world (same World3D and nodes, no copy), and leaving restores the
## main 3D view, the viewmodel, the player and every hidden piece of furniture.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_creator_home_room.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const RenderLayers := preload("res://game/core/rendering/render_layers.gd")

var _failures := 0
var _save_path := "user://creator_home_room_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	# Make the loading screen's fade and climb near-instant so waiting for it fits the 20 s test budget.
	title.exit_duration = 0.0
	flow._loading.climb_seconds = 0.05
	flow._loading.hold_seconds = 0.0
	flow._loading.fade_out_seconds = 0.01
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	var creator := ui.get_node("CharacterCreator") as Control
	var hidden := _check_home(creator, flow, "new character")
	# The loading screen (a STOP overlay above the creator) stays up while it climbs; a press
	# is swallowed by design until it has left.
	await _wait_until_loaded(flow)
	await _check_drag(creator, "new character")
	creator.confirm()
	var intro: Control = ui.get_node_or_null("IntroCinematic")
	if intro != null:
		intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(flow._view == flow.View.WORLD, "the world view is active after the intro")
	_check_restored(flow, hidden, true, "new character")

	var wardrobe: Node3D = flow._world.mount_furniture(&"armario",
		(flow._world.get_node("House") as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(2.4, 0.115, 1.9)))
	flow._viewmodel.show()  # as when an item is in hand
	var player_pose: Transform3D = flow._player.global_transform
	var camera := root.get_camera_3d()
	_check(camera != null and camera.cull_mask & RenderLayers.CITY != 0,
		"the main player camera keeps the city layer in its cull mask")
	_check_office_furniture_on_city_layer(flow._world)
	await flow._open_wardrobe(wardrobe)
	creator = ui.get_node_or_null("CharacterCreator") as Control
	_check(creator != null and creator.is_wardrobe(), "the wardrobe opens the clothes editor")
	if creator != null:
		hidden = _check_home(creator, flow, "wardrobe")
		await _check_drag(creator, "wardrobe")
		flow._close_character_editor()
		await process_frame
		_check_restored(flow, hidden, true, "wardrobe")
		_check(flow._player.global_transform.is_equal_approx(player_pose) and root.get_camera_3d() == camera,
			"wardrobe: the player and the current camera are untouched")
		_check(Input.mouse_mode != Input.MOUSE_MODE_VISIBLE or DisplayServer.get_name() == "headless",
			"wardrobe: the mouse mode goes back to the world's")

	for suffix: String in ["", ".bak", ".tmp"]:
		var path := _save_path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if _failures == 0:
		print("test_creator_home_room: all checks passed")
	quit(0 if _failures == 0 else 1)


func _check_home(creator: Control, flow: Node, label: String) -> Array[Node3D]:
	_check(creator.get_preview_world() == flow._world.get_world_3d(),
		"%s: the preview renders the live world (same World3D instance)" % label)
	var viewport := creator.get_node("%PreviewViewport") as SubViewport
	_check(viewport.find_children("*", "MeshInstance3D", true, false).size()
			== creator.get_preview().find_children("*", "MeshInstance3D", true, false).size(),
		"%s: the creator builds no copy of the room, only the character" % label)
	var house := flow._world.get_node("House") as Node3D
	var camera: Camera3D = viewport.get_node("Camera")
	_check(house.to_local(camera.global_position).x > -3.0 and house.to_local(camera.global_position).x < 3.0
			and absf(house.to_local(camera.global_position).z) < 2.7,
		"%s: the creator camera stands inside the live house" % label)
	_check(root.disable_3d, "%s: the main view skips 3D while the creator covers it" % label)
	_check(camera.cull_mask & (1 << 19) == 0, "%s: the creator camera skips the first-person held layer" % label)
	_check(camera.cull_mask & RenderLayers.CITY == 0 and camera.cull_mask & 1 != 0,
		"%s: the creator camera omits the city layer but draws the house" % label)
	_check_city_layer(flow._world, label)
	_check(not flow._viewmodel.visible, "%s: the first-person viewmodel is hidden" % label)
	var hidden: Array[Node3D] = creator.get_hidden_props()
	for prop in hidden:
		_check(flow._placed_furniture.values().has(prop) and not prop.visible,
			"%s: a hidden piece is the live placed furniture itself" % label)
	return hidden


## Furniture placed after the map loaded in a building other than the house
## joins the city layer, so the creator preview does not draw it.
func _check_office_furniture_on_city_layer(world: Node) -> void:
	var startup := world.get_node("StartupOffice") as Node3D
	var desk: Node3D = world.mount_furniture(&"escritorio",
		startup.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0)))
	var meshes := desk.find_children("*", "GeometryInstance3D", true, false)
	var off_city := 0
	for mesh: GeometryInstance3D in meshes:
		off_city += 0 if mesh.layers & RenderLayers.CITY != 0 else 1
	_check(not meshes.is_empty() and off_city == 0,
		"furniture placed in the startup office sits on the city layer (%d of %d off)" % [off_city, meshes.size()])
	var house_chair: Node3D = world.mount_furniture(&"silla",
		(world.get_node("House") as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.115, 1.5)))
	var house_on_city := 0
	for mesh: GeometryInstance3D in house_chair.find_children("*", "GeometryInstance3D", true, false):
		house_on_city += 1 if mesh.layers & RenderLayers.CITY != 0 else 0
	_check(house_on_city == 0, "furniture placed in the house stays on the default layer")


## The street, terrain and other buildings sit on the city layer; the house and
## the furniture the player placed in it stay on the default layer.
func _check_city_layer(world: Node, label: String) -> void:
	var house := world.get_node("House") as Node3D
	var city := 0
	var house_on_city := 0
	var house_total := 0
	for mesh: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
		var on_city := mesh.layers & RenderLayers.CITY != 0
		if house.is_ancestor_of(mesh) or world.get_node("FurnishedItems/House").is_ancestor_of(mesh):
			house_total += 1
			house_on_city += 1 if on_city else 0
		elif on_city:
			city += 1
	print("[creator-city] %s: %d city meshes hidden from the preview, %d house meshes drawn" % [
		label, city, house_total])
	_check(city > 100, "%s: the city meshes sit on the city layer (%d)" % [label, city])
	_check(house_on_city == 0, "%s: no house mesh sits on the city layer (%d)" % [label, house_on_city])
	_check(world.get_node("Spawn") != null and (world.get_node("PlaytestGround") as Node3D) != null,
		"%s: the map keeps its ground and spawn" % label)


func _check_restored(flow: Node, hidden: Array[Node3D], viewmodel_visible: bool, label: String) -> void:
	_check(not root.disable_3d, "%s: leaving the creator restores the main 3D view" % label)
	_check(flow._viewmodel.visible == viewmodel_visible, "%s: leaving the creator restores the viewmodel's visibility" % label)
	for prop in hidden:
		_check(is_instance_valid(prop) and prop.visible, "%s: leaving the creator shows %s again" % [label, prop.name])


## A click-and-drag on the empty preview turns the character in the session too
## (nothing above the creator swallows the press).
func _check_drag(creator: Control, label: String) -> void:
	var headless_size := root.size
	root.size = Vector2i(1920, 1080)
	creator.set_reduce_motion(true)
	await process_frame
	var pivot: Node3D = creator.get_node("%Pivot")
	var yaw := pivot.rotation.y
	var at := Vector2(300, 300)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	root.push_input(press)
	_check(root.gui_get_hovered_control() == creator, "%s: the press lands on the creator, not on an overlay (%s)"
		% [label, root.gui_get_hovered_control().get_path() if root.gui_get_hovered_control() != null else "none"])
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = at + Vector2(150, 0)
	motion.global_position = motion.position
	motion.relative = Vector2(150, 0)
	root.push_input(motion)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)
	await process_frame
	_check(absf(angle_difference(yaw, pivot.rotation.y)) > deg_to_rad(30.0), "%s: dragging turns the character" % label)
	root.size = headless_size


func _wait_until_loaded(flow: Node) -> void:
	var loading: CanvasLayer = flow._loading
	var deadline := Time.get_ticks_msec() + 8000
	while loading.is_loading() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not loading.is_loading(), "the loading screen leaves before the drag")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: " + message)
