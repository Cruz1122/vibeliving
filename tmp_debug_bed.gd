extends SceneTree
const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	await physics_frame
	var bed: Node3D = map.mount_furniture(&"cama_doble", Transform3D(Basis.IDENTITY, Vector3(-2, 1, 0)))
	var target: WorldInteractable = null
	for t: WorldInteractable in bed.find_children("*", "WorldInteractable", true, false):
		if t.interactable_id == &"bed":
			target = t
			break
	var hitbox := target.get_child(0) as CollisionShape3D
	print("hitbox shape=", hitbox.shape, " disabled=", hitbox.disabled, " area layer=", target.collision_layer, " mask=", target.collision_mask, " monitoring=", target.monitoring)
	var center := hitbox.global_position
	print("center=", center, " global basis=", hitbox.global_transform.basis, " shape size=", hitbox.shape.get_rect() if hitbox.shape is BoxShape3D else "n/a")
	for distance in [0.4, 1.0, 2.0]:
		var query := PhysicsRayQueryParameters3D.create(center + Vector3(0,0,distance), center, 0xFFFFFFFF)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.hit_from_inside = true
		var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
		print("dist=", distance, " hit=", hit)
	await physics_frame
	await physics_frame
	var query2 := PhysicsRayQueryParameters3D.create(center + Vector3(0,0,1), center, 0xFFFFFFFF)
	query2.collide_with_areas = true
	query2.collide_with_bodies = true
	print("after 2 frames hit=", map.get_world_3d().direct_space_state.intersect_ray(query2))
	quit()
