extends SceneTree

const PLAYER := preload("res://game/app/player/fps_controller.tscn")

var _failures := 0
var _walking_ticks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_platform(Vector3(0, -0.2, 0), Vector3(8, 0.4, 12))
	_platform(Vector3(0, 0.11, -1.5), Vector3(4, 0.22, 1))
	_platform(Vector3(0, 0.22, -2.5), Vector3(4, 0.44, 1))
	_platform(Vector3(0, 0.8, -3.5), Vector3(4, 1.6, 1))
	var player := PLAYER.instantiate() as FpsController
	player.position = Vector3(0, 0.05, 0)
	root.add_child(player)
	await _ticks(12)

	Input.action_press(&"move_forward")
	await _ticks(45)
	Input.action_release(&"move_forward")
	_check(player.position.z < -2.1 and absf(player.position.y - 0.44) < 0.03,
		"walking climbs both steps without jumping", player.position)
	_check(player.position.z > -3.0 and player.is_on_floor(),
		"the tall wall still blocks movement", player.position)

	player.walked.connect(func(_distance: float) -> void: _walking_ticks += 1)
	Input.action_press(&"move_backward")
	await _ticks(40)
	Input.action_release(&"move_backward")
	_check(player.position.z > -0.5 and absf(player.position.y) < 0.03 and player.is_on_floor(),
		"walking back down returns to ground level", player.position)
	_check(_walking_ticks >= 38, "the player keeps walking through the short drops", player.position)

	player.position = Vector3(0, 1.65, -3.5)
	await _ticks(12)
	_walking_ticks = 0
	Input.action_press(&"move_backward")
	await _ticks(35)
	Input.action_release(&"move_backward")
	_check(_walking_ticks < 25 and player.position.y < 1.0,
		"the player still falls from a tall ledge", player.position)
	var face := player.global_position + Vector3(1.5, 1.6, -3.0)
	player.look_at_world(face)
	await _ticks(2)
	var camera := player.get_node(^"Head/Camera3D") as Camera3D
	var forward := -camera.global_transform.basis.z
	var want := (face - camera.global_position).normalized()
	_check(forward.dot(want) > 0.98, "talking aims the camera at the NPC face", player.position)
	# The talk turn eases in instead of snapping to the face.
	player.rotate_y(PI)
	await _ticks(1)
	player.turn_to_world(face, 0.5)
	await _ticks(1)
	var early := -camera.global_transform.basis.z
	_check(early.dot(want) < 0.98, "the NPC turn does not snap", player.position)
	await _ticks(40)
	var settled := -camera.global_transform.basis.z
	_check(settled.dot(want) > 0.98, "the eased turn settles on the NPC face", player.position)
	quit(1 if _failures > 0 else 0)


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _platform(center: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	body.add_child(collision)
	root.add_child(body)


func _check(condition: bool, message: String, position: Vector3) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message, " at ", position)
