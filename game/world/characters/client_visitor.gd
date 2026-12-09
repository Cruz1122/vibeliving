extends CharacterBody3D
## A client standing still for a face-to-face meeting.

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Interactable := preload("res://game/core/interaction/world_interactable.gd")


func arrive(
	look: Dictionary,
	spot: Transform3D,
	client_id: StringName,
	display_name: String,
	contract_id: StringName,
) -> void:
	collision_layer = 1
	collision_mask = 1
	safe_margin = 0.01
	var shape := CapsuleShape3D.new()
	shape.radius = 0.22
	shape.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.85
	add_child(collision)
	var avatar := Avatar.new()
	avatar.name = "Avatar"
	add_child(avatar)
	avatar.build(Avatar.normalize(look))
	avatar.play_loop(&"Reposo")
	set_meta(&"character_id", client_id)
	set_meta(&"contract_id", contract_id)
	var talk := Interactable.new() as WorldInteractable
	talk.interactable_id = &"client_visit"
	talk.interaction_kind = &"meeting"
	talk.prompt_text = "Reunirte con %s" % display_name
	talk.set_meta(&"character_id", client_id)
	talk.set_meta(&"contract_id", contract_id)
	add_child(talk)
	global_transform = spot
