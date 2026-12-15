extends SceneTree
## Headless regression test for a hinged door that cannot close (T-325, A20-010).
##
## The passage of a hinged door only counts the player. While the player stands in it, the
## prompt says "Sal del marco para cerrar" and the door stays open; an employee or a client
## (any other CharacterBody3D) never blocks the door.
##
## Run with:
##   godot --headless --path . -s res://game/world/environment/tests/test_door_blocking.gd

const DoorScript: GDScript = preload("res://game/world/environment/model_playtest_door.gd")
const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")

const OPEN_PROMPT: String = "Abrir o cerrar puerta"
const BLOCKED_PROMPT: String = "Sal del marco para cerrar"
const PLAYER_GROUP: StringName = &"player"

const PASSAGE_AT: Vector3 = Vector3.ZERO
const AWAY_AT: Vector3 = Vector3(0.0, 0.0, 3.0)
## Area3D reports an overlap on the next physics step; two frames cover the pair.
const SETTLE_FRAMES: int = 2

## Player run speed in m/s and the frames to simulate: about 1.2 s, 7 m of travel.
const RUN_SPEED: float = 7.0
const RUN_FRAMES: int = 72
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	await _test_passage()
	await _test_automatic_door_lets_a_runner_through()
	if _failures == 0:
		print("PASS test_door_blocking")
	else:
		printerr("FAIL test_door_blocking: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_passage() -> void:
	var door: Node3D = _build_door()
	var target: WorldInteractable = _target_of(door)
	_check(target != null, "the hinged door exposes a WorldInteractable")
	if target == null:
		return

	var player: CharacterBody3D = _body(AWAY_AT, true)
	var npc: CharacterBody3D = _body(AWAY_AT, false)
	await _settle()

	_check(not door.is_open, "the door starts closed")
	_check(target.prompt_text == OPEN_PROMPT, "a closed door offers to open (got '%s')" % target.prompt_text)

	# The player opens the door and steps into the passage.
	_use(target, player)
	_check(door.is_open, "the player opens the door")
	player.position = PASSAGE_AT
	await _settle()
	_check(
		target.prompt_text == BLOCKED_PROMPT,
		"a player in the passage is told how to close (got '%s')" % target.prompt_text
	)
	_use(target, player)
	_check(door.is_open, "the door stays open while the player stands in the passage")

	# The player steps out: the prompt returns and the door closes.
	player.position = AWAY_AT
	await _settle()
	_check(
		target.prompt_text == OPEN_PROMPT,
		"leaving the passage restores the open/close prompt (got '%s')" % target.prompt_text
	)
	_use(target, player)
	_check(not door.is_open, "the player closes the door once out of the passage")

	# A second character body (employee, client, pedestrian) in the passage must not block.
	npc.position = PASSAGE_AT
	await _settle()
	_check(
		target.prompt_text == OPEN_PROMPT,
		"a non-player body does not change the prompt (got '%s')" % target.prompt_text
	)
	_use(target, player)
	_check(door.is_open, "the door opens with a non-player body in the passage")
	_use(target, player)
	_check(not door.is_open, "a non-player body in the passage does not block closing")

	# A locked door keeps its own prompt even with the player in the passage.
	door.set(&"access_locked", true)
	door.set(&"locked_prompt", "Comprar Startup")
	await _settle()
	_check(target.prompt_text == "Comprar Startup", "a locked door shows its purchase prompt")
	_use(target, player)
	_check(not door.is_open, "a locked door does not open")
	door.set(&"access_locked", false)
	door.set(&"locked_prompt", "")

	door.queue_free()
	player.queue_free()
	npc.queue_free()
	await _settle()


## T-332 (A20-016): the automatic trigger is only 1.25 m each side, so a player running at
## 7 m/s reaches the leaves 0.18 s after it fires, well before they have opened. The leaves
## must never stop that player: the run is simulated against the real leaf collision.
func _test_automatic_door_lets_a_runner_through() -> void:
	var door: Node3D = _build_door(true)
	var runner: CharacterBody3D = _body(Vector3(0.0, 0.0, -3.0), true)
	runner.collision_mask = CollisionLayers.STATIC_WORLD
	await _settle()
	var blocked_frames: int = 0
	var opened: bool = false
	var step: float = RUN_SPEED / float(Engine.physics_ticks_per_second)
	for frame: int in range(RUN_FRAMES):
		await physics_frame
		opened = opened or door.is_open
		if runner.move_and_collide(Vector3(0.0, 0.0, step)) != null:
			blocked_frames += 1
	_check(blocked_frames == 0, "a player running into an automatic door is never blocked by a leaf (%d blocked frames)" % blocked_frames)
	_check(runner.position.z > 1.0, "the runner crosses the doorway (z=%.2f)" % runner.position.z)
	_check(opened, "the automatic door opened for the runner")
	runner.queue_free()
	door.queue_free()
	await _settle()


func _build_door(automatic: bool = false) -> Node3D:
	var door: Node3D = DoorScript.new()
	door.name = "TestDoor"
	root.add_child(door)

	var leaf := Node3D.new()
	leaf.name = "Pivot_Left"
	door.add_child(leaf)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	# A door leaf about the size of the authored ones (0.9 m wide, 2.1 m tall).
	box.size = Vector3(0.9, 2.1, 0.05)
	mesh.mesh = box
	leaf.add_child(mesh)

	var animation := AnimationPlayer.new()
	door.add_child(animation)
	animation.root_node = NodePath("..")
	var clip := Animation.new()
	clip.length = 2.0
	var track: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(track, NodePath("Pivot_Left"))
	clip.track_insert_key(track, 0.0, Vector3.ZERO)
	clip.track_insert_key(track, 2.0, Vector3(1.2, 0.0, 0.0))
	animation.add_animation_library(&"", _library_with(clip))
	door.bind(animation, "Pivot_", automatic)
	return door


func _library_with(clip: Animation) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	library.add_animation(&"Open", clip)
	return library


func _target_of(door: Node3D) -> WorldInteractable:
	for child: Node in door.find_children("*", "WorldInteractable", true, false):
		return child as WorldInteractable
	return null


func _body(at: Vector3, is_player: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	if is_player:
		body.add_to_group(PLAYER_GROUP)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	shape.shape = capsule
	body.add_child(shape)
	root.add_child(body)
	body.position = at
	return body


func _use(target: WorldInteractable, interactor: Node) -> void:
	target.request_interaction(interactor)


func _settle() -> void:
	for frame: int in range(SETTLE_FRAMES):
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
