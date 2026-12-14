extends Area3D
## One room of an office building (WLD-011). Reports when the player enters or
## leaves so the supervision rule can use the player's current room.
##
## Only the player counts: clients and pedestrians are CharacterBody3D walkers too,
## and one crossing a room must not move the player's room. Walls and furniture that
## overlap the volume are ignored. Rooms are found through the `world_room` group.

const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")

signal player_entered_room(room_id: StringName)
signal player_left_room(room_id: StringName)

## Stable identifier, unique across the street (e.g. &"startup_f0_front").
@export var room_id: StringName = &""


func _ready() -> void:
	if room_id.is_empty():
		push_warning("Room at %s has an empty room_id." % get_path())
	# The interaction ray also hits areas on its mask; a room on any layer would
	# stand between the player and the objects in the next room.
	collision_layer = 0
	collision_mask = CollisionLayers.CHARACTERS
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func building_id() -> StringName:
	if room_id.is_empty():
		return &""
	return StringName(String(room_id).get_slice("_", 0))


func _on_body_entered(body: Node3D) -> void:
	if _is_player(body):
		player_entered_room.emit(room_id)


func _on_body_exited(body: Node3D) -> void:
	if _is_player(body):
		player_left_room.emit(room_id)


func _is_player(body: Node3D) -> bool:
	return body is CharacterBody3D and body.is_in_group(WorldInteractable.PLAYER_GROUP)
