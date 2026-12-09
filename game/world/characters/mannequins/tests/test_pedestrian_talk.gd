extends SceneTree
## A walking pedestrian can be talked to, stops to face you, then resumes walking.
##
##   godot --headless --path . -s res://game/world/characters/mannequins/tests/test_pedestrian_talk.gd

const Pedestrian := preload("res://game/world/characters/mannequins/mannequin_pedestrian.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin(
		{"sex": "female", "top": 2, "bottom": 1, "hair": 2},
		Vector3.ZERO,
		Vector3(4.0, 0.0, 0.0),
		&"pedestrian_1",
		"Lucía Pardo",
	)
	var talks := walker.find_children("*", "WorldInteractable", true, false)
	_assert(talks.size() == 1, "the walker can be talked to")
	var talk := talks[0] as WorldInteractable
	_assert(talk.interactable_id == &"npc_talk", "talking opens the dialogue")
	_assert(talk.get_meta(&"character_id") == &"pedestrian_1", "the walker keeps their own id")
	_assert(talk.prompt_text == "Hablar con Lucía Pardo", "the prompt says their name")
	var post := StaticBody3D.new()
	post.collision_layer = 1
	post.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.11
	shape.height = 2.4
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 1.2
	post.add_child(collision)
	post.position = Vector3(2.0, 0.0, 0.0)
	root.add_child(post)
	var nearest := 99.0
	for _frame in 240:
		await process_frame
		var gap := walker.global_position - post.position
		gap.y = 0.0
		nearest = minf(nearest, gap.length())
	_assert(nearest > 0.25, "the walker does not enter the post (gap %.2f)" % nearest)
	var before := walker.global_position
	var rest := walker.rotation.y
	walker._turn_left = 0.0
	var animations := walker.find_children("*", "AnimationPlayer", true, false)
	_assert(not animations.is_empty(), "the pedestrian has a locomotion animation")
	walker.hold_for_conversation(Vector3(before.x, 0.0, -3.0))
	for _frame in 3:
		await process_frame
	var early := absf(wrapf(walker.rotation.y - rest, -PI, PI))
	_assert(early < 0.45, "the turn eases in instead of snapping (%.2f)" % early)
	for _frame in 40:
		await process_frame
	_assert(walker.global_position.distance_to(before) < 0.05, "talking freezes the walk")
	var facing := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, walker.rotation.y)
	_assert(facing.dot(Vector3(0.0, 0.0, -1.0)) > 0.9, "the walker turns toward you")
	walker.release_conversation()
	await create_timer(0.6).timeout
	if not animations.is_empty():
		_assert((animations[0] as AnimationPlayer).current_animation == &"Caminar",
			"the walker resumes the walk cycle after the conversation turn")
	if _failures.is_empty():
		print("OK: a pedestrian stops for a conversation, then resumes its walk.")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: ", failure)
	quit(1)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
