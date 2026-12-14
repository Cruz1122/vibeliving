extends SceneTree
## Headless regression test for office room volumes (T-128, A20-001).
##
## Only the player enters or leaves a room: clients, pedestrians and other CharacterBody3D
## walkers crossing a room never report player_entered_room or player_left_room.
##
## Run with:
##   godot --headless --path . -s res://game/world/buildings/tests/test_building_room.gd

const RoomScript: GDScript = preload("res://game/world/buildings/building_room.gd")
const CollisionLayers: GDScript = preload("res://game/core/physics/collision_layers.gd")
const ROOM_ID := &"startup_f0_front"
const INSIDE := Vector3.ZERO
const OUTSIDE := Vector3(0.0, 0.0, 10.0)
## Area3D reports an overlap on the next physics step; two frames cover the pair.
const SETTLE_FRAMES := 2

var _failures := 0
var _entered: Array[StringName] = []
var _left: Array[StringName] = []


func _initialize() -> void:
	await process_frame
	var room := _build_room()
	var npc := _body(OUTSIDE, false)
	var player := _body(OUTSIDE, true)
	await _settle()

	npc.position = INSIDE
	await _settle()
	_check(_entered.is_empty(), "a visitor entering the room is not the player (got %s)" % [_entered])
	npc.position = OUTSIDE
	await _settle()
	_check(_left.is_empty(), "a visitor leaving the room is not the player (got %s)" % [_left])

	player.position = INSIDE
	await _settle()
	_check(_entered == [ROOM_ID], "the player entering reports the room once (got %s)" % [_entered])
	npc.position = INSIDE
	await _settle()
	npc.position = OUTSIDE
	await _settle()
	_check(_left.is_empty(), "a visitor walking out does not take the player out of the room (got %s)" % [_left])
	player.position = OUTSIDE
	await _settle()
	_check(_left == [ROOM_ID], "the player leaving reports the room once (got %s)" % [_left])

	room.queue_free()
	if _failures == 0:
		print("PASS test_building_room")
	else:
		printerr("FAIL test_building_room: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _build_room() -> Area3D:
	var room: Area3D = RoomScript.new()
	room.room_id = ROOM_ID
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 4.0)
	shape.shape = box
	shape.position = Vector3.UP * 1.5
	room.add_child(shape)
	root.add_child(room)
	room.player_entered_room.connect(func(id: StringName) -> void: _entered.append(id))
	room.player_left_room.connect(func(id: StringName) -> void: _left.append(id))
	return room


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
	shape.position = Vector3.UP * 0.9
	body.add_child(shape)
	# Positioned before entering the tree, so it never starts inside the room.
	body.position = at
	root.add_child(body)
	return body


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
