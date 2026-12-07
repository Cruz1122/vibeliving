extends Node3D

const StaticMeshBatcher := preload("res://game/world/performance/static_mesh_batcher.gd")
const GrassFieldScript := preload("res://game/world/visuals/grass_field.gd")
const HillsideTerrain := preload("res://game/world/environment/hillside_terrain.gd")
const CanyonRimScene := preload("res://game/world/environment/canyon_rim.tscn")
const RoadWorksScript := preload("res://game/world/environment/road_works.gd")
const MeadowForestScript := preload("res://game/world/environment/meadow_forest.gd")
const ASSETS := "res://game/world/environment/playtest_assets/"
const WARDROBE_PAGE_SIZE := 8
const STAIR_SLAB_DEPTH := 0.12
const STAIR_FLOOR_GAP := 0.105
const SUN_OCCLUDER_LAYER := 1 << 1
const BATCH_CELL_SIZE := 32.0
const GRASS_ISLAND_RADIUS := 6.9
const GRASS_ISLAND_Y := 0.386
const GRASS_LOT_Y := 0.226
const GRASS_BAND_DEPTH := 2.5
const GRASS_ISLAND_DENSITY := 14.0
const GRASS_BAND_DENSITY := 9.0
const GRASS_LOT_DENSITY := 2.2
## Roundabout meshes the player can stand on; each gets trimesh collision so the
## visible surface and the walkable one are the same height.
const WALKABLE_PREFIXES: Array[String] = [
	"Andén", "Bordillo circular", "Terreno", "Ladera", "Lote", "Isla", "Transición",
	"Enlace", "Remate", "Plataforma", "Salida norte · Andén", "Salida norte · Calzada",
]
## How far a trunk base sinks into the slope so no gap shows on the uphill side.
const TREE_BURY := 0.12
## Plan-view footprints of every building, display and the parking lot: grass and trees keep out.
const FOOTPRINTS: Array[Rect2] = [
	Rect2(-24.8, -27.0, 13.6, 10.2),
	Rect2(11.2, -27.0, 13.6, 10.2),
	Rect2(-24.8, 14.5, 7.6, 7.3),
	Rect2(12.5, 8.8, 9.0, 8.4),
	Rect2(26.3, 26.2, 11.2, 8.3),
	Rect2(15.5, -11.5, 7.0, 4.3),
	Rect2(-23.2, -11.2, 7.2, 4.0),
	Rect2(-31.75, 25.0, 9.2, 6.6),
	Rect2(-33.0, -35.0, 18.0, 9.6),
]
## Trees stay this far from roads, sidewalks included, and from every footprint.
## The wardrobe stand sits below the lawn lots, so the grass never needed to avoid it.
const BUILDING_MODELS: Array[String] = [
	"single_story_house", "two_story_house", "three_story_luxury_building", "parking_lot", "d2", "ntronix",
]
const WARDROBE_FOOTPRINT := Rect2(-28.0, 34.0, 6.0, 5.0)
const TREE_ROAD_MARGIN := 3.0
const TREE_BUILDING_MARGIN := 4.0
const ROAD_HALF_WIDTH_WITH_SIDEWALK := 7.0
const ROAD_ARM_END := 34.5
const ROUNDABOUT_TREE_RADIUS := 16.6 + 3.4
const TREE_SPAWN_RADIUS := 6.0
const TREE_TARGET_RADIUS := 5.0
const TREE_DOOR_PATH_HALF_WIDTH := 3.0
const SLAB_TOP := -1.52
const SLAB_CENTER_Y := -1.77
const TREE_SEAM_MARGIN := 2.0
var _wardrobe_names := PackedStringArray()
var _wardrobe_page := 0
var _wardrobe_items: Node3D
var _wardrobe_label: Label3D
var _waste_spot: Marker3D
var _waste_console_id := 0
var _waste_batched_console_id := 0
var _waste_rebatch_queued := false


func _ready() -> void:
	for path in [^"Ground", ^"StreetProps", ^"Boundary", ^"NeighborhoodShop", ^"CompanyDoors"]:
		_remove(get_node(path))
	var terrain := StaticBody3D.new()
	terrain.name = "PlaytestGround"
	add_child(terrain)
	var slab := BoxShape3D.new()
	slab.size = Vector3(280, 0.5, 300)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = slab
	# Below the deepest meadow hollow, so the invisible safety slab never shows as a floor over relief.
	floor_shape.position.y = SLAB_CENTER_Y
	terrain.add_child(floor_shape)
	var roundabout := _model(self, "roundabout", Vector3.ZERO)
	HillsideTerrain.reshape(roundabout, Rect2(CanyonRim.CENTER - CanyonRim.CONTENT_HALF_SIZE, CanyonRim.CONTENT_HALF_SIZE * 2.0))
	var lawn := load("res://game/world/visuals/lawn_ground.tres") as Material
	var ground := _ground_meshes(roundabout)
	var hill_tree_sites := PackedVector3Array()
	for mesh: MeshInstance3D in roundabout.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Tronco"):
			var tree_bounds := mesh.global_transform * mesh.get_aabb()
			if tree_bounds.position.y > 1.0 and tree_bounds.get_center().z < -36.0:
				hill_tree_sites.append(Vector3(tree_bounds.get_center().x, tree_bounds.position.y, tree_bounds.get_center().z))
		if label.begins_with("Tronco") or label.begins_with("Copa facetada") or label.begins_with("Mata baja"):
			_remove(mesh)
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material == null:
				continue
			if material.resource_name.contains("Césped") or material.resource_name.contains("Pasto") \
					or material.resource_name.contains("Terreno") or label.begins_with("Terreno"):
				mesh.set_surface_override_material(surface, lawn)
		if _is_walkable(label):
			mesh.create_trimesh_collision()
		if label.begins_with("Andén") or label.begins_with("Bordillo circular") or label.begins_with("Terreno") \
				or label.contains("Calzada") or label.begins_with("Césped") or label.begins_with("Pasto"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var canyon := CanyonRimScene.instantiate()
	canyon.name = "CanyonRim"
	canyon.call("set_hill_tree_sites", _ground_sites(ground, hill_tree_sites))
	add_child(canyon)
	var road_works := RoadWorksScript.new() as Node3D
	road_works.name = "RoadWorks"
	add_child(road_works)
	_grass()
	_home()
	_shop($D2, "d2", Vector3(-18, 0, -17), 12.0)
	_shop($Ntronix, "ntronix", Vector3(18, 0, -17), 12.0)
	_office($StartupOffice, "two_story_house", Vector3(17, 0.095, 13), PI, false)
	_office($EnterpriseOffice, "three_story_luxury_building", Vector3(32, 0.095, 34), -PI * 0.5, true)
	_remove($Parking)
	_model(self, "parking_lot", Vector3(-24, 0.23, -34), 17.0)
	_showcase()
	_wardrobe()
	_meadow_forest(ground, canyon as CanyonRim)
	# Deferred so the session mounts the waste station model (added after
	# _mount_world) before the static pass runs.
	_batch_static_scene.call_deferred()


func _is_walkable(label: String) -> bool:
	for prefix in WALKABLE_PREFIXES:
		if label.begins_with(prefix):
			return true
	return label.contains("Calzada en pendiente")


## Re-seats the hillside tree sites on the rebuilt ground: the reshaped hillside
## no longer matches the heights the exported trunks stood on. Sites are consumed
## by the canyon forest, which plants a tree 0.03 m above each site.
func _ground_sites(ground: Array[TriangleMesh], sites: PackedVector3Array) -> PackedVector3Array:
	var grounded := PackedVector3Array()
	for site in sites:
		var top := _ground_height(ground, Vector2(site.x, site.z))
		if top != -INF:
			grounded.append(Vector3(site.x, top - TREE_BURY, site.z))
	return grounded


## Triangle meshes of every surface the player can stand on, taken before static batching merges them.
func _ground_meshes(roundabout: Node3D) -> Array[TriangleMesh]:
	var ground: Array[TriangleMesh] = []
	for mesh: MeshInstance3D in roundabout.find_children("*", "MeshInstance3D", true, false):
		if _is_walkable(String(mesh.name)):
			ground.append(mesh.mesh.generate_triangle_mesh())
	return ground


## Plants the meadow forest once the buildings, spawn and targets are in place.
func _meadow_forest(ground: Array[TriangleMesh], canyon: CanyonRim) -> void:
	var rects: Array[Rect2] = []
	var reach := ROAD_HALF_WIDTH_WITH_SIDEWALK + TREE_ROAD_MARGIN
	var length := ROAD_ARM_END + reach + 2.0
	rects.append(Rect2(-reach, -length, reach * 2.0, length * 2.0))
	rects.append(Rect2(-length, -reach, length * 2.0, reach * 2.0))
	for footprint in FOOTPRINTS:
		rects.append(footprint.grow(TREE_BUILDING_MARGIN))
	rects.append(WARDROBE_FOOTPRINT.grow(TREE_BUILDING_MARGIN))
	# The grass footprints are hand-measured and the enterprise tower is taller than its entry;
	# measure the placed models so trees never rely on that list being complete.
	for model in BUILDING_MODELS:
		var holder := find_child(model, true, false) as Node3D
		if holder != null:
			rects.append(_world_footprint(holder).grow(TREE_BUILDING_MARGIN))
	var discs := PackedVector3Array([Vector3(0.0, 0.0, ROUNDABOUT_TREE_RADIUS)])
	var spawn := get_node_or_null("Spawn") as Node3D
	if spawn != null:
		discs.append(Vector3(spawn.global_position.x, spawn.global_position.z, TREE_SPAWN_RADIUS))
	for target in get_tree().get_nodes_in_group(&"world_interaction_target"):
		var at := (target as Node3D).global_position
		discs.append(Vector3(at.x, at.z, TREE_TARGET_RADIUS))
		var kind := String(target.get_meta(&"interactable_id", &""))
		if kind.begins_with("door_") or kind.begins_with("shop_"):
			# Keep the walk from a door to the nearest road clear.
			var to_horizontal_road := absf(at.z) < absf(at.x)
			var path := Rect2(at.x - TREE_DOOR_PATH_HALF_WIDTH, minf(at.z, 0.0), TREE_DOOR_PATH_HALF_WIDTH * 2.0, absf(at.z)) \
				if to_horizontal_road else Rect2(minf(at.x, 0.0), at.z - TREE_DOOR_PATH_HALF_WIDTH, absf(at.x), TREE_DOOR_PATH_HALF_WIDTH * 2.0)
			rects.append(path)
	var forest := MeadowForestScript.new() as Node3D
	forest.name = "MeadowForest"
	add_child(forest)
	forest.call("plant", rects, discs, func(point: Vector2) -> float: return _meadow_height(ground, canyon, point))


func _world_footprint(node: Node3D) -> Rect2:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := mesh.global_transform * mesh.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Walkable height, else the canyon meadow's, else the safety slab under the content rectangle.
func _meadow_height(ground: Array[TriangleMesh], canyon: CanyonRim, point: Vector2) -> float:
	var content := Rect2(CanyonRim.CENTER - CanyonRim.CONTENT_HALF_SIZE, CanyonRim.CONTENT_HALF_SIZE * 2.0)
	# The seam where the map meets the canyon meadow stays clear so its flushness stays checkable.
	if content.grow(TREE_SEAM_MARGIN).has_point(point) and not content.grow(-TREE_SEAM_MARGIN).has_point(point):
		return NAN
	var top := _ground_height(ground, point)
	if top != -INF:
		return top
	var rim := canyon.sample_surface_height(point)
	return SLAB_TOP if is_nan(rim) and content.has_point(point) else rim


func _ground_height(ground: Array[TriangleMesh], point: Vector2) -> float:
	var top := -INF
	for triangles in ground:
		var hit := triangles.intersect_ray(Vector3(point.x, 1000.0, point.y), Vector3.DOWN)
		if not hit.is_empty():
			top = maxf(top, hit["position"].y)
	return top


func _batch_static_scene() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	StaticMeshBatcher.batch(self, {
		"cell_size": BATCH_CELL_SIZE,
		# The wardrobe pages and the session-mounted waste station are rebuilt at
		# runtime; bake them in their own subtrees so a replacement cannot leave
		# ghost geometry behind.
		"excluded_names": [&"WardrobeItems", &"WasteStationSpot", &"CanyonRim", &"RoadWorks", &"MeadowForest"],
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
	for footprint in FOOTPRINTS:
		grass.add_exclusion(footprint)
	# The ring road cuts the inner corner of every lawn lot; only grow outside
	# its outer edge (measured at r = 16.6 on the roundabout mesh) while keeping
	# the island inside the ring.
	grass.add_exclusion_ring(Vector2.ZERO, 7.4, 16.6)
	add_child(grass)


func _home() -> void:
	var house := $House as Node3D
	house.position = Vector3(-21, 0.22, 18)
	for child in house.get_children():
		if child.name not in [&"Furniture", &"CeilingLight", &"ShowerSlot"]:
			_remove(child)
	var shell := _model(house, "single_story_house", Vector3.ZERO)
	for mesh: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Puerta de entrada"):
			mesh.hide()
		elif label.begins_with("Piso") or label.begins_with("Fachada") or label.begins_with("Muro") or label.begins_with("Escalón"):
			mesh.create_trimesh_collision()
		elif label.begins_with("Cubierta"):
			_add_sun_occluder(mesh)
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


func _shop(shop: Node3D, model: String, at: Vector3, width: float) -> void:
	shop.position = at
	shop.rotation.y = 0
	for child: Node3D in shop.get_children():
		_hide_meshes(child)
		if child is Label3D:
			child.hide()
	var facade := _model(shop, model, Vector3(0, 0, -4.78), width)
	for mesh: MeshInstance3D in facade.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Cubierta") or label.begins_with("Fachada") or label.begins_with("Muro"):
			_add_sun_occluder(mesh)
	var door := shop.get_node("Door") as Node3D
	door.position.z = facade.position.z + 4.5


func _office(office: Node3D, model: String, at: Vector3, angle: float, enterprise: bool) -> void:
	office.position = at
	office.rotation.y = angle
	for path in [^"Shell", ^"Stairs", ^"Partitions", ^"Facade"]:
		var old_section := office.get_node_or_null(path)
		if old_section != null:
			_remove(old_section)
	var building := _model(office, model, Vector3.ZERO)
	var stair_faces := PackedVector3Array()
	var building_inverse := building.global_transform.affine_inverse()
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Puerta de entrada") or label.begins_with("Entrada del edificio"):
			var leaf_bounds := building_inverse * mesh.global_transform * mesh.get_aabb()
			var right_leaf := enterprise and leaf_bounds.get_center().x > 0.0
			var hinge_x := 0.85 if right_leaf else (-0.85 if enterprise else -0.48)
			var hinge := Vector3(hinge_x, 0, 4.445 if enterprise else 3.37)
			var rotation := Basis(Vector3.UP, deg_to_rad(-100.0 if right_leaf else 100.0))
			var opened := Transform3D(rotation, hinge - rotation * hinge)
			mesh.global_transform = building.global_transform * opened * building_inverse * mesh.global_transform
		elif label.begins_with("Escalera"):
			var stairs := building_inverse * mesh.global_transform * mesh.get_aabb()
			if label.contains("Descansillo"):
				stair_faces.append_array(_stair_quad(stairs, stairs.position.z, stairs.end.z, stairs.end.y, stairs.end.y))
			elif label.contains("Losa inclinada"):
				var returning := label.ends_with("_001") or label.ends_with("_003")
				var bottom := stairs.position.y + STAIR_SLAB_DEPTH
				var top := stairs.end.y
				stair_faces.append_array(_stair_quad(stairs, stairs.position.z, stairs.end.z, bottom if returning else top, top if returning else bottom))
				# Bridge the gap between the authored flight and the floor slab.
				var edge := top if returning else bottom
				stair_faces.append_array(_stair_quad(stairs, stairs.end.z, stairs.end.z + STAIR_FLOOR_GAP, edge, edge))
		elif label.begins_with("Piso") or label.begins_with("Entrepiso") or label.begins_with("Losa") or label.begins_with("Muro") or label.begins_with("Fachada") or label.begins_with("Vidrio") or label.begins_with("Baranda") or label.begins_with("Paneles de vidrio") or label.begins_with("Rellano") or label.begins_with("Voladizo") or label.contains("Vidrio móvil"):
			mesh.create_trimesh_collision()
		elif label.begins_with("Cubierta") or label.begins_with("Techo desmontable"):
			_add_sun_occluder(mesh)
	var collision := CollisionShape3D.new()
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(stair_faces)
	collision.shape = surface
	var stairs_body := StaticBody3D.new()
	stairs_body.name = "AuthoredStairCollision"
	stairs_body.add_child(collision)
	building.add_child(stairs_body)
	_align_office_gameplay(office, enterprise)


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


func _showcase() -> void:
	var tech := Node3D.new()
	tech.name = "TechnologyDisplay"
	tech.position = Vector3(19, 0.22, -10)
	add_child(tech)
	var names := [&"phone_tier1", &"phone_tier2", &"phone_tier3", &"vape_tier1", &"vape_tier2", &"vape_tier3",
		&"laptop", &"laptop_tier2", &"laptop_tier3", &"laptop_tier4_behemoth", &"monitor"]
	for z in [0.0, 1.30]:
		for x in [-1.45, 1.45]:
			_model(tech, "display_table", Vector3(x, 0, z), 2.50)
	for i in names.size():
		var x := fmod(i, 6) * 0.89 - 2.23
		var z := 1.30 if i >= 6 else 0.0
		_model(tech, names[i], Vector3(x, 0.91, z), 0.21 if i < 6 else 0.50)
	var market := Node3D.new()
	market.position = Vector3(-20, 0.22, -10)
	add_child(market)
	_model(market, "stocked_shelf_d2", Vector3(-2, 0, 0), 1.3)
	_model(market, "empty_shelf_d2", Vector3(-0.4, 0, 0), 1.3)
	_model(market, "double_sided_gondola_shelf_d2", Vector3(1.2, 0, 0), 1.25)
	_model(market, "chest_cooler_d2", Vector3(2.65, 0, 0), 1.2)
	_model(market, "display_case", Vector3(-0.7, 0, 1.65), 1.40)
	_model(market, "cash_register", Vector3(-0.5, 0.95, 1.65), 0.36)
	_model(market, "potato_chips", Vector3(-0.93, 0.95, 1.65), 0.15)
	_model(market, "speedmin", Vector3(-1.13, 0.95, 1.65), 0.10)
	var furniture := Node3D.new()
	furniture.name = "FurnitureDisplay"
	furniture.position = Vector3(-27, 0.22, 28)
	add_child(furniture)
	for entry in [["prefab_bathroom", -3.3, -1.6, 2.75], ["double_bed", 0.1, -0.6, 1.67],
		["one_seat_sofa", 2.15, -0.6, 0.86], ["pouf", 3.10, -0.6, 0.58], ["office_chair", 4.1, -0.6, 0.55],
		["oval_conference_table", 1.1, 2.0, 2.10], ["tall_plant", 3.5, 2.0, 0.57]]:
		_model(furniture, entry[0], Vector3(entry[1], 0, entry[2]), entry[3])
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
		_model(stand, "display_table", Vector3(0, 0, z), 5.2)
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
		var position_on_stand := Vector3((slot % 4 - 1.5) * 1.25, 1.88, 1.7 if slot >= 4 else 0.0)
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
