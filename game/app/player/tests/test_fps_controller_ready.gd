extends SceneTree

const PLAYER_SCENE := preload("res://game/app/player/fps_controller.tscn")
const MAX_FOV := 179.0
const CHARACTER_LAYER := 1 << 2

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := PLAYER_SCENE.instantiate() as FpsController
	var camera: Camera3D = player.get_node(^"Head/Camera3D")
	var ray: RayCast3D = camera.get_node(^"InteractionRay")
	var scene_fov := camera.fov
	player.interaction_distance = 4.0
	player.input_enabled = false
	player.velocity = Vector3(1.0, 0.0, 1.0)
	ray.collide_with_areas = false
	ray.collide_with_bodies = false
	root.add_child(player)
	_check(player.velocity == Vector3.ZERO, "ready applies the disabled input state")
	await process_frame
	await process_frame

	_check(camera.fov > 1.0 and camera.fov <= MAX_FOV, "ready keeps the camera FOV valid")
	_check(is_equal_approx(player.get_configured_field_of_view(), scene_fov), "ready adopts the scene FOV")
	_check(is_equal_approx(player.floor_snap_length, FpsController.STEP_HEIGHT), "ready enables step-height floor snap")
	_check(ray.collide_with_areas and ray.collide_with_bodies, "ready enables ray collisions with areas and bodies")
	_check(ray.target_position.is_equal_approx(Vector3.FORWARD * 4.0), "ready applies the configured ray reach")
	_check(player.is_in_group(WorldInteractable.PLAYER_GROUP), "ready joins the player group world props check")
	_check((player.collision_layer & CHARACTER_LAYER) == CHARACTER_LAYER, "ready adds the dedicated character collision layer")
	_check(player.collision_mask == 1, "the player keeps colliding with world geometry")

	var collider := StaticBody3D.new()
	root.add_child(collider)
	player.floor_snap_length = 0.12
	player.set_run_fov_active(true)
	for ignored in [true, false]:
		player.ignore_interaction(collider, ignored)
		_check(is_equal_approx(camera.fov, scene_fov), "editing ray exceptions preserves the current FOV")
		_check(is_equal_approx(player.floor_snap_length, 0.12), "editing ray exceptions preserves floor snap")

	player.set_run_fov_active(false)
	player.set_field_of_view(MAX_FOV)
	player.set_run_fov_active(true)
	await process_frame
	await process_frame
	_check(is_equal_approx(camera.fov, MAX_FOV), "sprinting at maximum FOV keeps the camera at the limit")

	collider.free()
	player.free()
	if _failures == 0:
		print("[test_fps_controller_ready] PASS: startup configures the player and sprint FOV stays in range.")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL ", message)
