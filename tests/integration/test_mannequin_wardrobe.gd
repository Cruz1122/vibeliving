extends SceneTree

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Pedestrian := preload("res://game/world/characters/mannequins/mannequin_pedestrian.gd")
const Creator := preload("res://game/presentation/character_creator/character_creator.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var creator := Creator.instantiate()
	root.add_child(creator)
	creator.set_avatar_factory(Avatar)
	var paths := {}
	for sex: String in ["male", "female"]:
		creator.select_sex(sex)
		var mannequin: Node3D = creator.get_preview()
		var skeleton: Skeleton3D = mannequin._skeleton
		assert(mannequin.find_children("*", "Skeleton3D", true, false).size() == 1)
		for slot: String in Avatar.SLOTS:
			for id: int in Avatar.options(sex, slot):
				var look := Avatar.normalize({"sex": sex, slot: id})
				mannequin.dress(look)
				if id == 0:
					assert(not mannequin._equipped.has(slot))
					continue
				var path := Avatar.wardrobe_path(sex, slot, id)
				assert(ResourceLoader.exists(path))
				paths[path.get_file()] = true
				var garment: MeshInstance3D = mannequin._equipped[slot]
				assert(garment.get_meta(&"variant") == id and garment.skin != null)
				assert(garment.get_node(garment.skeleton) == skeleton)
				for bind in garment.skin.get_bind_count():
					assert(skeleton.find_bone(garment.skin.get_bind_name(bind)) >= 0)
				mannequin._animation.play(&"Caminar")
				mannequin._animation.seek(0.42, true)
				assert(mannequin._body.mesh.get_surface_count() == 1)
				if slot == "bottom" and id >= 9:
					_check_skirt_hem(mannequin, garment)
		var selected := Avatar.normalize({"sex": sex, "top": 7, "bottom": 7, "shoes": 2, "skin": 4})
		creator.set_look(selected)
		assert(creator.get_look() == selected)
	var directory := DirAccess.open(Avatar.WARDROBE)
	for filename: String in directory.get_files():
		if filename.ends_with(".glb"):
			assert(paths.has(filename), "The creator must offer " + filename)
	creator.queue_free()

	var pedestrian := Pedestrian.new()
	root.add_child(pedestrian)
	pedestrian.begin({"sex": "female", "top": 7, "bottom": 9}, Vector3.ZERO, Vector3(1, 0, 0))
	await create_timer(0.35).timeout
	assert(pedestrian.position.x > 0.1)
	assert(pedestrian._avatar._animation.current_animation == &"Caminar")
	await create_timer(0.65).timeout
	assert(pedestrian._avatar._animation.current_animation == &"Reposo")
	await create_timer(0.65).timeout
	assert(pedestrian._avatar._animation.current_animation == &"Caminar" and pedestrian.position.x < 0.95)
	pedestrian.queue_free()
	await process_frame
	print("PASS %d skinned pieces, outfit selection and walking pedestrian" % paths.size())
	quit()


func _check_skirt_hem(mannequin: Node3D, skirt: MeshInstance3D) -> void:
	var original: Array = mannequin._body_mesh.surface_get_arrays(0)
	var current: Array = mannequin._body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	var shown: PackedInt32Array = current[Mesh.ARRAY_INDEX]
	var faces := {}
	for i in range(0, shown.size(), 3):
		faces[Vector3i(shown[i], shown[i + 1], shown[i + 2])] = true
	var hem := (skirt.transform * skirt.get_aabb()).position.y
	var checked := 0
	for i in range(0, indices.size(), 3):
		var face := Vector3i(indices[i], indices[i + 1], indices[i + 2])
		var a := vertices[face.x]
		var b := vertices[face.y]
		var c := vertices[face.z]
		if minf(a.y, minf(b.y, c.y)) < hem - 0.12 or maxf(a.y, maxf(b.y, c.y)) > hem + 0.07:
			continue
		assert(faces.has(face), "The skin must stay continuous through the skirt hem")
		checked += 1
	assert(checked > 0)
