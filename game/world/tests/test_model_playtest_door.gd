extends SceneTree
## Headless regression test for hinged door motion (T-128: A20-011, A20-012).
##
## - A door that staff or a client opened closes again once they stop asking and the player
##   is not in the passage. A door the player opened stays as the player left it.
## - A leaf never starts swinging through the player: while the player stands in a leaf's
##   sweep the door refuses to move and says why. Other bodies never block it.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_model_playtest_door.gd

const DoorScript: GDScript = preload("res://game/world/environment/model_playtest_door.gd")
const CollisionLayers: GDScript = preload("res://game/core/physics/collision_layers.gd")

## The leaf is 0.9 m wide, hinged at x = -0.45, and swings 90 degrees towards -z.
const LEAF_SIZE := Vector3(0.9, 2.1, 0.05)
const HINGE := Vector3(-0.45, 0.0, 0.0)
const AWAY_AT := Vector3(0.0, 0.0, 4.0)
const PASSAGE_AT := Vector3.ZERO
## Inside the swing arc (0.78 m from the hinge) and clear of the 0.54 m deep passage.
const SWEEP_AT := Vector3(-0.1, 0.0, -0.7)
## In front of the door on the side the leaf never swings to.
const FRONT_AT := Vector3(0.0, 0.0, 0.8)
const SWEEP_PROMPT := "Apártate de la puerta"
## Area3D reports an overlap on the next physics step; two frames cover the pair.
const SETTLE_FRAMES := 2

var _failures := 0
var _door: Node3D
var _target: WorldInteractable
var _player: CharacterBody3D
var _npc: CharacterBody3D


func _initialize() -> void:
	await process_frame
	_door = _build_door()
	_target = _target_of(_door)
	_player = _body(AWAY_AT, true)
	_npc = _body(AWAY_AT, false)
	await _settle()
	await _test_staff_door_closes()
	await _test_staff_door_waits_for_the_player()
	await _test_player_door_stays_open()
	await _test_sweep_blocks_the_player_only()
	if _failures == 0:
		print("PASS test_model_playtest_door")
	else:
		printerr("FAIL test_model_playtest_door: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_staff_door_closes() -> void:
	_door.open_for_staff()
	_check(_door.is_open, "staff open the closed door")
	# A worker keeps asking while it walks through the doorway.
	var asking := _close_delay() * 1.5
	while asking > 0.0:
		_door.open_for_staff()
		await physics_frame
		asking -= 1.0 / Engine.physics_ticks_per_second
	_check(_door.is_open, "the door stays open while staff keep asking")
	await _wait(_close_delay() + 0.3)
	_check(not _door.is_open, "the door closes once staff stop asking")


func _test_staff_door_waits_for_the_player() -> void:
	_door.open_for_staff()
	_player.position = PASSAGE_AT
	await _wait(_close_delay() + 0.3)
	_check(_door.is_open, "a staff door stays open while the player stands in the passage")
	_player.position = AWAY_AT
	await _wait(0.3)
	_check(not _door.is_open, "the staff door closes once the player leaves the passage")


func _test_player_door_stays_open() -> void:
	await _wait(1.0)
	_use()
	_check(_door.is_open, "the player opens the door")
	_door.open_for_staff()
	await _wait(_close_delay() + 0.3)
	_check(_door.is_open, "staff passing do not close a door the player opened")
	_use()
	_check(not _door.is_open, "the player closes it again")
	await _wait(1.0)


func _test_sweep_blocks_the_player_only() -> void:
	_player.position = SWEEP_AT
	await _settle()
	_use()
	_check(not _door.is_open, "the door does not swing into the player")
	_check(_target.prompt_text == SWEEP_PROMPT, "the prompt says why (got '%s')" % _target.prompt_text)
	_check(not _door.open_for_staff(), "staff wait while the player stands in the sweep")
	_check(not _door.is_open, "staff do not swing the door into the player either")

	_player.position = FRONT_AT
	await _settle()
	_use()
	_check(_door.is_open, "the player opens the door from outside the sweep")
	await _wait(1.0)
	_player.position = SWEEP_AT
	await _settle()
	_use()
	_check(_door.is_open, "the open door does not close through the player")

	_player.position = AWAY_AT
	_npc.position = SWEEP_AT
	await _settle()
	_use()
	_check(not _door.is_open, "a visitor in the sweep does not block closing")
	await _wait(1.0)
	_use()
	_check(_door.is_open, "a visitor in the sweep does not block opening")
	_check(_target.prompt_text == "Abrir o cerrar puerta", "the plain prompt returns (got '%s')" % _target.prompt_text)


func _close_delay() -> float:
	return float(DoorScript.get_script_constant_map().get(&"STAFF_CLOSE_DELAY", 1.5))


func _use() -> void:
	_target.request_interaction(_player)


func _build_door() -> Node3D:
	var door: Node3D = DoorScript.new()
	door.name = "TestDoor"
	root.add_child(door)
	var leaf := Node3D.new()
	leaf.name = "Pivot_Left"
	leaf.position = HINGE
	door.add_child(leaf)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = LEAF_SIZE
	mesh.mesh = box
	mesh.position = Vector3(LEAF_SIZE.x * 0.5, 0.0, 0.0)
	leaf.add_child(mesh)
	var animation := AnimationPlayer.new()
	door.add_child(animation)
	animation.root_node = NodePath("..")
	var clip := Animation.new()
	clip.length = 2.0
	var track := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, NodePath("Pivot_Left"))
	clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
	clip.rotation_track_insert_key(track, 2.0, Quaternion(Vector3.UP, PI * 0.5))
	var library := AnimationLibrary.new()
	library.add_animation(&"Open", clip)
	animation.add_animation_library(&"", library)
	door.bind(animation, "Pivot_", false)
	return door


func _target_of(door: Node3D) -> WorldInteractable:
	for child: Node in door.find_children("*", "WorldInteractable", true, false):
		return child as WorldInteractable
	return null


func _body(at: Vector3, is_player: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	if is_player:
		body.add_to_group(WorldInteractable.PLAYER_GROUP)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
	await _settle()


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
