extends Node3D

const StaticMeshBatcher := preload("res://game/world/performance/static_mesh_batcher.gd")
const GrassFieldScript := preload("res://game/world/visuals/grass_field.gd")
const SUN_OCCLUDER_LAYER := 1 << 1
const BATCH_CELL_SIZE := 48.0
const GRASS_ISLAND_RADIUS := 6.9
const GRASS_ISLAND_Y := 0.386
const GRASS_LOT_Y := 0.226
const GRASS_BAND_DEPTH := 2.5
const GRASS_ISLAND_DENSITY := 14.0
const GRASS_BAND_DENSITY := 9.0
const GRASS_LOT_DENSITY := 2.2
const ASSETS := "res://game/world/environment/playtest_assets/"
const Door := preload("res://game/world/environment/model_playtest_door.gd")
const WARDROBE_PAGE_SIZE := 8
const STAIR_SLAB_DEPTH := 0.12
const STAIR_FLOOR_GAP := 0.105
const LAWN_HEIGHT := 0.23
const BUILDING_FLOOR_HEIGHT := 0.255
const D2_RESTOCK_INTERVAL_DAYS := 3
const D2_UNITS_PER_ROW := 6
const FURNITURE := {
	&"mesa_reuniones": ["oval_conference_table", 0.0],
	&"escritorio": ["computer_desk", 1.42],
	&"silla": ["office_chair", 0.64],
	&"ducha": ["prefab_bathroom", 2.32],
	&"decoracion_lampara": ["desk_lamp", 0.33],
	&"decoracion_planta": ["small_plant", 0.25],
	&"decoracion_cuadro": ["robot_workflow_poster", 0.59],
}
var _wardrobe_names := PackedStringArray()
var _wardrobe_page := 0
var _wardrobe_items: Node3D
var _wardrobe_label: Label3D
var _wardrobe_surface_y := 0.0
var _d2_stock: Array[WorldInteractable] = []
var _next_d2_restock := 0
var _furnished_items: Node3D
var _waste_spot: Marker3D
var _waste_console_id := 0
var _waste_batched_console_id := 0
var _waste_rebatch_queued := false


func _ready() -> void:
	for path in [^"Ground", ^"StreetProps", ^"Boundary", ^"NeighborhoodShop", ^"CompanyDoors"]:
		_remove(get_node(path))
	var terrain := StaticBody3D.new()
	add_child(terrain)
	var slab := BoxShape3D.new()
	slab.size = Vector3(125, 0.5, 124)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = slab
	floor_shape.position.y = -0.27
	terrain.add_child(floor_shape)
	var roundabout := _model(self, "roundabout", Vector3.ZERO)
	var lawn := load("res://game/world/visuals/lawn_ground.tres") as Material
	for mesh: MeshInstance3D in roundabout.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material == null:
				continue
			if material.resource_name.contains("Césped") or material.resource_name.contains("Pasto") \
					or material.resource_name.contains("Terreno") or label.begins_with("Terreno"):
				mesh.set_surface_override_material(surface, lawn)
		if label.begins_with("Andén") or label.begins_with("Bordillo circular") or label.begins_with("Lote de esquina") or label.begins_with("Isla de césped") or label.begins_with("Terreno") or label.contains("Calzada en pendiente"):
			mesh.create_trimesh_collision()
		if label.begins_with("Andén") or label.begins_with("Bordillo circular") or label.begins_with("Terreno") \
				or label.contains("Calzada") or label.begins_with("Césped") or label.begins_with("Pasto"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crosswalk_ramps(roundabout)
	_home()
	_shop($D2, &"d2", Vector3(-22.7, 0, -14.0), 0.0)
	_shop($Ntronix, &"ntronix", Vector3(-17.5, 0, -25.8), PI * 0.5)
	_office($StartupOffice, "two_story_house", Vector3(21, BUILDING_FLOOR_HEIGHT - 0.115, -18), 0.0, false)
	_office($EnterpriseOffice, "three_story_luxury_building", Vector3(21.5, BUILDING_FLOOR_HEIGHT - 0.115, 24.6), PI, true)
	_remove($Parking)
	_parking(roundabout)
	var reset := Marker3D.new()
	reset.name = "PlayerReset"
	reset.position = Vector3(0, 0.48, 0)
	add_child(reset)
	_showcase()
	_wardrobe()
	_grass()
	_furnished_items = Node3D.new()
	_furnished_items.name = "FurnishedItems"
	add_child(_furnished_items)
	_batch_static_scene.call_deferred()


func _batch_static_scene() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	StaticMeshBatcher.batch(self, {
		"cell_size": BATCH_CELL_SIZE,
		# The wardrobe pages and the console are batched separately when rebuilt.
		# Stock must stay attached to the individual units so sold items vanish.
		"excluded_names": [&"WardrobeItems", &"WasteStationSpot", &"empty_shelf_d2", &"FurnishedItems"],
	})
	_watch_waste_station()


## The session mounts this console after the map is built and may replace it on a
## company-stage change. Bake it separately and rebuild that batch whenever the
## spot's children change.
func _watch_waste_station() -> void:
	_waste_spot = find_child("WasteStationSpot", true, false) as Marker3D
	if _waste_spot == null:
		return
	_waste_spot.child_entered_tree.connect(_on_waste_spot_child_added)
	_waste_spot.child_exiting_tree.connect(_on_waste_spot_child_removed)
	_waste_console_id = _find_waste_console_id()
	_queue_waste_rebatch()


func _on_waste_spot_child_added(child: Node) -> void:
	if not (child is Area3D):
		return
	_waste_console_id = child.get_instance_id()
	_queue_waste_rebatch()


func _on_waste_spot_child_removed(child: Node) -> void:
	if not (child is Area3D) or child.get_instance_id() != _waste_console_id:
		return
	_waste_console_id = 0
	_queue_waste_rebatch()


func _find_waste_console_id() -> int:
	if not is_instance_valid(_waste_spot):
		return 0
	for child in _waste_spot.get_children():
		if child is Area3D:
			return child.get_instance_id()
	return 0


func _waste_batch() -> Node:
	if not is_instance_valid(_waste_spot):
		return null
	for child in _waste_spot.get_children():
		if String(child.name).begins_with("StaticBatches"):
			return child
	return null


func _queue_waste_rebatch() -> void:
	if _waste_rebatch_queued:
		return
	_waste_rebatch_queued = true
	_rebatch_waste_station.call_deferred()


func _rebatch_waste_station() -> void:
	_waste_rebatch_queued = false
	if not is_inside_tree() or not is_instance_valid(_waste_spot):
		return
	var console_id := _find_waste_console_id()
	if console_id == _waste_batched_console_id and _waste_batch() != null:
		return
	var old_batch := _waste_batch()
	if old_batch != null:
		_waste_spot.remove_child(old_batch)
		old_batch.queue_free()
	_waste_batched_console_id = 0
	if console_id == 0:
		return
	StaticMeshBatcher.batch(_waste_spot, {"cell_size": 0.0})
	_waste_batched_console_id = console_id


func _grass() -> void:
	# A real volume on the flat lawn planes: the rounded roundabout island is
	# dense, the four corner lots get a dense band along the inner sidewalks and
	# a sparse cover inland. Exclusion rectangles keep blades out of buildings,
	# displays and the parking lot.
	var grass := GrassFieldScript.new()
	grass.name = "GrassField"
	grass.add_to_group(&"grass_field")
	grass.add_disc(Vector2.ZERO, GRASS_ISLAND_RADIUS, GRASS_ISLAND_Y, GRASS_ISLAND_DENSITY)
	var lots: Array[Rect2] = [
		Rect2(-39.0, 7.0, 32.0, 27.5),
		Rect2(-39.0, -34.5, 32.0, 27.5),
		Rect2(7.0, 7.0, 32.0, 27.5),
		Rect2(7.0, -34.5, 32.0, 27.5),
	]
	for lot in lots:
		grass.add_patch(lot.grow(-0.6), GRASS_LOT_Y, GRASS_LOT_DENSITY)
		var west := lot.get_center().x < 0.0
		var north := lot.get_center().y < 0.0
		var band_x := Rect2(
			lot.end.x - GRASS_BAND_DEPTH if west else lot.position.x,
			lot.position.y,
			GRASS_BAND_DEPTH,
			lot.size.y
		)
		var band_z := Rect2(
			lot.position.x,
			lot.end.y - GRASS_BAND_DEPTH if north else lot.position.y,
			lot.size.x,
			GRASS_BAND_DEPTH
		)
		grass.add_patch(band_x, GRASS_LOT_Y, GRASS_BAND_DENSITY)
		grass.add_patch(band_z, GRASS_LOT_Y, GRASS_BAND_DENSITY)
	for site: Node3D in [
		$House/single_story_house, $D2/d2, $Ntronix/ntronix,
		$StartupOffice/two_story_house, $EnterpriseOffice/three_story_luxury_building,
		$parking_lot, $ParkingAccess, $FurnitureDisplay, $WardrobeDisplay,
	]:
		var bounds := site.global_transform * _bounds(site)
		var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		grass.add_exclusion(footprint.grow(0.8))
	# The ring road cuts the inner corner of every lawn lot; only grow outside
	# its outer edge (measured at r = 16.6 on the roundabout mesh) while keeping
	# the island inside the ring.
	grass.add_exclusion_ring(Vector2.ZERO, 7.4, 16.6)
	add_child(grass)


func _home() -> void:
	var house := $House as Node3D
	house.position = Vector3(-21, BUILDING_FLOOR_HEIGHT - 0.115, 18)
	house.rotation.y = PI
	for child in house.get_children():
		if child.name not in [&"Furniture", &"CeilingLight", &"ShowerSlot"]:
			_remove(child)
	var shell := _model(house, "single_story_house", Vector3.ZERO)
	_building_shell(shell)
	_door(shell, "EntranceDoor", "Puerta de entrada")
	_entry_ramp(shell, 1.46, 0.67, 2.88, 0.115)
	var furniture := $House/Furniture as Node3D
	for child in furniture.get_children():
		if child.name not in [&"Desk", &"Bed", &"ConsoleStand"]:
			_remove(child)
	for fixture: Node3D in [furniture.get_node("Desk"), furniture.get_node("Bed"), furniture.get_node("ConsoleStand")]:
		fixture.position = Vector3(2.78, 0.40, -1.80) if fixture.name == &"Desk" else (Vector3(-2.55, 0.23, -1.49) if fixture.name == &"Bed" else Vector3(0.48, 0.31, -2.36))
		_hide_meshes(fixture)
	var desk := furniture.get_node("Desk") as Node3D
	desk.rotation.y = PI * -0.5
	_model(desk, "computer_desk", Vector3(0, -0.40, 0), 1.42)
	_model(desk, "laptop", Vector3(0, 0.37, 0), 0.36)
	_model(desk, "desk_lamp", Vector3(0.48, 0.37, 0.10), 0.17)
	_model(furniture, "single_bed", Vector3(-2.55, 0, -1.49), 1.06)
	_model(furniture, "two_tier_tv_stand", Vector3(0.48, 0, -2.36), 1.72)
	var console_spot := furniture.get_node("ConsoleStand/WasteStationSpot") as Marker3D
	console_spot.position.y = 0.295
	console_spot.rotation.y = -PI * 0.5
	_model(furniture, "monitor_without_stand", Vector3(0.48, 0.97, -2.61), 2.18)
	_tv_surface(furniture, Vector3(0.48, 1.653, -2.525), Vector2(2.11, 1.17), true)
	# A second assignable display above the desk makes the link testable.
	var desk_display := _model(furniture, "monitor_without_stand", Vector3(2.94, 0.88, -1.80), 1.02, -PI * 0.5)
	var desk_glass := _tv_surface(desk_display, Vector3(0, 0.32, 0.048), Vector2(0.99, 0.55), false)
	desk_glass.name = "DeskDisplaySurface"
	_model(furniture, "three_seat_sofa", Vector3(0.10, 0, 1.26), 1.62, PI)
	_model(furniture, "coffee_table", Vector3(0.05, 0, -0.17), 0.86)
	_model(furniture, "floor_lamp", Vector3(-2.80, 0, 1.68), 0.45)
	_model(furniture, "small_plant", Vector3(-0.39, 0.39, -0.11), 0.17)
	_model(furniture, "gaming_chair", Vector3(2.05, 0, -1.7), 0.55, -PI * 0.5)
	_model(furniture, "sawyers_poster", Vector3(-1.4, 1.22, -2.65), 0.67)
	_model(furniture, "token_guard_poster", Vector3(1.95, 1.32, -2.65), 0.60)
	$House/CeilingLight.position = Vector3(0, 2.56, -0.1)
	$Spawn.global_transform = house.global_transform * Transform3D(Basis(Vector3.UP, 0.19), Vector3(1.0, 0.21, 0.52))


func _shop(shop: Node3D, id: StringName, at: Vector3, angle: float) -> void:
	shop.position = at
	shop.rotation.y = angle
	for child in shop.get_children():
		_remove(child)
	var building := _model(shop, String(id), Vector3.ZERO, 12.0)
	var floor_mesh := building.find_child("Piso*", true, false) as MeshInstance3D
	var floor := building.global_transform.affine_inverse() * floor_mesh.global_transform * floor_mesh.get_aabb()
	building.position.y = BUILDING_FLOOR_HEIGHT - floor.end.y
	_building_shell(building)
	_door(building, "EntranceDoor", "Entrada principal", true)
	_entry_ramp(building, 0.0, 1.25, floor.end.z - 0.02, floor.end.y)
	var interior := Node3D.new()
	interior.name = "Interior"
	interior.position.y = floor.end.y
	building.add_child(interior)
	for x in [-3.2, 3.2]:
		var light := OmniLight3D.new()
		light.position = Vector3(x, 2.8, -0.45)
		light.omni_range = 8.0
		light.light_energy = 0.65
		interior.add_child(light)
	if id == &"d2":
		_stock_d2(interior)
	else:
		_stock_ntronix(interior)


func _office(office: Node3D, model: String, at: Vector3, angle: float, enterprise: bool) -> void:
	office.position = at
	office.rotation.y = angle
	for path in [^"Shell", ^"Stairs", ^"Partitions", ^"Facade"]:
		var old_section := office.get_node_or_null(path)
		if old_section != null:
			_remove(old_section)
	var building := _model(office, model, Vector3.ZERO)
	if enterprise:
		_open_stair_landing(building)
	_building_shell(building)
	var guards := StaticBody3D.new()
	guards.name = "StairGuards"
	building.add_child(guards)
	_door(building, "EntranceDoor", "Entrada del edificio" if enterprise else "Puerta de entrada")
	_entry_ramp(building, 0.0, 1.0 if enterprise else 0.69, 4.53 if enterprise else 3.45, 0.115)
	if enterprise:
		for floor in [2, 3]:
			for side in [1, 2]:
				_door(building, "BalconyDoor%d%d" % [floor, side], "Balcón piso %d lado %d" % [floor, side])
				var y := 3.5 if floor == 2 else 6.58
				var x := -4.4 if side == 1 else 1.31
				_walk_surface(building, _stair_quad(AABB(Vector3(x, 0, 0), Vector3(3.09, 0, 0)), 4.34, 4.52, y, y), "BalconyThreshold")
	else:
		_door(building, "BalconyDoor", "Puerta del balcón")
	var stair_faces := PackedVector3Array()
	var building_inverse := building.global_transform.affine_inverse()
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Escalera") and (label.contains("Descansillo") or label.contains("Losa inclinada")):
			var stairs := building_inverse * mesh.global_transform * mesh.get_aabb()
			if label.contains("Descansillo"):
				stair_faces.append_array(_stair_quad(stairs, stairs.position.z, stairs.end.z, stairs.end.y, stairs.end.y))
				_add_landing_rail(building, stairs)
				_stair_guard(guards, stairs.end.x - 0.028, stairs.position.z, stairs.end.z, stairs.end.y, stairs.end.y)
			elif label.contains("Losa inclinada"):
				var returning := label.ends_with("_001") or label.ends_with("_003")
				var bottom := stairs.position.y + STAIR_SLAB_DEPTH
				var top := stairs.end.y
				var near_y := bottom if returning else top
				var far_y := top if returning else bottom
				stair_faces.append_array(_stair_quad(stairs, stairs.position.z, stairs.end.z, near_y, far_y))
				for x in [stairs.position.x, stairs.end.x]:
					_stair_guard(guards, x, stairs.position.z, stairs.end.z, near_y, far_y)
				# Bridge the gap between the authored flight and the floor slab.
				var edge := top if returning else bottom
				stair_faces.append_array(_stair_quad(stairs, stairs.end.z, stairs.end.z + STAIR_FLOOR_GAP, edge, edge))
		elif _is_stair_rail(label):
			if not label.begins_with("Escalera"):
				_flat_stair_guard(guards, building_inverse * mesh.global_transform * mesh.get_aabb())
	_walk_surface(building, stair_faces, "AuthoredStairCollision")
	_align_office_gameplay(office, enterprise)


func _open_stair_landing(building: Node3D) -> void:
	# Keep a guard between the two flights. The lower flight here continues to floor 3.
	var guard := building.find_child("Hueco · Frente protegido", true, false) as MeshInstance3D
	var bounds := guard.get_aabb()
	guard.scale.y *= 0.30 / bounds.size.y
	var center := building.to_global(Vector3(-3.62, 4.50, 1.33))
	guard.global_position += center - guard.global_transform * bounds.get_center()


func _add_landing_rail(building: Node3D, landing: AABB) -> void:
	var x := landing.end.x - 0.028
	var z := landing.get_center().z
	var floor_y := landing.end.y
	var steel := Color("40494e")
	for height in [0.50, 1.0]:
		_sample_box(building, Vector3(0.054, 0.054, landing.size.z - 0.04),
			Vector3(x, floor_y + height, z), steel)
	_sample_box(building, Vector3(0.044, 1.0, 0.044), Vector3(x, floor_y + 0.50, z), steel)


func _is_stair_rail(label: String) -> bool:
	return label.begins_with("Escalera · Pasamanos") or label.begins_with("Descansillo · Baranda") \
		or label.begins_with("Descansillo · Pasamanos") or label.begins_with("Hueco · Baranda") \
		or label.begins_with("Hueco · Frente protegido")


func _flat_stair_guard(parent: StaticBody3D, rail: AABB) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(rail.size.x, 1.12, rail.size.z)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = rail.get_center() - Vector3.UP * 0.45
	parent.add_child(collision)


func _stair_guard(parent: StaticBody3D, x: float, z0: float, z1: float, y0: float, y1: float) -> void:
	# A continuous side prevents the capsule entering between the rails and treads.
	var points := PackedVector3Array()
	for side in [x - 0.027, x + 0.027]:
		points.append_array(PackedVector3Array([
			Vector3(side, y0 - 0.03, z0), Vector3(side, y1 - 0.03, z1),
			Vector3(side, y1 + 1.10, z1), Vector3(side, y0 + 1.10, z0),
		]))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	parent.add_child(collision)


func _building_shell(building: Node3D) -> void:
	var prefixes := ["Piso", "Entrepiso", "Losa", "Fachada", "Muro", "Vidrio", "Baranda", "Paneles de vidrio", "Rellano", "Voladizo", "Cristal lateral", "Cierre lateral", "Pasamanos", "Hueco", "Jambas", "Cubierta", "Cielorraso", "Techo"]
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if _is_stair_rail(label):
			continue
		if label.begins_with("Cubierta") or label.begins_with("Techo") or label.begins_with("Fachada") or label.begins_with("Muro"):
			_add_sun_occluder(mesh)
		if label.contains("Pasamanos") or label.contains("Baranda"):
			mesh.create_trimesh_collision()
			continue
		for prefix in prefixes:
			if label.begins_with(prefix):
				mesh.create_trimesh_collision()
				break


func _add_sun_occluder(mesh: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = SUN_OCCLUDER_LAYER
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var surface := mesh.mesh.create_trimesh_shape()
	surface.backface_collision = true
	collision.shape = surface
	body.add_child(collision)
	mesh.add_child(body)


func _door(building: Node3D, id: String, prefix: String, automatic := false) -> void:
	var player := building.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(player != null, "Missing animated model: " + String(building.name))
	if player == null:
		return
	var door := Door.new()
	door.name = id
	building.add_child(door)
	door.bind(player, prefix, automatic)


func _entry_ramp(building: Node3D, x: float, half_width: float, z: float, floor_y: float) -> void:
	var bounds := AABB(Vector3(x - half_width, 0, 0), Vector3(half_width * 2.0, 0, 0))
	var lawn := LAWN_HEIGHT - building.global_position.y
	_walk_surface(building, _stair_quad(bounds, z, z + 0.75, floor_y, lawn), "EntryRamp")


func _walk_surface(parent: Node3D, faces: PackedVector3Array, id: String) -> void:
	var collision := CollisionShape3D.new()
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(faces)
	collision.shape = surface
	var body := StaticBody3D.new()
	body.name = id
	body.add_child(collision)
	parent.add_child(body)


func _crosswalk_ramps(roundabout: Node3D) -> void:
	var pavement := roundabout.find_child("Andén de esquina", true, false) as MeshInstance3D
	var material := pavement.get_active_material(0)
	var crossing := AABB(Vector3(16.25, 0, 0), Vector3(1.90, 0, 0))
	for arm in 4:
		var ramp_root := Node3D.new()
		ramp_root.name = "CrosswalkRamps%d" % arm
		ramp_root.rotation.y = arm * PI * 0.5
		roundabout.add_child(ramp_root)
		var faces := _stair_quad(crossing, 4.75, 5.79, -0.02, 0.213)
		faces.append_array(_stair_quad(crossing, -5.79, -4.75, 0.213, -0.02))
		_paved_surface(ramp_root, faces, material)


func _paved_surface(parent: Node3D, faces: PackedVector3Array, material: Material) -> void:
	_walk_surface(parent, faces, "PavementCollision")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in faces:
		surface.add_vertex(vertex)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


func _stair_quad(bounds: AABB, z0: float, z1: float, y0: float, y1: float) -> PackedVector3Array:
	var a := Vector3(bounds.position.x, y0, z0)
	var b := Vector3(bounds.end.x, y0, z0)
	var c := Vector3(bounds.end.x, y1, z1)
	var d := Vector3(bounds.position.x, y1, z1)
	return PackedVector3Array([a, b, c, a, c, d])


func _align_office_gameplay(office: Node3D, enterprise: bool) -> void:
	var floor_heights := PackedFloat32Array([0.12, 3.50, 6.58] if enterprise else [0.12, 3.17])
	var scale_x := 0.59 if enterprise else 0.57
	var scale_z := 0.63 if enterprise else 0.55
	var center_z := 7.0 if enterprise else 5.95
	for group_name in [^"Rooms", ^"Lights", ^"StationSlots"]:
		for child: Node3D in office.get_node(group_name).get_children():
			var floor_index := int(String(child.name).substr(1, 1))
			var node := child.get_node("Volume") as Node3D if group_name == ^"Rooms" else child
			node.position = Vector3(node.position.x * scale_x, node.position.y - floor_index * 3.2 + floor_heights[floor_index], (node.position.z + center_z) * scale_z)
			if node is CollisionShape3D and node.shape is BoxShape3D:
				var room_shape := node.shape.duplicate() as BoxShape3D
				room_shape.size *= Vector3(scale_x, 1.0, scale_z)
				node.shape = room_shape


func _parking(roundabout: Node3D) -> void:
	var lot := _model(self, "parking_lot", Vector3(32.4, LAWN_HEIGHT, 19.7), 9.8, PI)
	var entrance := lot.find_child("Entrada ensanchada*", true, false) as MeshInstance3D
	var apron := entrance.global_transform * entrance.get_aabb()
	var pavement := roundabout.find_child("Plataforma vial", true, false) as MeshInstance3D
	var curb := roundabout.find_child("Andén de esquina_002", true, false) as MeshInstance3D
	var curb_edge := (curb.global_transform * curb.get_aabb()).position.z
	var access := Node3D.new()
	access.name = "ParkingAccess"
	add_child(access)
	var faces := _stair_quad(apron, curb_edge - 1.2, curb_edge, 0.004, 0.236)
	faces.append_array(_stair_quad(apron, curb_edge, apron.position.z + 0.06, 0.236, apron.position.y + 0.006))
	_paved_surface(access, faces, pavement.get_active_material(0))
	for mesh: MeshInstance3D in lot.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Plataforma") or label.begins_with("Entrada ensanchada") or label.begins_with("Bordillo") or label.begins_with("Cerramiento"):
			mesh.create_trimesh_collision()


func _stock_d2(interior: Node3D) -> void:
	for x in [-4.0, -1.85, 0.35]:
		_fixture(interior, "stocked_shelf_d2", Vector3(x, 0, -3.05), 1.75)
	_fixture(interior, "chest_cooler_d2", Vector3(3.15, 0, -3.05), 2.0)
	_fixture(interior, "double_sided_gondola_shelf_d2", Vector3(3.8, 0, -0.55), 2.15, PI * 0.5)
	var shelf := _model(interior, "empty_shelf_d2", Vector3(-4.9, 0, -0.50), 1.75, PI * 0.5)
	_stock_snack_shelf(shelf)
	_checkout(interior, Vector3(3.55, 0, 2.2))


func _stock_snack_shelf(shelf: Node3D) -> void:
	var shelf_inverse := shelf.global_transform.affine_inverse()
	var rows: Array[AABB] = []
	for mesh: MeshInstance3D in shelf.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Bandeja blanca"):
			rows.append(shelf_inverse * mesh.global_transform * mesh.get_aabb())
		if not label.begins_with("Precios impresos"):
			mesh.create_trimesh_collision()
	rows.sort_custom(func(a: AABB, b: AABB) -> bool: return a.end.y < b.end.y)
	for index in range(1, rows.size()):
		var row := rows[index]
		var chips := index <= 2
		var spacing := row.size.x / D2_UNITS_PER_ROW
		for i in D2_UNITS_PER_ROW:
			var at := Vector3(row.position.x + spacing * (i + 0.5), row.end.y + 0.002, row.end.z - 0.085)
			var unit := _model(shelf, "potato_chips" if chips else "speedmin", at, 0.195 if chips else 0.11)
			var target := _display_product(unit, &"d2", &"papas" if chips else &"speedmin", false)
			target.set_meta(&"d2_stock_unit", true)
			_d2_stock.append(target)


func take_d2_unit(target: WorldInteractable) -> void:
	_set_d2_unit_available(target, false)


func restock_d2(day: int) -> void:
	if day < _next_d2_restock:
		return
	_next_d2_restock = day + D2_RESTOCK_INTERVAL_DAYS
	for target in _d2_stock:
		_set_d2_unit_available(target, true)


func _set_d2_unit_available(target: WorldInteractable, available: bool) -> void:
	target.interaction_enabled = available
	target.collision_layer = 1 if available else 0
	(target.get_parent() as Node3D).visible = available


func _stock_ntronix(interior: Node3D) -> void:
	var rows := [
		[Vector3(-3.95, 0, 1.34), true, [
			[&"celular_nivel_2", "phone_tier2", 0.15], [&"celular_nivel_3", "phone_tier3", 0.15]]],
		[Vector3(-3.95, 0, -0.66), true, [
			[&"vaper_nivel_1", "vape_tier1", 0.10], [&"vaper_nivel_2", "vape_tier2", 0.10],
			[&"vaper_nivel_3", "vape_tier3", 0.10]]],
		[Vector3(-3.95, 0, -2.85), false, [
			[&"computer_basic_laptop", "laptop", 0.43], [&"computer_desktop", "desktop", 0.32],
			[&"computer_workstation", "workstation", 0.35], [&"computer_high_end_tower", "tower", 0.38]]],
		[Vector3(-0.85, 0, -2.85), false, [
			[&"wastestation", "waste_station", 0.36], [&"decoracion_planta", "small_plant", 0.25],
			[&"decoracion_escultura", "small_sculpture", 0.24]]],
	]
	for row in rows:
		var at: Vector3 = row[0]
		var podiums: bool = row[1]
		var items: Array = row[2]
		var table := _fixture(interior, "display_table", at, 2.28, 0.0, podiums)
		var height := _bounds(table).end.y - (0.045 if podiums else 0.0)
		for index in items.size():
			var item: Array = items[index]
			var x := (index - 1) * 0.70 if podiums else (index - (items.size() - 1) * 0.5) * 0.55
			var location := at + Vector3(x, height, 0.30 if podiums else 0.12)
			if item[1] in ["desktop", "workstation", "tower", "small_sculpture"]:
				_tech_sample(interior, item[0], item[1], location)
			else:
				var sample := _model(interior, item[1], location, item[2])
				_display_product(sample, &"ntronix", item[0])
				if item[1].begins_with("phone_"):
					sample.rotation.y = PI - 0.22
	var desk := _display_furniture(interior, &"escritorio", Vector3(3.4, 0, 0.38))
	_display_furniture(interior, &"decoracion_lampara", Vector3(3.85, _bounds(desk).end.y, 0.49))
	_display_furniture(interior, &"silla", Vector3(4.74, 0, 0.38))
	_display_furniture(interior, &"mesa_reuniones", Vector3(-0.10, 0, 0.10))
	_display_furniture(interior, &"decoracion_cuadro", Vector3(-1.6, 1.28, -3.97))
	var bathroom := make_furniture(interior, &"ducha", Vector3(3.48, 0, -2.6))
	_activate_bathroom(bathroom)
	var sample := Node3D.new()
	sample.name = "BathroomPrice"
	sample.position = Vector3(2.83, 1.02, -1.52)
	interior.add_child(sample)
	var sign_mesh := MeshInstance3D.new()
	var sign_box := BoxMesh.new()
	sign_box.size = Vector3(0.48, 0.19, 0.04)
	_materialize(sign_mesh, sign_box, Color("232c37"))
	sample.add_child(sign_mesh)
	_display_product(sample, &"ntronix", &"ducha")
	_checkout(interior, Vector3(3.5, 0, 2.83))


func _display_furniture(parent: Node3D, product: StringName, at: Vector3) -> Node3D:
	var display := make_furniture(parent, product, at)
	_display_product(display, &"ntronix", product)
	if product in [&"escritorio", &"silla", &"mesa_reuniones"]:
		_solid_furniture(display, product)
	return display


func can_furnish(product: StringName) -> bool:
	return FURNITURE.has(product) or product == &"decoracion_escultura"


func make_furniture(parent: Node3D, product: StringName, at: Vector3) -> Node3D:
	if product == &"decoracion_escultura":
		var sample := Node3D.new()
		parent.add_child(sample)
		sample.position = at
		_add_sculpture(sample)
		return sample
	var asset: Array = FURNITURE[product]
	var model := _model(parent, asset[0], at, asset[1])
	if product == &"mesa_reuniones":
		# Four 64 cm chairs per side, with a normal 75 cm tabletop height.
		model.get_child(0).scale = Vector3(3.60 / 2.80, 1.0, 1.18 / 1.10)
	return model


func mount_furniture(product: StringName, pose: Transform3D) -> Node3D:
	var model := make_furniture(_furnished_items, product, Vector3.ZERO)
	model.global_transform = pose
	if product == &"ducha":
		_activate_bathroom(model)
		var tray := model.find_child("shower_tray*", true, false) as MeshInstance3D
		if tray != null:
			var tray_bounds := model.global_transform.affine_inverse() * tray.global_transform * tray.get_aabb()
			var volume := AABB(tray_bounds.position + Vector3.UP * 0.72,
				Vector3(tray_bounds.size.x, 0.60, tray_bounds.size.z))
			_target(model, volume, &"use_furniture_shower", "Usar ducha", Vector3.ZERO)
	else:
		_solid_furniture(model, product)
	return model


func _solid_furniture(model: Node3D, product: StringName) -> void:
	if product == &"decoracion_cuadro":
		return
	var bounds := _bounds(model)
	var body := StaticBody3D.new()
	body.set_meta(&"furniture_surface", product)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	collider.position = bounds.get_center()
	collider.shape = shape
	body.add_child(collider)
	model.add_child(body)


func _display_product(display: Node3D, shop: StringName, id: StringName, show_price := true) -> WorldInteractable:
	var bounds := _bounds(display)
	var target := _target(display, bounds, &"shop_product", "", Vector3(0.21, 0.22, 0.16))
	target.add_to_group(&"playtest_shop_product")
	target.set_meta(&"shop_id", shop)
	target.set_meta(&"product_id", id)
	if not show_price:
		return target
	var price := Label3D.new()
	price.name = "Price"
	price.font_size = 20
	price.pixel_size = 0.0025
	price.outline_size = 8
	price.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	price.position = Vector3(0, bounds.end.y + 0.075, bounds.end.z + 0.02)
	target.add_child(price)
	return target


func _target(parent: Node3D, bounds: AABB, id: StringName, prompt: String, minimum: Vector3) -> WorldInteractable:
	var target := WorldInteractable.new()
	target.interactable_id = id
	target.prompt_text = prompt
	target.collision_mask = 0
	target.monitoring = false
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(minimum) + Vector3.ONE * 0.035
	hitbox.shape = shape
	hitbox.position = bounds.get_center()
	target.add_child(hitbox)
	parent.add_child(target)
	return target


func _fixture(parent: Node3D, model: String, at: Vector3, width: float, yaw := 0.0, podiums := true) -> Node3D:
	var fixture := _model(parent, model, at, width, yaw)
	if not podiums:
		_remove_podiums(fixture)
	var bounds := _bounds(fixture)
	var body := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	hitbox.shape = shape
	hitbox.position = bounds.get_center()
	body.add_child(hitbox)
	fixture.add_child(body)
	return fixture


func _remove_podiums(table: Node3D) -> void:
	for platform in table.find_children("Base de exhibición*", "MeshInstance3D", true, false):
		_remove(platform)


func _checkout(interior: Node3D, at: Vector3) -> void:
	var counter := _fixture(interior, "display_case", at, 1.70)
	_model(interior, "cash_register", at + Vector3(0.12, _bounds(counter).end.y, 0.0), 0.40)


func _tech_sample(interior: Node3D, id: StringName, model: String, at: Vector3) -> void:
	var sample := Node3D.new()
	sample.name = model
	sample.position = at
	interior.add_child(sample)
	if model == "small_sculpture":
		_add_sculpture(sample)
	else:
		var width := 0.37 if model == "tower" else 0.29
		var height := 0.53 if model == "tower" else (0.45 if model == "workstation" else 0.35)
		_sample_box(sample, Vector3(width, height, 0.31), Vector3(0, height * 0.5, 0), Color("242934"))
		_sample_box(sample, Vector3(width - 0.026, height - 0.035, 0.025), Vector3(0, height * 0.5, 0.16), Color("373e49"))
		for row in 5:
			_sample_box(sample, Vector3(width * 0.70, 0.009, 0.006), Vector3(0, 0.07 + 0.027 * row, 0.177), Color("181b22"))
		_sample_box(sample, Vector3(0.036, 0.012, 0.007), Vector3(width * 0.27, height - 0.065, 0.177), Color("2ce79c") if model == "tower" else Color("6297cf"))
	_display_product(sample, &"ntronix", id)


func _sample_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	_materialize(mesh, box, color)
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _materialize(mesh: MeshInstance3D, geometry: Mesh, color: Color) -> void:
	mesh.mesh = geometry
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.71
	mesh.material_override = material


func _add_sculpture(parent: Node3D) -> void:
	var sculpture := SphereMesh.new()
	sculpture.radius = 0.115
	sculpture.height = 0.25
	sculpture.radial_segments = 5
	sculpture.rings = 2
	var mesh := MeshInstance3D.new()
	_materialize(mesh, sculpture, Color("aa713e"))
	mesh.position.y = 0.125
	parent.add_child(mesh)


func _bathroom(parent: Node3D, at: Vector3, width: float) -> void:
	_activate_bathroom(_model(parent, "prefab_bathroom", at, width))


func _activate_bathroom(bathroom: Node3D) -> void:
	for mesh: MeshInstance3D in bathroom.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("wall_") or label.begins_with("entry_") or label.begins_with("floor_pan") or label.begins_with("shower_tray") or label.begins_with("screen_glass") or label.begins_with("vanity_cabinet") or label.begins_with("toilet_bowl"):
			mesh.create_trimesh_collision()
	_door(bathroom, "BathroomDoor", "sliding_door")
	var floor_mesh := bathroom.find_child("floor_pan", true, false) as MeshInstance3D
	var floor := bathroom.global_transform.affine_inverse() * floor_mesh.global_transform * floor_mesh.get_aabb()
	var bounds := AABB(Vector3(0.0, 0, 0), Vector3(floor.size.x * 0.48, 0, 0))
	_walk_surface(bathroom, _stair_quad(bounds, floor.end.z - 0.02, floor.end.z + 0.34, floor.end.y, 0.0), "EntryRamp")


func _showcase() -> void:
	var furniture := Node3D.new()
	furniture.name = "FurnitureDisplay"
	furniture.position = Vector3(-27, LAWN_HEIGHT, 28)
	add_child(furniture)
	_bathroom(furniture, Vector3(-3.3, 0, -1.6), 2.50)
	for entry in [["double_bed", 0.1, -0.6, 1.67],
		["one_seat_sofa", 2.15, -0.6, 0.86], ["pouf", 3.10, -0.6, 0.58],
		["tall_plant", 3.8, 2.25, 0.57]]:
		_model(furniture, entry[0], Vector3(entry[1], 0, entry[2]), entry[3])
	make_furniture(furniture, &"mesa_reuniones", Vector3(1.2, 0, 2.2))
	for side in [-1.0, 1.0]:
		for seat in 4:
			var chair := make_furniture(furniture, &"silla", Vector3(1.2 + (seat - 1.5) * 0.82, 0, 2.2 + side))
			chair.rotation.y = PI if side > 0.0 else 0.0
	_model(furniture, "female_character", Vector3(-1.0, 0, 2.2))
	_model(furniture, "male_character", Vector3(-2.0, 0, 2.2))
	_model(furniture, "robot_workflow_poster", Vector3(-1.0, 0.3, 3.5), 0.70)
	_model(furniture, "saltman_vs_husk_poster", Vector3(-2.0, 0.3, 3.5), 0.70)


func _wardrobe() -> void:
	var files: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "wardrobe/models.json"))
	if not files is Array or files.is_empty():
		return
	_wardrobe_names = PackedStringArray(files)
	var stand := Node3D.new()
	stand.name = "WardrobeDisplay"
	stand.position = Vector3(-25, 0.22, 36)
	add_child(stand)
	for z in [0.0, 1.70]:
		var table := _model(stand, "display_table", Vector3(0, 0, z), 5.2)
		_remove_podiums(table)
		_wardrobe_surface_y = _bounds(table).end.y
	_wardrobe_items = Node3D.new()
	_wardrobe_items.name = "WardrobeItems"
	stand.add_child(_wardrobe_items)
	_wardrobe_label = Label3D.new()
	_wardrobe_label.position = Vector3(0, 2.7, -0.25)
	_wardrobe_label.rotation.y = PI
	_wardrobe_label.pixel_size = 0.009
	_wardrobe_label.outline_size = 10
	stand.add_child(_wardrobe_label)
	cycle_wardrobe(0)


func cycle_wardrobe(step: int) -> void:
	if _wardrobe_names.is_empty():
		return
	var pages := ceili(float(_wardrobe_names.size()) / WARDROBE_PAGE_SIZE)
	_wardrobe_page = posmod(_wardrobe_page + step, pages)
	for node in _wardrobe_items.get_children():
		_remove(node)
	_wardrobe_label.text = "VESTUARIO · %d/%d\nJ y K para cambiar de página" % [_wardrobe_page + 1, pages]
	var first := _wardrobe_page * WARDROBE_PAGE_SIZE
	for index in range(first, mini(first + WARDROBE_PAGE_SIZE, _wardrobe_names.size())):
		var slot := index - first
		var name := _wardrobe_names[index].get_basename()
		var position_on_stand := Vector3((slot % 4 - 1.5) * 1.25, _wardrobe_surface_y, 1.7 if slot >= 4 else 0.0)
		var model := _model(_wardrobe_items, "wardrobe/" + name, position_on_stand, 0.0, PI)
		var bounds := _bounds(model)
		if bounds.has_volume():
			var fit := 0.63 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
			model.scale = Vector3.ONE * fit
			model.position -= model.basis * Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
		var tag := Label3D.new()
		tag.text = name.get_slice("__", name.get_slice_count("__") - 1).replace("_", " ").capitalize()
		tag.font_size = 23
		tag.pixel_size = 0.0040
		tag.rotation.y = PI
		tag.position = position_on_stand + Vector3(0, -0.14, -0.45)
		_wardrobe_items.add_child(tag)
	StaticMeshBatcher.batch(_wardrobe_items, {"cell_size": 0.0})


func _model(parent: Node3D, model: String, at: Vector3, width: float = 0.0, angle: float = 0.0) -> Node3D:
	var packed := load(ASSETS + model + ".glb") as PackedScene
	var holder := Node3D.new()
	holder.name = model.get_file()
	parent.add_child(holder)
	holder.position = at
	holder.rotation.y = angle
	var imported := packed.instantiate() as Node3D
	holder.add_child(imported)
	if width > 0:
		var bounds := _bounds(holder)
		if bounds.size.x > 0.01:
			var fit := width / bounds.size.x
			imported.scale *= fit
			imported.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit
	return holder


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var inverse := node.global_transform.affine_inverse()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		box = box.merge(piece) if box.has_volume() else piece
	return box


func _tv_surface(parent: Node3D, position_on_wall: Vector3, panel_size: Vector2, primary: bool) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = panel_size
	display.mesh = quad
	var off := StandardMaterial3D.new()
	off.albedo_color = Color("121923")
	display.material_override = off
	display.position = position_on_wall
	display.add_to_group(&"waste_display_surface")
	display.set_meta(&"default_waste_display", primary)
	parent.add_child(display)
	var target := WorldInteractable.new()
	target.interactable_id = &"waste_display"
	target.prompt_text = "T · Asignar a la Waste Station"
	target.monitoring = false
	target.collision_mask = 0
	var cover := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(panel_size.x, panel_size.y, 0.04)
	cover.shape = shape
	target.add_child(cover)
	display.add_child(target)
	return display


func _hide_meshes(node: Node) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		child.hide()
	for child in node.get_children(true):
		if child is MeshInstance3D:
			child.hide()


func _remove(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.queue_free()
