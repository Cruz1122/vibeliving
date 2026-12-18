extends Node3D

signal door_motion(opened: bool, position: Vector3, kind: StringName)
signal interior_visibility_changed(building_id: StringName, is_visible: bool)
## The map finished building: in its _ready(), or frames later when the build is paced.
signal built
## A paced build reached [param share] (0-1) of its usual time. Only while it is paced.
signal build_advanced(share: float)
## The static pass merged the finished map (the last step of a load).
signal batched

const StaticMeshBatcher := preload("res://game/world/performance/static_mesh_batcher.gd")
const CoplanarParts := preload("res://game/world/visuals/coplanar_parts.gd")
const GrassFieldScript := preload("res://game/world/visuals/grass_field.gd")
const HillsideTerrain := preload("res://game/world/environment/hillside_terrain.gd")
const CanyonRimScene := preload("res://game/world/environment/canyon_rim.tscn")
const RoadWorksScript := preload("res://game/world/environment/road_works.gd")
const MeadowForestScript := preload("res://game/world/environment/meadow_forest.gd")
const Pedestrian := preload("res://game/world/characters/mannequins/mannequin_pedestrian.gd")
const PedestrianNetwork := preload("res://game/world/characters/mannequins/pedestrian_network.gd")
const Attention := preload("res://game/world/characters/npc_attention.gd")
const Interactable := preload("res://game/core/interaction/world_interactable.gd")
const Mannequin := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const NightEmissiveScript := preload("res://game/world/visuals/night_emissive.gd")
const D2DrinkCooler := preload("res://game/world/furnishings/stores/d2_drink_cooler.gd")
const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")
## Office walk graphs kept at once (see _office_walk_graph).
const MAX_OFFICE_WALK_GRAPHS := 8
const StartupTrace := preload("res://game/core/startup_trace.gd")
const RenderLayers := preload("res://game/core/rendering/render_layers.gd")
const SHOP_UNIFORMS := {
	&"shop_d2": {
		"male": preload("res://game/world/characters/mannequins/uniforms/d2_male.png"),
		"female": preload("res://game/world/characters/mannequins/uniforms/d2_female.png"),
	},
	&"shop_ntronix": {
		"male": preload("res://game/world/characters/mannequins/uniforms/ntronix_male.png"),
		"female": preload("res://game/world/characters/mannequins/uniforms/ntronix_female.png"),
	},
}
## The named vendor behind each counter (docs/design/characters/README.md,
## game/content/characters/vendors/). Fixed looks, so the same person attends
## every run and every stage; the counter spawns them unconditionally, with no
## purchase, hire or stage gate. The world may not load content resources, so
## the vendor id is the link a test checks against the characters catalog.
const SHOP_VENDORS := {
	# Rosaura Prieto: braided hair, skirt as in her reference model (employee_f2).
	&"shop_d2": {"vendor_id": &"vendor_d2", "display_name": "Rosaura Prieto",
		"look": {"sex": "female", "top": 1, "bottom": 9, "hair": 6, "glasses": 0, "shoes": 1, "skin": 4}},
	# Mateo Galindo: short flat-top hair and dark jeans (employee_m1, dark palette).
	&"shop_ntronix": {"vendor_id": &"vendor_ntronix", "display_name": "Mateo Galindo",
		"look": {"sex": "male", "top": 1, "bottom": 2, "hair": 5, "glasses": 0, "shoes": 1, "skin": 2}},
}
const ASSETS := "res://game/world/environment/playtest_assets/"
const STAIR_SLAB_DEPTH := 0.12
const STAIR_FLOOR_GAP := 0.105
const LaptopRgb := preload("res://game/world/visuals/laptop_rgb.gd")
const StreetLampBank := preload("res://game/world/visuals/street_lamp_bank.gd")
const BuildingRoomScript := preload("res://game/world/buildings/building_room.gd")
const BATCH_CELL_SIZE := 48.0
const FURNITURE_BATCH_CELL_SIZE := 16.0
## Show an interior within this distance of its building bounds. Keep it visible
## until it is six metres farther away to avoid flicker near the show threshold.
const INTERIOR_CULL_DISTANCE := 26.0
const INTERIOR_CULL_HYSTERESIS := 6.0
const INTERIOR_CULL_INTERVAL := 0.1
const BUILDING_PATH_TO_ID := {
	^"House": &"house",
	^"StartupOffice": &"startup",
	^"EnterpriseOffice": &"enterprise",
}

class InteriorEntry extends RefCounted:
	var holder: Node3D
	var extra_nodes: Array[Node3D] = []
	var door_position := Vector3.ZERO
	var bounds_node: Node3D
	var local_bounds := AABB()
	var visible := true
	var cull_evaluated := false

const GRASS_ISLAND_RADIUS := 6.9
const GRASS_ISLAND_Y := 0.386
const GRASS_LOT_Y := 0.226
const GRASS_BAND_DEPTH := 2.5
const GRASS_ISLAND_DENSITY := 14.0
const GRASS_BAND_DENSITY := 9.0
const GRASS_LOT_DENSITY := 2.2
const NTRONIX_SITE := Vector3(14.0, 0.0, -28.0)
const NTRONIX_ACCESS := Rect2(6.0, NTRONIX_SITE.z - 1.25, 3.55, 2.5)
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
	Rect2(-26.3, -18.2, 13.5, 9.1),
	NTRONIX_ACCESS,
	Rect2(-24.8, 14.5, 7.6, 7.3),
	Rect2(16.1, -22.3, 9.8, 8.8),
	Rect2(11.5, 17.7, 15.4, 12.8),
	Rect2(15.5, -11.5, 7.0, 4.3),
	Rect2(-23.2, -11.2, 7.2, 4.0),
	Rect2(-33.0, -35.0, 18.0, 9.6),
]
const BUILDING_MODELS: Array[String] = [
	"single_story_house", "two_story_house", "three_story_luxury_building", "parking_lot", "d2", "ntronix",
]
## Trees stay this far from roads, sidewalks included, and from every footprint.
const TREE_ROAD_MARGIN := 3.0
const TREE_BUILDING_MARGIN := 4.0
const ROAD_HALF_WIDTH_WITH_SIDEWALK := 7.0
const ROAD_ARM_END := 34.5
const ROUNDABOUT_TREE_RADIUS := 16.6 + 3.4
const TREE_SPAWN_RADIUS := 6.0
const TREE_TARGET_RADIUS := 5.0
const TREE_DOOR_PATH_HALF_WIDTH := 3.0
## Clear yard around each entrance, wide enough that no canopy hides a door.
const TREE_ENTRANCE_RADIUS := 8.0
const GROUND_ENTRANCE_MAX_HEIGHT := 1.0
const SLAB_TOP := -1.52
const SLAB_CENTER_Y := -1.77
const TREE_SEAM_MARGIN := 2.0
const Door := preload("res://game/world/environment/model_playtest_door.gd")
const LAWN_HEIGHT := 0.23
const BUILDING_FLOOR_HEIGHT := 0.255
const ENTERPRISE_SCALE := Vector3(1.26, 1.13, 1.12)
## Indoor envelopes in building-local metres, inside the exterior walls and below the roofs.
const FURNISHING_INTERIORS := {
	^"House": AABB(Vector3(-3.025, 0.115, -2.70), Vector3(6.05, 2.555, 5.40)),
	^"StartupOffice": AABB(Vector3(-3.825, 0.115, -3.275), Vector3(7.65, 5.605, 6.625)),
		^"EnterpriseOffice": AABB(Vector3(-5.20, 0.115, -4.35), Vector3(10.40, 9.365, 8.73)),
}
const INTERIOR_AUDIO := {^"House": &"home", ^"StartupOffice": &"startup_office", ^"EnterpriseOffice": &"enterprise_office"}
const D2_RESTOCK_INTERVAL_DAYS := 3
const D2_UNITS_PER_ROW := 6
## D2 chest freezer rows (interior space). They repeat the gondola module: two
## 1.64 m units per row at the gondolas' z offsets, so every row spans the same
## z range. Row x leaves the gondola aisle gap (~1.28 m, faces 1.25-1.31 m)
## after the last gondola (east face x 1.543) and between the two rows.
const D2_FREEZER_LENGTH := 1.64
const D2_FREEZER_ROWS_X: Array[float] = [3.17, 5.15]
const D2_FREEZER_ROW_Z: Array[float] = [-1.32, 0.38]
## Widths were measured on the source GLB. The player capsule is 1.8 m tall, so
## every household model is scaled to its real furniture width instead of a
## hand-picked fit. `0.0` means the model is already at its authored size.
const FURNITURE := {
	&"mesa_reuniones": ["oval_conference_table", 0.0],
	&"escritorio": ["computer_desk", 1.25],
	&"computer_basic_laptop": ["laptop", 0.36],
	&"computer_desktop": ["laptop_tier2", 0.38],
	&"computer_workstation": ["laptop_tier3", 0.40],
	&"computer_high_end_tower": ["laptop_tier4_behemoth", 0.44],
	&"silla": ["office_chair", 0.69],
	&"silla_gaming": ["gaming_chair", 0.69],
	&"cama_individual": ["single_bed", 1.09],
	&"cama_doble": ["double_bed", 1.48],
	&"sofa_un_puesto": ["one_seat_sofa", 0.98],
	&"sofa_tres_puestos": ["three_seat_sofa", 2.26],
	&"pouf": ["pouf", 0.82],
	&"mesa_centro": ["coffee_table", 1.10],
	&"mueble_tv": ["two_tier_tv_stand", 1.65],
	&"lampara_pie": ["floor_lamp", 0.74],
	&"decoracion_lampara": ["desk_lamp", 0.54],
	&"decoracion_planta": ["small_plant", 0.41],
	&"planta_alta": ["tall_plant", 0.57],
	&"decoracion_cuadro": ["robot_workflow_poster", 0.60],
	&"decoracion_poster_aserrador": ["sawyers_poster", 0.60],
	&"decoracion_poster_token": ["token_guard_poster", 0.60],
	&"decoracion_poster_saltman": ["saltman_vs_husk_poster", 0.60],
	&"ducha": ["prefab_bathroom", 2.32],
	&"televisor": ["monitor_without_stand", 1.40],
	&"monitor": ["monitor", 0.62],
	&"wastestation": ["waste_station", 0.0],
}
const WALL_DECOR: Array[StringName] = [
	&"decoracion_cuadro", &"decoracion_poster_aserrador",
	&"decoracion_poster_token", &"decoracion_poster_saltman",
]
const SCREEN_PRODUCTS: Array[StringName] = [&"televisor", &"monitor"]
## Meshes of a placed computer that office code finds by name (the work display and the
## seated worker's keyboard). They are looked up when an employee starts working, after
## the deferred furniture batch, so they must never be merged.
const COMPUTER_LOOKED_UP_MESHES: PackedStringArray = ["Vidrio frontal*", "Teclado*"]
const BED_PRODUCTS: Array[StringName] = [&"cama_individual", &"cama_doble"]
## Procedural two-door wardrobe (no source GLB): width (x), height (y) and depth (z) in metres.
const WARDROBE_SIZE := Vector3(1.0, 2.0, 0.58)
## Door swing: hinge yaw when fully open, and seconds per open or close.
const WARDROBE_OPEN_ANGLE := deg_to_rad(105.0)
const WARDROBE_SWING_TIME := 0.45
## Seats in the furniture's local space: x offset, z offset, eye height.
## The sofa front is +Z (its backrest is on -Z), so the player faces +Z.
const SEATS := {
	&"silla": [[0.0, 0.03, 1.15]],
	&"silla_gaming": [[0.0, 0.03, 1.15]],
	&"sofa_un_puesto": [[0.0, 0.08, 1.15]],
	&"sofa_tres_puestos": [[-0.64, 0.08, 1.15], [0.0, 0.08, 1.15], [0.64, 0.08, 1.15]],
	&"pouf": [[0.0, 0.0, 1.02]],
}
## Upper showroom: a 14 x 10 m deck over the existing shop, so every sample has
## room and the circulation stays above 1.2 m.
const NT_UPPER_Y := 4.20
const NT_UPPER_WIDTH := 14.0
const NT_UPPER_DEPTH := 10.0
const NT_UPPER_WALL := 3.30
const NT_STAIR_X0 := 2.50
const NT_STAIR_X1 := 5.90
const NT_STAIR_Z0 := -3.80
const NT_STAIR_Z1 := 0.80
const NT_STAIR_WIDTH := 1.60
const NT_STAIR_STEPS := 12
const NT_STAIR_RISE := 0.175
const NT_STAIR_RUN := 3.40 / 12.0
var _d2_stock: Array[WorldInteractable] = []
var _next_d2_restock := 0
var _furnished_items: Node3D
var _furnished_by_building: Dictionary[StringName, Node3D] = {}
var _materialize_materials: Dictionary[Color, StandardMaterial3D] = {}
var _shop_audio_bounds: Dictionary[Node3D, AABB] = {}
var _interiors: Dictionary[StringName, InteriorEntry] = {}
var _interior_rooms: Array[Area3D] = []
var _room_buildings: Dictionary[StringName, StringName] = {}
var _interior_culling_ready := false
var _built := false
## Walk graphs of the office floors, built on the first request and dropped when furniture
## changes (A20-002). Key: office name, floor height and the walker's body (0 for none).
var _office_walk_graphs: Dictionary[String, AStar3D] = {}
var _office_walk_graph_builds := 0
var _cull_viewer: Node3D = null
var _cull_elapsed := 0.0
var _last_cull_pos := Vector3(INF, INF, INF)
var _viewer_indoors := false
var _waste_spot: Marker3D
var _waste_console_id := 0
var _waste_batched_console_id := 0
var _waste_rebatch_queued := false
var _upper_box_index := 0
## Wardrobe colour -> shared material: static batching makes one batch per
## material, so every wardrobe reuses the same few.
var _wardrobe_materials: Dictionary = {}
var _wardrobe_scene: PackedScene
var _sculpture_scene: PackedScene


func _ready() -> void:
	await _build()
	_built = true
	built.emit()


## False while a paced build (BuildPacer) still has frames to go. [signal built] follows.
func is_built() -> bool:
	return _built


## False until the static pass after the build is over. [signal batched] follows.
func is_batched() -> bool:
	return _interior_culling_ready


## The shares are the measured time each part takes, so the loading bar moves evenly.
func _advance_build(share: float) -> void:
	if BuildPacer.is_pacing():
		build_advanced.emit(share)


func _build() -> void:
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
	await BuildPacer.breathe()
	await HillsideTerrain.reshape(roundabout, Rect2(CanyonRim.CENTER - CanyonRim.CONTENT_HALF_SIZE, CanyonRim.CONTENT_HALF_SIZE * 2.0))
	_advance_build(0.06)
	var lawn := load("res://game/world/visuals/lawn_ground.tres") as Material
	await BuildPacer.breathe()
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
			await BuildPacer.breathe()
			mesh.create_trimesh_collision()
		if label.begins_with("Andén") or label.begins_with("Bordillo circular") or label.begins_with("Terreno") \
				or label.contains("Calzada") or label.begins_with("Césped") or label.begins_with("Pasto"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamps := StreetLampBank.new()
	lamps.name = "StreetLamps"
	add_child(lamps)
	lamps.build(roundabout)
	var canyon := CanyonRimScene.instantiate()
	canyon.name = "CanyonRim"
	canyon.call("set_hill_tree_sites", _ground_sites(ground, hill_tree_sites))
	(canyon as CanyonRim).build_advanced.connect(func(share: float) -> void: _advance_build(lerpf(0.06, 0.46, share)))
	await (canyon as CanyonRim).build()
	add_child(canyon)
	_advance_build(0.46)
	var road_works := RoadWorksScript.new() as Node3D
	road_works.name = "RoadWorks"
	add_child(road_works)
	_crosswalk_ramps(roundabout)
	await BuildPacer.breathe()
	_home()
	await BuildPacer.breathe()
	_advance_build(0.47)
	await _shop($D2, &"d2", Vector3(-19.5, 0, -14.0), 0.0)
	_advance_build(0.58)
	await _shop($Ntronix, &"ntronix", NTRONIX_SITE, -PI * 0.5)
	await BuildPacer.breathe()
	_advance_build(0.63)
	_ntronix_access(roundabout)
	_clear_shop_forecourt(roundabout)
	await BuildPacer.breathe()
	_office($StartupOffice, "two_story_house", Vector3(21, BUILDING_FLOOR_HEIGHT - 0.115, -18), 0.0, false)
	await BuildPacer.breathe()
	_office($EnterpriseOffice, "three_story_luxury_building",
		Vector3(19.25, BUILDING_FLOOR_HEIGHT - 0.115 * ENTERPRISE_SCALE.y, 24.6), PI, true)
	await BuildPacer.breathe()
	_advance_build(0.64)
	_remove($Parking)
	_parking(roundabout)
	_light_facades_at_night()
	var reset := Marker3D.new()
	reset.name = "PlayerReset"
	reset.position = Vector3(0, 0.48, 0)
	add_child(reset)
	await _grass()
	_advance_build(0.66)
	_furnished_items = Node3D.new()
	_furnished_items.name = "FurnishedItems"
	add_child(_furnished_items)
	for building_id: StringName in [&"house", &"startup", &"enterprise", &"other"]:
		var group_holder := Node3D.new()
		group_holder.name = String(building_id).capitalize()
		_furnished_items.add_child(group_holder)
		_furnished_by_building[building_id] = group_holder
	await BuildPacer.breathe()
	await _meadow_forest(ground, canyon as CanyonRim)
	await BuildPacer.breathe()
	_advance_build(0.68)
	_talk_to_shop_clerks()
	await _spawn_pedestrians(ground)
	await BuildPacer.breathe()
	_assign_city_layer()
	_setup_interior_culling()
	# Deferred so the session mounts the waste station model (added after
	# _mount_world) before the static pass runs.
	_batch_static_scene.call_deferred()


## Moves everything outside the player's house to the city render layer, so the
## character creator's preview camera (which omits that layer) draws only the
## avatar and the house instead of the whole neighbourhood (T-214). The main
## camera keeps the full mask, so the street looks the same. Runs before the
## static batch, which keeps each mesh's layers on the batches it builds.
func _assign_city_layer() -> void:
	for child in get_children():
		if child.name == &"House":
			continue
		_set_city_layer(child)


func _set_city_layer(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = RenderLayers.CITY
	for child in node.get_children():
		# The player's own furniture stays on the default layer: the preview shows it.
		if node == _furnished_items and child.name == &"House":
			continue
		_set_city_layer(child)


func _process(delta: float) -> void:
	if not _interior_culling_ready:
		return
	var viewer := _resolve_cull_viewer()
	if viewer == null:
		return
	_cull_elapsed += delta
	var viewer_pos := viewer.global_position
	if _cull_elapsed < INTERIOR_CULL_INTERVAL and viewer_pos.distance_squared_to(_last_cull_pos) < 0.25:
		return
	_cull_elapsed = 0.0
	_apply_interior_culling(viewer_pos)


func set_cull_viewer(viewer: Node3D) -> void:
	_cull_viewer = viewer
	refresh_interior_culling()


func interior_holder(building_id: StringName) -> Node3D:
	var entry: InteriorEntry = _interiors.get(building_id)
	return entry.holder if entry != null else null


func is_interior_visible(building_id: StringName) -> bool:
	var entry: InteriorEntry = _interiors.get(building_id)
	return entry.visible if entry != null else false


func refresh_interior_culling() -> void:
	if not _interior_culling_ready:
		return
	var viewer := _resolve_cull_viewer()
	if viewer == null:
		return
	_cull_elapsed = 0.0
	_apply_interior_culling(viewer.global_position)


func _setup_interior_culling() -> void:
	_interiors.clear()
	_interior_rooms.clear()
	_room_buildings.clear()
	_register_interior(&"house", _furnished_by_building[&"house"], [$House/Furniture, $House/CeilingLight],
		$House/single_story_house/EntranceDoor, $House, FURNISHING_INTERIORS[^"House"])
	var d2_building := $D2/d2 as Node3D
	_register_interior(&"d2", $D2/d2/Interior, [],
		$D2/d2/EntranceDoor, d2_building, _shop_audio_bounds[d2_building])
	var nt_building := $Ntronix/ntronix as Node3D
	var nt_interior := $Ntronix/ntronix/Interior as Node3D
	var nt_props := nt_interior.get_node(^"InteriorProps") as Node3D
	var nt_shell := nt_interior.get_node(^"UpperShell") as Node3D
	var nt_extra: Array[Node3D] = []
	for child in nt_interior.get_children():
		if child != nt_props and child != nt_shell and child is Node3D:
			nt_extra.append(child as Node3D)
	_register_interior(&"ntronix", nt_props, nt_extra,
		$Ntronix/ntronix/EntranceDoor, nt_building, _shop_audio_bounds[nt_building])
	_register_interior(&"startup", _furnished_by_building[&"startup"], [$StartupOffice/Lights],
		$StartupOffice/two_story_house/EntranceDoor, $StartupOffice, FURNISHING_INTERIORS[^"StartupOffice"])
	_register_interior(&"enterprise", _furnished_by_building[&"enterprise"], [$EnterpriseOffice/Lights],
		$EnterpriseOffice/three_story_luxury_building/EntranceDoor, $EnterpriseOffice, FURNISHING_INTERIORS[^"EnterpriseOffice"])
	for rooms_parent: Node in [$StartupOffice/Rooms, $EnterpriseOffice/Rooms]:
		for child in rooms_parent.get_children():
			var room := child as Area3D
			if room == null or room.get_script() != BuildingRoomScript:
				continue
			var building_id: StringName = room.call(&"building_id")
			if not _interiors.has(building_id):
				continue
			_interior_rooms.append(room)
			var room_id: StringName = room.get(&"room_id")
			_room_buildings[room_id] = building_id
			room.connect(&"player_entered_room", _on_cull_room_entered)
			room.connect(&"player_left_room", _on_cull_room_left)


func _register_interior(
	building_id: StringName,
	holder: Node3D,
	extra_nodes: Array,
	door: Node3D,
	bounds_node: Node3D,
	local_bounds: AABB,
) -> void:
	var entry := InteriorEntry.new()
	entry.holder = holder
	for node in extra_nodes:
		if node is Node3D:
			entry.extra_nodes.append(node as Node3D)
	entry.door_position = _door_passage_position(door)
	entry.bounds_node = bounds_node
	entry.local_bounds = local_bounds
	_interiors[building_id] = entry


func _door_passage_position(door: Node3D) -> Vector3:
	if door == null:
		return Vector3.ZERO
	for child in door.get_children():
		if child is Area3D and child.get_child_count() > 0 and child.get_child(0) is CollisionShape3D:
			return (child.get_child(0) as CollisionShape3D).global_position
	return door.global_position


func _resolve_cull_viewer() -> Node3D:
	if is_instance_valid(_cull_viewer) and _cull_viewer.is_inside_tree():
		return _cull_viewer
	var viewport := get_viewport()
	if viewport != null:
		var camera := viewport.get_camera_3d()
		if is_instance_valid(camera) and camera.is_inside_tree():
			return camera
	var tree := get_tree()
	if tree != null:
		var player := tree.get_first_node_in_group(&"player") as Node3D
		if is_instance_valid(player) and player.is_inside_tree():
			return player
	return null


func _on_cull_room_entered(room_id: StringName) -> void:
	if _room_buildings.has(room_id):
		refresh_interior_culling()


func _on_cull_room_left(room_id: StringName) -> void:
	if _room_buildings.has(room_id):
		refresh_interior_culling()


func _occupied_building(viewer_pos: Vector3) -> StringName:
	for room in _interior_rooms:
		if _viewer_is_inside_room(room, viewer_pos):
			return _room_buildings[room.room_id]
	for building_id: StringName in _interiors:
		var entry: InteriorEntry = _interiors[building_id]
		if is_instance_valid(entry.bounds_node) and entry.local_bounds.has_point(entry.bounds_node.to_local(viewer_pos)):
			return building_id
	return &""


func _viewer_is_inside_room(room: Area3D, viewer_pos: Vector3) -> bool:
	var volume := room.get_node_or_null(^"Volume") as CollisionShape3D
	if volume == null or not volume.shape is BoxShape3D or volume.disabled:
		return false
	var half_size := (volume.shape as BoxShape3D).size * 0.5
	var local_pos := volume.global_transform.affine_inverse() * viewer_pos
	return absf(local_pos.x) <= half_size.x and absf(local_pos.y) <= half_size.y \
		and absf(local_pos.z) <= half_size.z


func _apply_interior_culling(viewer_pos: Vector3) -> void:
	_last_cull_pos = viewer_pos
	var occupied := _occupied_building(viewer_pos)
	_update_office_floor_lights(office_room_at(viewer_pos))
	var indoors := occupied != &""
	if indoors != _viewer_indoors:
		# The street cannot be seen from inside: its walkers sleep until the player comes out.
		_viewer_indoors = indoors
		get_tree().call_group(&"street_pedestrians", &"set_player_indoors", indoors)
	for building_id: StringName in _interiors:
		var entry: InteriorEntry = _interiors[building_id]
		var want := building_id == occupied
		if not want:
			var cull_distance := INTERIOR_CULL_DISTANCE
			if entry.visible and entry.cull_evaluated:
				cull_distance += INTERIOR_CULL_HYSTERESIS
			want = _distance_to_interior_sq(entry, viewer_pos) <= cull_distance * cull_distance
		_set_building_interior_visible(building_id, want)
		entry.cull_evaluated = true


## Office partitions hide the other floors while the player is inside a room.
## Keep every light when the player is outside a known room so the facade view
## through windows remains unchanged.
func _update_office_floor_lights(room_id: StringName) -> void:
	var floor_id := String(room_id).get_slice("_", 1) if not room_id.is_empty() else ""
	for office_path: NodePath in [^"StartupOffice", ^"EnterpriseOffice"]:
		var lights := get_node_or_null(NodePath(String(office_path) + "/Lights")) as Node3D
		if lights == null:
			continue
		for child: Node in lights.get_children():
			var light := child as Light3D
			if light == null:
				continue
			var on_floor := floor_id.is_empty() or String(light.name).to_lower().begins_with(floor_id)
			if light.visible != on_floor:
				light.visible = on_floor


func _distance_to_interior_sq(entry: InteriorEntry, viewer_pos: Vector3) -> float:
	if not is_instance_valid(entry.bounds_node):
		return Vector2(viewer_pos.x - entry.door_position.x, viewer_pos.z - entry.door_position.z).length_squared()
	var local_viewer := entry.bounds_node.to_local(viewer_pos)
	var closest_local := Vector3(
		clampf(local_viewer.x, entry.local_bounds.position.x, entry.local_bounds.end.x),
		local_viewer.y,
		clampf(local_viewer.z, entry.local_bounds.position.z, entry.local_bounds.end.z)
	)
	var closest_world := entry.bounds_node.to_global(closest_local)
	return Vector2(viewer_pos.x - closest_world.x, viewer_pos.z - closest_world.z).length_squared()


func _set_building_interior_visible(building_id: StringName, want: bool) -> void:
	var entry: InteriorEntry = _interiors[building_id]
	if is_instance_valid(entry.holder):
		entry.holder.visible = want
	for node: Node3D in entry.extra_nodes:
		if is_instance_valid(node):
			node.visible = want
	var previous := entry.visible
	entry.visible = want
	if previous != want:
		interior_visibility_changed.emit(building_id, want)


func _furnished_holder_for(world_position: Vector3) -> Node3D:
	for path: NodePath in FURNISHING_INTERIORS:
		var building := get_node_or_null(path) as Node3D
		if building == null:
			continue
		var interior: AABB = (FURNISHING_INTERIORS[path] as AABB).grow(0.5)
		if interior.has_point(building.to_local(world_position)):
			var building_id: StringName = BUILDING_PATH_TO_ID.get(path, &"other")
			return _furnished_by_building.get(building_id, _furnished_items)
	return _furnished_by_building.get(&"other", _furnished_items)


## Capsule matching the mannequin body, so the player cannot walk through a person.
func _person_solid() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = shape.height * 0.5
	body.add_child(collision)
	return body


## Rosaura and Mateo keep their dialogue on the clerks already behind the counters.
func _talk_to_shop_clerks() -> void:
	for clerk in find_children("ShopClerk", "Node3D", true, false):
		var shop_id: StringName = clerk.get_meta(&"shop_id", &"")
		var vendor: Dictionary = SHOP_VENDORS[shop_id]
		var vendor_id: StringName = vendor["vendor_id"]
		var vendor_name: String = vendor["display_name"]
		var body := _person_solid()
		var talk := Interactable.new() as WorldInteractable
		talk.interactable_id = &"npc_talk"
		talk.interaction_kind = &"dialogue"
		talk.prompt_text = "Hablar con %s" % vendor_name
		talk.set_meta(&"character_id", vendor_id)
		body.add_child(talk)
		clerk.add_child(body)
		var attention := Attention.new()
		attention.name = "Attention"
		clerk.add_child(attention)


func _spawn_pedestrians(ground: Array[TriangleMesh]) -> void:
	var network := PedestrianNetwork.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1208
	var people: Array[Dictionary] = [
		{
			"id": &"pedestrian_1",
			"name": "Lucía Pardo",
			"at": Vector2(22.0, 6.55),
			"look": {"sex": "female", "top": 2, "bottom": 9, "hair": 4, "skin": 2},
		},
		{
			"id": &"pedestrian_2",
			"name": "Andrés Melo",
			"at": Vector2(6.55, -22.0),
			"look": {"sex": "male", "top": 4, "bottom": 3, "hair": 2},
		},
		{
			"id": &"pedestrian_3",
			"name": "Nora Beltrán",
			"at": Vector2(-22.0, -6.55),
			"look": {"sex": "female", "top": 1, "bottom": 1, "hair": 2, "skin": 4},
		},
		{
			"id": &"pedestrian_4",
			"name": "Camilo Restrepo",
			"at": Vector2(-6.55, 22.0),
			"look": {"sex": "male", "top": 8, "bottom": 5, "hair": 1, "skin": 3},
		},
	]
	for person in people:
		var at: Vector2 = person["at"]
		if _ground_height(ground, at) == -INF:
			continue
		var pedestrian := Pedestrian.new()
		pedestrian.name = "Pedestrian"
		add_child(pedestrian, true)
		var look: Dictionary = person["look"]
		var own := RandomNumberGenerator.new()
		own.seed = rng.randi()
		var _trace_dress := StartupTrace.mark()
		await pedestrian.begin_network(look, network, person["id"], person["name"], own, at)
		StartupTrace.accumulate("avatar_dressing", _trace_dress)
		_advance_build(lerpf(0.68, 0.87, float(people.find(person) + 1) / people.size()))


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
	for point in interaction_points():
		var at: Vector3 = point["at"]
		discs.append(Vector3(at.x, at.z, TREE_TARGET_RADIUS))
	# Every ground-level entrance gets a clear yard and a corridor to the road, measured from the
	# placed entry ramps and door interactables rather than from a list of ids.
	for at in entrance_points():
		discs.append(Vector3(at.x, at.z, TREE_ENTRANCE_RADIUS))
		rects.append(entrance_corridor(at))
	var forest := MeadowForestScript.new() as Node3D
	forest.name = "MeadowForest"
	add_child(forest)
	await forest.call("plant", rects, discs, func(point: Vector2) -> float: return _meadow_height(ground, canyon, point))


## Where the player can interact: the group targets of the street scene plus the
## WorldInteractable nodes the playground builds itself (doors, counters, furniture).
## Each entry is {"at": Vector3, "id": StringName}.
func interaction_points() -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	for target in get_tree().get_nodes_in_group(&"world_interaction_target"):
		points.append({"at": (target as Node3D).global_position, "id": StringName(target.get_meta(&"interactable_id", &""))})
	for interactable: WorldInteractable in find_children("*", "WorldInteractable", true, false):
		var at := interactable.global_position
		for child in interactable.get_children():
			if child is CollisionShape3D:
				at = (child as CollisionShape3D).global_position
				break
		points.append({"at": at, "id": interactable.interactable_id})
	return points


## World positions of the ground-level entrances: the placed entry ramps plus every door or
## checkout interactable that stands on the lawn.
func entrance_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for body: StaticBody3D in find_children("EntryRamp", "StaticBody3D", true, false):
		var box := AABB()
		var first := true
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", false, false):
			var faces := (shape.shape as ConcavePolygonShape3D).get_faces()
			for vertex in faces:
				var world := body.global_transform * vertex
				box = AABB(world, Vector3.ZERO) if first else box.expand(world)
				first = false
		if not first:
			points.append(box.get_center())
	for point in interaction_points():
		var kind := String(point["id"])
		var at: Vector3 = point["at"]
		if at.y < GROUND_ENTRANCE_MAX_HEIGHT and (kind.contains("door") or kind == &"shop_d2" or kind == &"shop_ntronix"):
			points.append(at)
	return points


## Rectangle from an entrance straight to the nearest road axis, [constant TREE_DOOR_PATH_HALF_WIDTH] each side.
func entrance_corridor(at: Vector3) -> Rect2:
	var half := TREE_DOOR_PATH_HALF_WIDTH
	if absf(at.z) < absf(at.x):
		return Rect2(at.x - half, minf(at.z, 0.0), half * 2.0, absf(at.z))
	return Rect2(minf(at.x, 0.0), at.z - half, absf(at.x), half * 2.0)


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
	await BuildPacer.breathe()
	var _trace_batch := StartupTrace.mark()
	var total := await StaticMeshBatcher.batch_paced(self, {
		"cell_size": BATCH_CELL_SIZE,
		# The session-mounted waste station is baked separately so it can be replaced.
		# Stock must stay attached to the individual D2 units so sold items vanish,
		# furnished items are moved by the player, and building interiors are batched
		# per building so interior culling can toggle each one independently.
		"excluded_names": [
			&"WasteStationSpot", &"CanyonRim", &"RoadWorks", &"MeadowForest",
			&"empty_shelf_d2", &"FurnishedItems", &"Interior", &"Furniture",
		],
	})
	_advance_build(0.91)
	_disable_interior_shadows()
	var interior_targets: Array[Array] = [
		[$D2/d2/Interior, {"cell_size": BATCH_CELL_SIZE, "excluded_names": [&"empty_shelf_d2"]}],
		[$Ntronix/ntronix/Interior/UpperShell, {"cell_size": BATCH_CELL_SIZE}],
		[$Ntronix/ntronix/Interior/InteriorProps, {"cell_size": BATCH_CELL_SIZE}],
		[$Ntronix/ntronix/Interior/display_case, {"cell_size": 0.0}],
		[$House/Furniture, {"cell_size": 0.0, "excluded_names": [&"WasteStationSpot"]}],
	]
	for target in interior_targets:
		var node := target[0] as Node3D
		if node == null or not node.is_inside_tree():
			continue
		await BuildPacer.breathe()
		var sub_stats := await StaticMeshBatcher.batch_paced(node, target[1] as Dictionary)
		for key in total:
			total[key] = int(total[key]) + int(sub_stats.get(key, 0))
	set_meta(&"static_batch_stats", total)
	_watch_waste_station()
	_interior_culling_ready = true
	refresh_interior_culling()
	StartupTrace.section("static_batching", _trace_batch)
	batched.emit()


## Interior props and furniture sit under solid roofs; disabling shadow casting
## before batching removes their shadow draw calls and shadow-proxy batches
## while exterior shells (including Ntronix UpperShell) keep casting shadows.
func _disable_interior_shadows() -> void:
	_disable_shadows($D2/d2/Interior)
	_disable_shadows($House/Furniture)
	var nt_interior := get_node_or_null(^"Ntronix/ntronix/Interior") as Node3D
	if nt_interior != null:
		for child in nt_interior.get_children():
			if child.name == &"UpperShell":
				continue
			_disable_shadows(child)


func _disable_shadows(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is GeometryInstance3D:
		(root_node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in root_node.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	_disable_shadows(_waste_spot)
	StaticMeshBatcher.batch(_waste_spot, {"cell_size": 0.0})
	_waste_batched_console_id = console_id


## The shops moved onto the west lawn, so a pair of roundabout trees ends up in
## front of their doors and signs. Remove only the trees inside that forecourt
## strip; the rest of the roundabout keeps its trees.
func _clear_shop_forecourt(roundabout: Node3D) -> void:
	var strip := Rect2(-40.0, -11.5, 27.5, 6.0)
	var doomed: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in roundabout.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if not (label.begins_with("Tronco") or label.begins_with("Copa facetada")):
			continue
		var center := (mesh.global_transform * mesh.get_aabb()).get_center()
		if strip.has_point(Vector2(center.x, center.z)):
			doomed.append(mesh)
	for mesh in doomed:
		_remove(mesh)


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
	for site: Node3D in [
		$House/single_story_house, $D2/d2, $Ntronix/ntronix,
		$StartupOffice/two_story_house, $EnterpriseOffice/three_story_luxury_building,
		$parking_lot, $ParkingAccess,
	]:
		var bounds := site.global_transform * _bounds(site)
		var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		grass.add_exclusion(footprint.grow(0.8))
	# The ring road cuts the inner corner of every lawn lot; only grow outside
	# its outer edge (measured at r = 16.6 on the roundabout mesh) while keeping
	# the island inside the ring.
	grass.add_exclusion_ring(Vector2.ZERO, 7.4, 16.6)
	await grass.build()
	add_child(grass)


func _home() -> void:
	const DOOR_X := 1.46
	const DOOR_FRONT := 2.88
	var house := $House as Node3D
	house.position = Vector3(-21, BUILDING_FLOOR_HEIGHT - 0.115, 18)
	house.rotation.y = PI
	for child in house.get_children():
		if child.name not in [&"Furniture", &"CeilingLight", &"ShowerSlot"]:
			_remove(child)
	var shell := _model(house, "single_story_house", Vector3.ZERO)
	_clear_building_glass(shell)
	_building_shell(shell)
	_door(shell, "EntranceDoor", "Puerta de entrada")
	_entry_ramp(shell, DOOR_X, 0.67, DOOR_FRONT, 0.115)
	var furniture := $House/Furniture as Node3D
	for child in furniture.get_children():
		if child.name != &"ConsoleStand":
			_remove(child)
	for child in furniture.get_node("ConsoleStand").get_children():
		if child.name != &"WasteStationSpot":
			_remove(child)
	$House/CeilingLight.position = Vector3(0, 2.56, -0.1)
	_starter_note(house)
	_starter_box(house)
	_starter_diploma(house)
	# Past the ramp and facing the door, outside the room's furniture bounds.
	$Spawn.global_transform = house.global_transform * Transform3D(Basis.IDENTITY,
		Vector3(DOOR_X, LAWN_HEIGHT - house.position.y + 0.06, DOOR_FRONT + 1.40))


const STARTER_SOFA_POSITION := Vector3(-0.30, 0.115, 1.08)
const LEGACY_STARTER_SOFA_POSITION := Vector3(-0.18, 0.115, 1.50)
## Keep the second starter chair in the opposite corner so the home does not
## start with a meeting-ready desk-and-chairs layout.
const LEGACY_STARTER_WALL_CHAIR_POSITION := Vector3(2.701, 0.115, 0.95)
const STARTER_WALL_CHAIR_POSITION := Vector3(-2.35, 0.115, 2.0)
const STARTER_WALL_CHAIR_YAW := -PI * 0.5
## On the east wall, over the right half of the starter desk.
const STARTER_NOTE_POSITION := Vector3(2.996, 1.495, -0.95)
const LEGACY_SECOND_CHAIR_POSITION := Vector3(1.62, 0.115, -0.37)
const LEGACY_SECOND_CHAIR_YAW := PI * 0.5
const LEGACY_DOOR_WALL_CHAIR_POSITION := Vector3(-0.18, 0.115, 2.376)
const LEGACY_DOOR_WALL_CHAIR_YAW := PI


## The yellow "Ser mi propio jefe" note on the wall over the starter desk: the intro
## ends looking at this desk (intro_stage._build_home) and the game starts there.
func _starter_note(house: Node3D) -> void:
	var note := Node3D.new()
	note.name = "OwnBossNote"
	house.add_child(note)
	note.position = STARTER_NOTE_POSITION
	note.rotation = Vector3(0, -PI * 0.5, deg_to_rad(-5.0))
	var paper := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.12, 0.12, 0.005)
	paper.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.18)
	paper.material_override = mat
	note.add_child(paper)
	var text := Label3D.new()
	text.text = "Ser mi\npropio jefe"
	text.pixel_size = 0.022 / 32.0
	text.font_size = 32
	text.modulate = Color(0.12, 0.1, 0.14)
	text.outline_size = 0
	text.position = Vector3(0, 0, 0.004)
	text.double_sided = false
	note.add_child(text)


## The office box the hero carried home, on the floor past the foot of the bed: his
## desk plant, his blue BuroSoft mug, the algorithms books and a frame, as in the intro.
func _starter_box(house: Node3D) -> void:
	var box := Node3D.new()
	box.name = "OfficeBox"
	house.add_child(box)
	box.position = Vector3(-2.62, 0.115, 0.35)
	box.rotation.y = deg_to_rad(12.0)
	# An open box: bottom, four sides and crumpled paper inside, so what it holds shows
	# above the rim and nothing goes through anything else.
	var cardboard := Color(0.72, 0.53, 0.33)
	_prop(box, Vector3(0.5, 0.02, 0.38), Vector3(0, 0.01, 0), cardboard)
	for side in [-1, 1]:
		_prop(box, Vector3(0.5, 0.28, 0.015), Vector3(0, 0.14, side * 0.1825), cardboard)
		_prop(box, Vector3(0.015, 0.28, 0.35), Vector3(side * 0.2425, 0.14, 0), cardboard)
	_prop(box, Vector3(0.47, 0.1, 0.35), Vector3(0, 0.07, 0), Color(0.9, 0.88, 0.82))
	# The frame stands at the back left, leaning on the side.
	_prop(box, Vector3(0.16, 0.2, 0.03), Vector3(-0.11, 0.22, -0.15), Color(0.36, 0.24, 0.16), Vector3(-10, 0, 0))
	# The algorithms books, stacked at the front left as on his desk.
	for i in 3:
		var book: Color = [Color(0.2, 0.42, 0.7), Color(0.75, 0.3, 0.3), Color(0.3, 0.6, 0.45)][i]
		_prop(box, Vector3(0.2, 0.045, 0.14), Vector3(-0.11, 0.1425 + i * 0.046, 0.06), book, Vector3(0, -4 + i * 4, 0))
	var title := Label3D.new()
	title.text = "ALGORITMOS"
	title.font_size = 28
	title.pixel_size = 0.0008
	title.modulate = Color(0.95, 0.95, 0.95)
	title.outline_size = 0
	title.double_sided = false
	title.position = Vector3(-0.11, 0.2585, 0.06)
	title.rotation_degrees = Vector3(-90, 4, 0)
	box.add_child(title)
	# His desk plant at the back right and his blue BuroSoft mug at the front right.
	_model(box, "small_plant", Vector3(0.11, 0.12, -0.07), 0.2)
	var mug := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.042
	cyl.bottom_radius = 0.038
	cyl.height = 0.1
	mug.mesh = cyl
	mug.material_override = _flat(Color(0.16, 0.45, 0.85))
	mug.position = Vector3(0.13, 0.17, 0.11)
	box.add_child(mug)
	# Decoration: solid, so the player cannot walk through it, but no target, so it is
	# never picked up.
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = CollisionLayers.STATIC_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var extent := BoxShape3D.new()
	extent.size = Vector3(0.5, 0.3, 0.38)
	shape.shape = extent
	shape.position = Vector3(0, 0.15, 0)
	body.add_child(shape)
	box.add_child(body)


## The framed diploma hung on the wall at the head of the bed, beside the headboard.
func _starter_diploma(house: Node3D) -> void:
	var diploma := Node3D.new()
	diploma.name = "Diploma"
	house.add_child(diploma)
	diploma.position = Vector3(-1.25, 1.42, -2.69)
	_prop(diploma, Vector3(0.52, 0.38, 0.02), Vector3.ZERO, Color(0.36, 0.24, 0.16))
	_prop(diploma, Vector3(0.46, 0.32, 0.01), Vector3(0, 0, 0.012), Color(0.97, 0.94, 0.86))
	for line: Array in [["DIPLOMA", 0.09, 40], ["Ingeniería de Sistemas", 0.0, 26], ["Promoción 2026", -0.085, 20]]:
		var text := Label3D.new()
		text.text = line[0]
		text.font_size = line[2]
		text.pixel_size = 0.0015
		text.modulate = Color(0.3, 0.2, 0.12)
		text.outline_size = 0
		text.double_sided = false
		text.position = Vector3(0, line[1], 0.019)
		diploma.add_child(text)


func _prop(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg := Vector3.ZERO) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = _flat(color)
	mesh.position = pos
	mesh.rotation_degrees = rot_deg
	parent.add_child(mesh)


func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func starting_furniture() -> Array[Dictionary]:
	const FLOOR := 0.115
	const DESK_TOP := FLOOR + 0.760
	var house := $House as Node3D
	var layout: Array[Dictionary] = []
	for entry in [
		[&"escritorio", Vector3(2.55, FLOOR, -1.42), -PI * 0.5],
		[&"computer_basic_laptop", Vector3(2.41, DESK_TOP, -1.42), -PI * 0.5],
		[&"silla", Vector3(1.62, FLOOR, -1.42), PI * 0.5],
		[&"silla", STARTER_WALL_CHAIR_POSITION, STARTER_WALL_CHAIR_YAW],
		[&"cama_individual", Vector3(-2.36, FLOOR, -1.51), 0.0],
		# The token-guard poster on the east wall, behind the creator's stand.
		[&"decoracion_poster_token", Vector3(2.999, 1.05, 1.7), -PI * 0.5, true],
	]:
		layout.append({"product": entry[0], "wall": entry.size() == 4,
			"pose": house.global_transform * Transform3D(Basis(Vector3.UP, entry[2]), entry[1])})
	return layout


func audio_place_at(point: Vector3) -> StringName:
	for path: NodePath in FURNISHING_INTERIORS:
		var building := get_node(path) as Node3D
		var interior: AABB = FURNISHING_INTERIORS[path]
		if interior.has_point(building.to_local(point)):
			return INTERIOR_AUDIO[path]
	for shop: Node3D in _shop_audio_bounds:
		if _shop_audio_bounds[shop].has_point(shop.to_local(point)):
			return &"d2" if shop.name == &"d2" else &"ntronix"
	return &"street"


func encloses_furniture(pose: Transform3D, bounds: AABB) -> bool:
	for path: NodePath in FURNISHING_INTERIORS:
		var building := get_node(path) as Node3D
		var interior: AABB = FURNISHING_INTERIORS[path]
		var local_bounds := building.global_transform.affine_inverse() * pose * bounds
		if interior.encloses(local_bounds):
			return true
	return false


func resolve_saved_furniture_pose(product: StringName, pose: Transform3D) -> Transform3D:
	var house := $House as Node3D
	if product == &"sofa_tres_puestos":
		var old_sofa := house.global_transform * Transform3D(Basis(Vector3.UP, PI), LEGACY_STARTER_SOFA_POSITION)
		if pose.is_equal_approx(old_sofa):
			pose.origin = house.to_global(STARTER_SOFA_POSITION)
	elif product == &"silla":
		var beside_desk := house.global_transform * Transform3D(
			Basis(Vector3.UP, LEGACY_SECOND_CHAIR_YAW), LEGACY_SECOND_CHAIR_POSITION)
		var on_door_wall := house.global_transform * Transform3D(
			Basis(Vector3.UP, LEGACY_DOOR_WALL_CHAIR_YAW), LEGACY_DOOR_WALL_CHAIR_POSITION)
		var old_starter_wall := house.global_transform * Transform3D(
			Basis(Vector3.UP, STARTER_WALL_CHAIR_YAW), LEGACY_STARTER_WALL_CHAIR_POSITION)
		if pose.is_equal_approx(beside_desk) or pose.is_equal_approx(on_door_wall) \
				or pose.is_equal_approx(old_starter_wall):
			pose = house.global_transform * Transform3D(
				Basis(Vector3.UP, STARTER_WALL_CHAIR_YAW), STARTER_WALL_CHAIR_POSITION)
	return pose


func _shop(shop: Node3D, id: StringName, at: Vector3, angle: float) -> void:
	shop.position = at
	shop.rotation.y = angle
	for child in shop.get_children():
		_remove(child)
	var building := _model(shop, String(id), Vector3.ZERO, 12.0)
	var floor_mesh := building.find_child("Piso*", true, false) as MeshInstance3D
	var floor := building.global_transform.affine_inverse() * floor_mesh.global_transform * floor_mesh.get_aabb()
	building.position.y = BUILDING_FLOOR_HEIGHT - floor.end.y
	var interior_height := NT_UPPER_Y + NT_UPPER_WALL if id == &"ntronix" else 5.26
	_shop_audio_bounds[building] = AABB(Vector3(floor.position.x + 0.2, floor.end.y, floor.position.z + 0.2),
		Vector3(floor.size.x - 0.4, interior_height, floor.size.z - 0.4))
	if id == &"ntronix":
		# The authored shop is single-storey. The upper showroom replaces its
		# removable roof, so the old lid must not keep a static collider.
		_strip_ntronix_roof(building)
		# Keep the authored glass for the upper showroom before the facade clear.
		building.set_meta(&"showroom_glass",
			_first_material(building, "Vidrios de fachada", Color("89b8c9"), true))
	_clear_building_glass(building)
	_building_shell(building)
	_door(building, "EntranceDoor", "Entrada principal", true)
	_entry_ramp(building, 0.0, 1.25, floor.end.z - 0.02, floor.end.y)
	var interior := Node3D.new()
	interior.name = "Interior"
	interior.position.y = floor.end.y
	building.add_child(interior)
	if id == &"d2":
		for x in [-3.2, 3.2]:
			var light := OmniLight3D.new()
			light.position = Vector3(x, 2.8, -0.45)
			light.omni_range = 6.0
			light.light_energy = 0.65
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 16.0
			light.distance_fade_length = 8.0
			interior.add_child(light)
		_quiet_ceiling_lamps(building)
		await _stock_d2(interior)
	else:
		var props := Node3D.new()
		props.name = "InteriorProps"
		interior.add_child(props)
		for x in [-3.2, 3.2]:
			var light := OmniLight3D.new()
			light.position = Vector3(x, 2.8, -0.45)
			light.omni_range = 6.0
			light.light_energy = 0.65
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 16.0
			light.distance_fade_length = 8.0
			props.add_child(light)
		await _stock_ntronix(interior, props)
		await BuildPacer.breathe()
		await _ntronix_upper(interior, props, building)


## The D2 ceiling lamps are thin shells sitting on the roof. Folded into the
## sun's shadow map they fight the ceiling, and that contact shadow swims as
## soon as the camera moves. They stay visible and lit.
func _quiet_ceiling_lamps(building: Node3D) -> void:
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if not label.begins_with("Bombillo de techo") and not label.begins_with("Portalámpara de techo"):
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if not material is BaseMaterial3D:
				continue
			var quiet := (material as BaseMaterial3D).duplicate() as BaseMaterial3D
			quiet.disable_receive_shadows = true
			mesh.set_surface_override_material(surface, quiet)


## The authored Ntronix has a removable roof mesh. Removing it before the shell
## collision pass lets the session-built deck replace it without invisible
## geometry above the staircase.
func _strip_ntronix_roof(building: Node3D) -> void:
	var doomed: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Cubierta") or label.begins_with("Techo") or label.begins_with("Cielorraso") \
				or label.begins_with("Bombillo de techo") or label.begins_with("Portalámpara de techo"):
			doomed.append(mesh)
	for mesh in doomed:
		_remove(mesh)


func _office(office: Node3D, model: String, at: Vector3, angle: float, enterprise: bool) -> void:
	office.position = at
	office.rotation.y = angle
	if enterprise:
		office.scale = ENTERPRISE_SCALE
	for path in [^"Shell", ^"Stairs", ^"Partitions", ^"Facade"]:
		var old_section := office.get_node_or_null(path)
		if old_section != null:
			_remove(old_section)
	var building := _model(office, model, Vector3.ZERO)
	_trim_office_facade(building, enterprise)
	_fit_balcony_decks(building, enterprise)
	_clear_building_glass(building)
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
	_office_glazing(building, enterprise)
	_align_office_gameplay(office, enterprise)


func _fit_balcony_decks(building: Node3D, enterprise: bool) -> void:
	var landing_prefix := "Rellano interior del balcón" if enterprise else "Rellano de acceso al balcón"
	var deck := _first_material(building, landing_prefix, Color("99918a"), false)
	# These landings double the top face of the interior slab and the balcony lip.
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with(landing_prefix) or (enterprise and label.begins_with("Jambas hasta umbral")):
			_remove(mesh)
	if enterprise:
		for floor_y in [3.50, 6.58]:
			_nt_box(building, Vector3(10.4, 0.16, 0.16), Vector3(0, floor_y - 0.08, 4.43),
				deck, true, "BalconyThreshold")
	else:
		_nt_box(building, Vector3(7.65, 0.15, 0.12), Vector3(0, 3.095, 3.335),
			deck, true, "BalconyThreshold")


func _office_glazing(building: Node3D, enterprise: bool) -> void:
	var glass := _transparent_glass_material(0.32)
	var frame := _flat_material(Color("323b44"))
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with("Puerta del balcón") or label.begins_with("Balcón piso"):
			if label.contains("Vidrio"):
				mesh.material_override = glass
			elif label.contains("Perfil") or label.contains("Riel") or label.contains("Guía"):
				mesh.material_override = frame
	if enterprise:
		var balcony_gaps: Array[Vector2] = [Vector2(-2.855, 3.07), Vector2(2.855, 3.07)]
		var edges := Vector2(-4.45, 4.38)
		var wall := _first_material(building, "Muros laterales", Color("e3e1dd"), false)
		# The sill band occupies 6.42–6.58. End the opaque walls at its underside
		# so the exterior has one surface along both sides and the rear.
		_office_side_walls(building, 10.60, edges, 3.50, 6.42, wall)
		_office_glass_floor(building, 10.60, edges, 3.50, 6.42, 5.695,
			balcony_gaps, false, 4.56, glass, frame, "EnterpriseF2Glass")
		_office_glass_floor(building, 10.60, edges, 6.58, 9.48, 8.775,
			balcony_gaps, true, 4.56, glass, frame, "EnterpriseF3Glass")
		_nt_box(building, Vector3(10.40, 0.16, 0.20),
			Vector3(0, 6.50, edges.x), frame, true, "EnterpriseSlabEdge")
		for side in [-1.0, 1.0]:
			_nt_box(building, Vector3(0.20, 0.16, 9.06),
				Vector3(side * 5.30, 6.50, -0.02), frame, true, "EnterpriseSlabEdge")
	else:
		var edges := Vector2(-3.375, 3.35)
		var wall := _first_material(building, "Muros laterales", Color("cf9b78"), false)
		_office_side_walls(building, 7.86, edges, 3.17, 5.72, wall)
		var rear_wall := _nt_box(building, Vector3(7.66, 2.55, 0.20),
			Vector3(0, 4.445, edges.x), wall, true, "StartupBackWall")
		_share_wall_collision(rear_wall)
		_office_glass_floor(building, 7.86, edges, 3.17, 5.72, 5.125,
			[Vector2(-0.0055, 1.211)], false, 3.56, glass, frame, "StartupF2Glass")


func _office_side_walls(building: Node3D, width: float, edges: Vector2, bottom: float,
		top: float, material: Material) -> void:
	for side in [-1.0, 1.0]:
		var wall := _nt_box(building, Vector3(0.20, top - bottom, edges.y - edges.x),
			Vector3(side * width * 0.5, (bottom + top) * 0.5, (edges.x + edges.y) * 0.5),
			material, true, "OfficeSideWall")
		_share_wall_collision(wall)


func _office_glass_floor(building: Node3D, width: float, edges: Vector2, floor_y: float,
		ceiling_y: float, lintel_y: float, gaps: Array[Vector2], wrap: bool, reveal_z: float,
		glass: Material, frame: Material, prefix: String) -> void:
	var height := ceiling_y - floor_y
	var y := (floor_y + ceiling_y) * 0.5
	const CORNER := 0.16
	_glass_wall(building, width - CORNER, height, Vector3(0, y, edges.y), 0, glass, frame, gaps, prefix)
	for gap in gaps:
		_glass_wall(building, gap.y, ceiling_y - lintel_y,
			Vector3(gap.x, (lintel_y + ceiling_y) * 0.5, edges.y), 0, glass, frame, [], prefix, false)
		var reveal_start := edges.y + 0.10
		var jamb_height := lintel_y - floor_y
		var reveal_center := (reveal_start + reveal_z) * 0.5
		_nt_box(building, Vector3(gap.y, 0.07, reveal_z - reveal_start),
			Vector3(gap.x, lintel_y + 0.035, reveal_center), frame, false, "BalconyLintel")
		for side in [-1.0, 1.0]:
			_nt_box(building, Vector3(0.075, jamb_height, reveal_z - reveal_start),
				Vector3(gap.x + side * (gap.y * 0.5 + 0.0375), floor_y + jamb_height * 0.5, reveal_center),
				frame, false, "BalconyJamb")
	for side in [-1.0, 1.0]:
		_nt_box(building, Vector3(CORNER, height, CORNER), Vector3(side * width * 0.5, y, edges.y + 0.03),
			frame, false, prefix + "Corner")
	if wrap:
		_glass_wall(building, width - CORNER, height, Vector3(0, y, edges.x), PI, glass, frame, [], prefix)
		for side in [-1.0, 1.0]:
			var x: float = side * width * 0.5
			_glass_wall(building, edges.y - edges.x - CORNER, height, Vector3(x, y, (edges.x + edges.y) * 0.5),
				side * PI * 0.5, glass, frame, [], prefix)
			_nt_box(building, Vector3(CORNER, height, CORNER), Vector3(x, y, edges.x - 0.03),
				frame, false, prefix + "Corner")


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
			_share_wall_collision(mesh)
			continue
		if label.contains("Pasamanos") or label.contains("Baranda"):
			mesh.create_trimesh_collision()
			continue
		for prefix in prefixes:
			if label.begins_with(prefix):
				mesh.create_trimesh_collision()
				break


func _share_wall_collision(mesh: MeshInstance3D) -> void:
	for child in mesh.get_children():
		var existing := child as StaticBody3D
		if existing == null:
			continue
		existing.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.SUN_OCCLUSION
		for shape_node in existing.get_children():
			if shape_node is CollisionShape3D and shape_node.shape is ConcavePolygonShape3D:
				(shape_node.shape as ConcavePolygonShape3D).backface_collision = false
		return
	var body := StaticBody3D.new()
	body.name = "ShellCollision"
	body.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.SUN_OCCLUSION
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var surface := mesh.mesh.create_trimesh_shape()
	surface.backface_collision = false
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
	var kind: StringName = &"automatic" if automatic else &"hinged"
	if id.begins_with("BalconyDoor") or id == "BathroomDoor":
		kind = &"glass"
	door.motion_started.connect(door_motion.emit.bind(kind))


func _entry_ramp(building: Node3D, x: float, half_width: float, z: float, floor_y: float) -> void:
	var bounds := AABB(Vector3(x - half_width, 0, 0), Vector3(half_width * 2.0, 0, 0))
	var lawn := building.to_local(Vector3(building.global_position.x, LAWN_HEIGHT, building.global_position.z)).y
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


func _ntronix_access(roundabout: Node3D) -> void:
	var sidewalk := roundabout.find_child("Andén de esquina", true, false) as MeshInstance3D
	var access := Node3D.new()
	access.name = "NtronixAccess"
	var path := NTRONIX_ACCESS
	access.position = Vector3(path.position.x, 0, path.get_center().y)
	access.rotation.y = PI * 0.5
	add_child(access)
	var span := AABB(Vector3(-path.size.y * 0.5, 0, 0), Vector3(path.size.y, 0, 0))
	var faces := _stair_quad(span, 0.0, 1.0, 0.212, LAWN_HEIGHT + 0.008)
	faces.append_array(_stair_quad(span, 1.0, path.size.x, LAWN_HEIGHT + 0.008, LAWN_HEIGHT + 0.008))
	_paved_surface(access, faces, sidewalk.get_active_material(0))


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


func office_entrance(stage: StringName) -> Node3D:
	if stage == &"startup":
		return $StartupOffice/two_story_house/EntranceDoor
	return $EnterpriseOffice/three_story_luxury_building/EntranceDoor


func office_room_at(point: Vector3) -> StringName:
	for rooms: Node3D in [$StartupOffice/Rooms, $EnterpriseOffice/Rooms]:
		for room in rooms.get_children():
			var volume := room.get_node(^"Volume") as CollisionShape3D
			var half := (volume.shape as BoxShape3D).size * 0.5
			if AABB(-half, half * 2.0).has_point(volume.to_local(point)):
				return room.room_id
	return &""


## Path from the client chair out the house door. OfficeWorker reverses it,
## so the visitor appears outside and walks in.
func house_visitor_route(chair: Vector3, facing: Vector3) -> PackedVector3Array:
	var house := $House as Node3D
	var side := facing.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized() * 0.62
	var route := PackedVector3Array()
	route.append(chair + side)
	route.append(house.to_global(Vector3(1.46, 0.115, 2.2)))
	var door := _office_staff_ground(house.to_global(Vector3(1.46, 0.115, 4.4)))
	route.append(door)
	route.append_array(house_stroll_from(door))
	return route


## Points that keep walking away from the house, out on the ground.
func house_stroll_from(from: Vector3) -> PackedVector3Array:
	var house := $House as Node3D
	var out := house.global_basis.z
	out.y = 0.0
	if out.length_squared() < 0.0001:
		out = Vector3.FORWARD
	out = out.normalized()
	var side := out.cross(Vector3.UP).normalized()
	var bend := side * sin(from.x * 0.35 + from.z * 0.2)
	var points := PackedVector3Array()
	var cursor := from
	for step: float in [8.0, 16.0, 28.0]:
		var aim := _office_staff_ground(from + out * step + bend)
		var steered := steer_walk(cursor, aim)
		if steered.distance_to(cursor) < 0.45:
			steered = steer_walk(cursor, _office_staff_ground(from + out * step - side * 4.0))
		if steered.distance_to(cursor) < 0.45:
			break
		points.append(steered)
		cursor = steered
	return points


## Next step toward [param to] that does not cross a wall. Returns [param from]
## when every sidestep is blocked, so the walker skips the point.
func steer_walk(from: Vector3, to: Vector3) -> Vector3:
	if _office_staff_clear(from, to):
		return to
	var flat := to - from
	flat.y = 0.0
	if flat.length_squared() < 0.01:
		return from
	var direction := flat.normalized()
	var side := direction.cross(Vector3.UP)
	var reach := minf(flat.length(), 3.0)
	for offset: float in [1.4, -1.4, 2.6, -2.6, 3.8, -3.8]:
		var candidate := _office_staff_ground(from + direction * reach + side * offset)
		if _office_staff_clear(from, candidate):
			return candidate
	return from


func office_staff_route(room: StringName, chair: Vector3, facing: Vector3) -> PackedVector3Array:
	var enterprise := String(room).begins_with("enterprise_")
	var office: Node3D = $EnterpriseOffice if enterprise else $StartupOffice
	var floor_number := String(room).get_slice("_", 1).trim_prefix("f").to_int()
	var levels := [0.115, 3.50, 6.58] if enterprise else [0.115, 3.17]
	var front := 4.53 if enterprise else 3.45
	var route := PackedVector3Array()
	var side := facing.cross(Vector3.UP) * 0.62
	var first := chair + side
	if not _office_staff_clear(chair, first):
		first = chair - side
	route.append(first)
	if not _append_office_stairs(route, office, enterprise, floor_number, 0):
		return PackedVector3Array()
	if not _append_office_walk(route, office.to_global(Vector3(0, levels[0], front - 0.85)), office, front):
		return PackedVector3Array()
	route.append(office.to_global(Vector3(0, levels[0], front + 0.25)))
	var apron := office.to_global(Vector3(0, levels[0], front + 1.20))
	var direction := office.global_basis.z.normalized()
	route.append(_office_staff_ground(apron))
	# Leave the lot along the same exit and continue past the roundabout.
	var lane := direction.cross(Vector3.UP)
	for index in range(1, 9):
		var at := apron + direction * minf(float(index) * 1.1, 4.0) + lane * maxf(float(index - 3), 0.0) * 3.4
		route.append(_office_staff_ground(at))
	return route


func meeting_walk(place: StringName, from: Vector3, to: Vector3, walker: RID) -> PackedVector3Array:
	var enterprise := place == &"enterprise"
	var building: Node3D = $House if place == &"home" else ($EnterpriseOffice if enterprise else $StartupOffice)
	var front := 2.88 if place == &"home" else (4.53 if enterprise else 3.45)
	var reverse := to.y > from.y + 1.0
	var start := to if reverse else from
	var finish := from if reverse else to
	var route := PackedVector3Array([start])
	if place != &"home" and start.y > finish.y + 1.0:
		var floor_from := String(office_room_at(start + Vector3.UP * 0.18)).get_slice("_", 1).trim_prefix("f").to_int()
		var floor_to := String(office_room_at(finish + Vector3.UP * 0.18)).get_slice("_", 1).trim_prefix("f").to_int()
		if not _append_office_stairs(route, building, enterprise, floor_from, floor_to, walker):
			return PackedVector3Array()
	if not _append_office_walk(route, finish, building, front, walker):
		return PackedVector3Array()
	if reverse:
		route.reverse()
	return route.slice(1)


func _append_office_stairs(
	route: PackedVector3Array, office: Node3D, enterprise: bool, from: int, to: int, walker := RID()
) -> bool:
	var levels := [0.115, 3.50, 6.58] if enterprise else [0.115, 3.17]
	var landings := [1.8075, 5.04] if enterprise else [1.6425]
	var front := 4.53 if enterprise else 3.45
	var lower_x := -4.385 if enterprise else -3.01
	var upper_x := -2.855 if enterprise else -1.48
	var landing_z := -2.23 if enterprise else -1.65
	var flight_north := -1.65 if enterprise else -1.05
	var flight_south := 1.23 if enterprise else 1.83
	for level in range(from, to, -1):
		var upper := office.to_global(Vector3(upper_x, levels[level], flight_south + 0.28))
		if not _append_office_walk(route, upper, office, front, walker):
			return false
		for point in [
			Vector3(upper_x, levels[level], flight_south),
			Vector3(upper_x, landings[level - 1], flight_north),
			Vector3(upper_x, landings[level - 1], landing_z),
			Vector3(lower_x, landings[level - 1], landing_z),
			Vector3(lower_x, landings[level - 1], flight_north),
			Vector3(lower_x, levels[level - 1], flight_south),
			Vector3(lower_x, levels[level - 1], flight_south + 0.28),
		]:
			route.append(office.to_global(point))
	return true


## Drops the cached office walk graphs. Call it whenever furniture is placed, moved or stored.
func invalidate_office_navigation() -> void:
	_office_walk_graphs.clear()


## How many office walk graphs have been built so far (tests).
func office_walk_graph_builds() -> int:
	return _office_walk_graph_builds


## How many office walk graphs are cached right now (tests).
func office_walk_graph_count() -> int:
	return _office_walk_graphs.size()


func _append_office_walk(route: PackedVector3Array, target: Vector3, office: Node3D, front: float, walker := RID()) -> bool:
	var start := route[route.size() - 1]
	if _office_walk_clear(start, target, walker) and _office_staff_has_floor(start, target):
		route.append(target)
		return true
	return _append_cached_office_walk(route, target, office, front, walker)


## Floor graph of [param office] at the height of [param y] (local): one point per walkable
## cell, joined to its left and upper neighbours when the straight line is clear. A walker
## with a body excludes only itself from the rays, so what blocks an edge depends on who
## is standing where: each body gets its own graph (key), and the walkers without one share
## a graph. The cache is capped so visitors that already left do not pile up.
func _office_walk_graph(office: Node3D, front: float, y: float, walker: RID) -> AStar3D:
	var key := "%s:%d:%d" % [office.name, roundi(y * 20.0), walker.get_id() if walker.is_valid() else 0]
	if _office_walk_graphs.has(key):
		return _office_walk_graphs[key]
	_office_walk_graph_builds += 1
	while _office_walk_graphs.size() >= MAX_OFFICE_WALK_GRAPHS:
		_office_walk_graphs.erase(_office_walk_graphs.keys()[0])
	var graph := AStar3D.new()
	var grid := {}
	var step := 0.52
	var width := 5.0 if front > 4.0 else 3.4
	var level := roundi(y * 20.0) / 20.0
	for row in range(-ceili(front / step), ceili(front / step)):
		for column in range(-ceili(width / step), ceili(width / step)):
			var local := Vector3(column * step, level, row * step)
			if absf(local.x) > width or absf(local.z) > front - 0.25:
				continue
			var point := office.to_global(local)
			var floor_at := _office_staff_ground(point)
			if absf(floor_at.y - point.y) > 0.08:
				continue
			var cell := Vector2i(column, row)
			var id := graph.get_available_point_id()
			graph.add_point(id, point)
			grid[cell] = id
			for previous in [cell + Vector2i.LEFT, cell + Vector2i.UP]:
				if grid.has(previous) and _office_walk_clear(point, graph.get_point_position(grid[previous]), walker):
					graph.connect_points(id, grid[previous])
	_office_walk_graphs[key] = graph
	return graph


## Walk through the cached floor graph. The start and the target are joined to the cells
## around them for this request only.
func _append_cached_office_walk(route: PackedVector3Array, target: Vector3, office: Node3D, front: float, walker: RID) -> bool:
	var start := route[route.size() - 1]
	var graph := _office_walk_graph(office, front, office.to_local(target).y, walker)
	var start_id := graph.get_available_point_id()
	graph.add_point(start_id, start)
	var target_id := graph.get_available_point_id()
	graph.add_point(target_id, target)
	for endpoint_id: int in [start_id, target_id]:
		var endpoint := graph.get_point_position(endpoint_id)
		for id in graph.get_point_ids():
			if id == start_id or id == target_id:
				continue
			var point := graph.get_point_position(id)
			if point.distance_squared_to(endpoint) < 0.90 and _office_walk_clear(point, endpoint, walker):
				graph.connect_points(id, endpoint_id)
	var path := graph.get_point_path(start_id, target_id)
	graph.remove_point(start_id)
	graph.remove_point(target_id)
	if path.is_empty():
		return false
	route.append_array(path.slice(1))
	return true


func _office_walk_clear(from: Vector3, to: Vector3, walker: RID) -> bool:
	if not walker.is_valid():
		return _office_staff_clear(from, to)
	var side := (to - from).cross(Vector3.UP).normalized() * 0.22
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [side, Vector3.ZERO, -side]:
		for height: float in [0.32, 0.78]:
			var raised := offset + Vector3.UP * height
			var query := PhysicsRayQueryParameters3D.create(from + raised, to + raised, 1, [walker])
			query.hit_from_inside = true
			if not space.intersect_ray(query).is_empty():
				return false
	return true


func _office_staff_clear(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return true
	var raised := Vector3.UP * 0.65
	var query := PhysicsRayQueryParameters3D.create(from + raised, to + raised, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _office_staff_has_floor(from: Vector3, to: Vector3) -> bool:
	var samples := ceili(from.distance_to(to) / 0.45)
	for index in range(1, samples):
		var point := from.lerp(to, float(index) / samples)
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.14, point - Vector3.UP * 0.15, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return false
	return true


func _office_staff_ground(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.6, point - Vector3.UP * 2.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else point


func staff_passage_doors(position: Vector3, room: StringName) -> bool:
	var stage := StringName(String(room).get_slice("_", 0))
	var office: Node3D = $EnterpriseOffice if stage == &"enterprise" else $StartupOffice
	var front := 4.53 if stage == &"enterprise" else 3.45
	var local := office.to_local(position)
	if absf(local.x) > 0.9 or local.y > 0.9 or absf(local.z - front) > 1.25:
		return false
	return not office_entrance(stage).open_for_staff()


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


## Shop signs and facade windows glow after dusk (ART-012), on the street lamps' schedule.
func _light_facades_at_night() -> void:
	for site: Node3D in [$D2, $Ntronix, $House, $StartupOffice, $EnterpriseOffice]:
		var glow := NightEmissiveScript.new() as Node
		glow.name = "NightEmissive"
		site.add_child(glow)
		glow.call(&"bind", site)


func _stock_d2(interior: Node3D) -> void:
	var groceries := Node3D.new()
	groceries.name = "GroceryAisles"
	interior.add_child(groceries)
	for x: float in [-3.55, -1.25, 1.05]:
		var aisle := Node3D.new()
		aisle.name = "Gondola"
		aisle.position.x = x
		groceries.add_child(aisle, true)
		_fixture(aisle, "double_sided_gondola_shelf_d2", Vector3(0, 0, -1.32), 1.64, PI * 0.5)
		if x < -2.0:
			_fixture(aisle, "stocked_shelf_d2", Vector3(-0.27, 0, 0.38), 1.64, -PI * 0.5)
			var snacks := _model(aisle, "empty_shelf_d2", Vector3(0.27, 0, 0.38), 1.64, PI * 0.5)
			_stock_snack_shelf(snacks)
		else:
			_fixture(aisle, "double_sided_gondola_shelf_d2", Vector3(0, 0, 0.38), 1.64, PI * 0.5)
	var cold_section := Node3D.new()
	cold_section.name = "ColdDrinks"
	cold_section.position.z = -3.72
	interior.add_child(cold_section)
	for x: float in [-3.12, -1.24, 0.64, 2.52]:
		var cooler := D2DrinkCooler.new()
		cooler.name = "UprightCooler"
		cooler.position.x = x
		cold_section.add_child(cooler, true)
	var sign := Label3D.new()
	sign.text = "BEBIDAS FRÍAS"
	sign.font_size = 46
	sign.pixel_size = 0.006
	sign.outline_size = 5
	sign.position = Vector3(-0.30, 2.43, 0.33)
	cold_section.add_child(sign)
	_d2_freezer_aisle(interior)
	await _checkout(interior, Vector3(3.62, 0, 2.62), &"shop_d2")


## Two facing rows of chest freezers east of the gondolas, parallel to them and
## sized like them. Plain holders (no script, no group) keep the meshes batchable.
func _d2_freezer_aisle(interior: Node3D) -> void:
	var aisle := Node3D.new()
	aisle.name = "FreezerAisle"
	interior.add_child(aisle)
	for i in D2_FREEZER_ROWS_X.size():
		var row := Node3D.new()
		row.name = "WestRow" if i == 0 else "EastRow"
		aisle.add_child(row)
		# The rows face each other across their shared aisle.
		var yaw := PI * 0.5 if i == 0 else -PI * 0.5
		for z in D2_FREEZER_ROW_Z:
			_fixture(row, "chest_cooler_d2", Vector3(D2_FREEZER_ROWS_X[i], 0, z), D2_FREEZER_LENGTH, yaw)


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


## D2 shelf state for the save (A20-014): the sold-out units, as indices in
## the fixed order the shelves are stocked, and the next restock day.
func get_d2_stock_state() -> Dictionary:
	var sold: Array[int] = []
	for index in _d2_stock.size():
		# Visibility, not interaction: the session also disables units the
		# tutorial locks, and those are still on the shelf.
		if not (_d2_stock[index].get_parent() as Node3D).visible:
			sold.append(index)
	return {"sold_units": sold, "next_restock": _next_d2_restock}


## Restores [method get_d2_stock_state]. An empty state (a new game, or a save
## from before 1.1) changes nothing. Indices past the current shelves are
## ignored, so a later build with fewer units still loads.
func set_d2_stock_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var sold: Array = state.get("sold_units", [])
	_next_d2_restock = int(state.get("next_restock", 0))
	for index in _d2_stock.size():
		_set_d2_unit_available(_d2_stock[index], not sold.has(index))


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


func _stock_ntronix(interior: Node3D, props: Node3D) -> void:
	# Ground floor keeps the technology. All four computer tiers use the
	# player-authored laptop models; no desktop, workstation or tower prop is
	# shown or sold in the playtest showroom.
	var rows := [
		[Vector3(-3.95, 0, 1.34), true, [
			[&"", "phone_tier1", 0.15], [&"celular_nivel_2", "phone_tier2", 0.15],
			[&"celular_nivel_3", "phone_tier3", 0.15]]],
		[Vector3(-3.95, 0, -0.66), true, [
			[&"vaper_nivel_1", "vape_tier1", 0.10], [&"vaper_nivel_2", "vape_tier2", 0.10],
			[&"vaper_nivel_3", "vape_tier3", 0.10]]],
		[Vector3(-3.95, 0, -2.85), false, [
			[&"computer_basic_laptop", "laptop", 0.36], [&"computer_desktop", "laptop_tier2", 0.38],
			[&"computer_workstation", "laptop_tier3", 0.40], [&"computer_high_end_tower", "laptop_tier4_behemoth", 0.44]]],
	]
	for row in rows:
		var at: Vector3 = row[0]
		var podiums: bool = row[1]
		var items: Array = row[2]
		var table := _fixture(props, "display_table", at, 2.28, 0.0, podiums)
		var height := _bounds(table).end.y - (0.045 if podiums else 0.0)
		for index in items.size():
			var item: Array = items[index]
			var x := (index - 1) * 0.70 if podiums else (index - (items.size() - 1) * 0.5) * 0.55
			var location := at + Vector3(x, height, 0.30 if podiums else 0.12)
			var sample := _model(props, item[1], location, item[2])
			if String(item[1]).begins_with("laptop"):
				var animated := LaptopRgb.prepare(sample, item[0])
				LaptopRgb.attach_driver(sample, animated, index * 0.18)
			if item[1].begins_with("phone_"):
				sample.rotation.y = PI - 0.22
			if item[0] != &"":
				_display_product(sample, &"ntronix", item[0])
			else:
				var label := Label3D.new()
				label.text = "Celular básico\nIncluido"
				label.font_size = 20
				label.pixel_size = 0.0025
				label.outline_size = 8
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				props.add_child(label)
				label.position = location + Vector3(0, _bounds(sample).end.y + 0.075, 0.12)
	var waste_table := _fixture(props, "display_table", Vector3(-0.85, 0, -2.85), 2.28, 0.0, false)
	var waste_sample := make_furniture(props, &"wastestation",
		Vector3(-0.85, _bounds(waste_table).end.y, -2.73))
	_display_product(waste_sample, &"ntronix", &"wastestation")
	# Keep checkout and clerk as direct children of Interior (expected by showroom
	# layout tests); interior culling toggles them alongside InteriorProps.
	await _checkout(interior, Vector3(NT_STAIR_X0 - 1.16, 0, -1.55), &"shop_ntronix")
	var upstairs := Label3D.new()
	upstairs.text = "MUEBLES Y DECORACIÓN · PISO 2"
	upstairs.font_size = 28
	upstairs.pixel_size = 0.004
	upstairs.outline_size = 8
	upstairs.modulate = Color("f2f5f7")
	upstairs.position = Vector3(3.55, 2.15, 1.22)
	props.add_child(upstairs)


## Second storey of Ntronix: a 14 x 10 m showroom over the authored shop, with a
## two-flight stair that replaces the removable roof. Every sellable household
## model has one physical sample here so the player can inspect the real size.
func _ntronix_upper(interior: Node3D, props: Node3D, building: Node3D) -> void:
	var upper_shell := Node3D.new()
	upper_shell.name = "UpperShell"
	interior.add_child(upper_shell)
	var floor_material := _first_material(building, "Piso", Color("3d4248"), false)
	var wall_material := _first_material(building, "Muros laterales", Color("26323a"), false)
	var glass_material: Material = building.get_meta(&"showroom_glass", null)
	if glass_material == null:
		glass_material = _first_material(building, "Vidrios de fachada", Color("89b8c9"), true)
	if glass_material is StandardMaterial3D:
		var clear_glass := (glass_material as StandardMaterial3D).duplicate() as StandardMaterial3D
		clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear_glass.albedo_color.a = 0.28
		clear_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		glass_material = clear_glass
	var dark := _flat_material(Color("1d262d"))
	var steel := _flat_material(Color("525d64"))
	var brand := _flat_material(Color("e07b35"))
	var deck_y := NT_UPPER_Y - 0.08
	var landing_y := NT_STAIR_RISE * NT_STAIR_STEPS
	# Exterior shell stays visible under UpperShell when InteriorProps is culled.
	# Three slabs leave the open 3.4 m stair mouth (x 2.5..5.9, z -3.8..0.8)
	# free; the old right-hand strip that read as an empty corridor is gone.
	_nt_box(upper_shell, Vector3(9.5, 0.16, 10.0), Vector3(-2.25, deck_y, 0.0), floor_material)
	_nt_box(upper_shell, Vector3(3.4, 0.16, 4.2), Vector3(4.20, deck_y, 2.9), floor_material)
	_nt_box(upper_shell, Vector3(3.4, 0.16, 1.2), Vector3(4.20, deck_y, -4.4), floor_material)
	# Perimeter walls and roof, all pulled in to the new east wall at x=5.9.
	_nt_box(upper_shell, Vector3(13.0, NT_UPPER_WALL, 0.14), Vector3(-0.55, NT_UPPER_Y + NT_UPPER_WALL * 0.5, -5.06), wall_material)
	_nt_box(upper_shell, Vector3(0.14, NT_UPPER_WALL, 10.2), Vector3(-7.06, NT_UPPER_Y + NT_UPPER_WALL * 0.5, 0.0), wall_material)
	_nt_box(upper_shell, Vector3(0.14, NT_UPPER_WALL, 10.2), Vector3(5.90, NT_UPPER_Y + NT_UPPER_WALL * 0.5, 0.0), wall_material)
	_nt_box(upper_shell, Vector3(12.9, NT_UPPER_WALL - 0.2, 0.08), Vector3(-0.55, NT_UPPER_Y + (NT_UPPER_WALL - 0.2) * 0.5, 5.02), glass_material)
	for x in range(-6, 6, 2):
		_nt_box(upper_shell, Vector3(0.09, NT_UPPER_WALL, 0.15), Vector3(float(x), NT_UPPER_Y + NT_UPPER_WALL * 0.5, 5.08), dark, false)
	# The kick and brand strips reach 2 cm past the glass's inner face: flush
	# with it, the double-sided glass z-fought with both strips.
	_nt_box(upper_shell, Vector3(12.9, 0.26, 0.20), Vector3(-0.55, NT_UPPER_Y + 0.13, 5.06), dark, false)
	_nt_box(upper_shell, Vector3(12.9, 0.46, 0.18), Vector3(-0.55, NT_UPPER_Y + NT_UPPER_WALL - 0.10, 5.05), brand, false)
	_nt_box(upper_shell, Vector3(13.0, 0.14, 10.2), Vector3(-0.55, NT_UPPER_Y + NT_UPPER_WALL + 0.07, 0.0), dark)
	# The staircase is open against the east wall: no stairwell walls, no
	# central divider. The deck opening only gets low glass guards, and the
	# two flights get sloped guards so neither can be stepped off sideways.
	_nt_railing(props, Vector3(0.08, 1.10, 4.6), Vector3(NT_STAIR_X0, NT_UPPER_Y + 0.55, -1.5), glass_material, steel)
	_nt_railing(props, Vector3(0.08, 1.10, 4.6), Vector3(NT_STAIR_X1, NT_UPPER_Y + 0.55, -1.5), glass_material, steel)
	_nt_railing(props, Vector3(3.4, 1.10, 0.08), Vector3(4.20, NT_UPPER_Y + 0.55, -3.8), glass_material, steel)
	# The front edge only guards the drop above the lower flight; the upper
	# flight lands there, so its 2.5..4.1 top must stay open to the deck.
	_nt_railing(props, Vector3(1.8, 1.10, 0.08), Vector3(5.00, NT_UPPER_Y + 0.55, 0.8), glass_material, steel)
	_nt_stairs(props, floor_material)
	_stair_side_guard(props, NT_STAIR_X0, -2.60, NT_STAIR_Z1, landing_y, NT_UPPER_Y, glass_material, steel)
	_stair_side_guard(props, 4.10, -2.60, NT_STAIR_Z1, landing_y, NT_UPPER_Y, glass_material, steel)
	_stair_side_guard(props, 4.30, -2.60, NT_STAIR_Z1, landing_y, 0.0, glass_material, steel)
	_nt_railing(props, Vector3(0.08, 1.10, 1.2), Vector3(NT_STAIR_X0, landing_y + 0.55, -3.2), glass_material, steel)
	_nt_railing(props, Vector3(3.4, 1.10, 0.08), Vector3(4.20, landing_y + 0.55, -3.8), glass_material, steel)
	# Lights: four ceiling lamps plus visible strip panels keep the showroom
	# brighter than the street and read as a shop rather than an empty box.
	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = Color("f4f8ff")
	panel_material.emission_enabled = true
	panel_material.emission = Color("d7e9ff")
	panel_material.emission_energy_multiplier = 1.8
	for at in [Vector3(-4.2, NT_UPPER_Y + 2.5, -2.4), Vector3(3.4, NT_UPPER_Y + 2.5, -2.4),
			Vector3(-4.2, NT_UPPER_Y + 2.5, 2.6), Vector3(3.4, NT_UPPER_Y + 2.5, 2.6)]:
		var light := OmniLight3D.new()
		light.position = at
		light.omni_range = 7.0
		light.light_energy = 1.05
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 16.0
		light.distance_fade_length = 8.0
		props.add_child(light)
		_nt_box(props, Vector3(2.6, 0.06, 0.5), Vector3(at.x, NT_UPPER_Y + NT_UPPER_WALL - 0.34, at.z),
			panel_material, false, "UpperCeilingLight")
	var sign := Label3D.new()
	sign.text = "NTRONIX"
	sign.font_size = 72
	sign.pixel_size = 0.006
	sign.outline_size = 10
	sign.modulate = Color("f7fbfc")
	sign.position = Vector3(-0.55, NT_UPPER_Y + 2.82, 5.15)
	upper_shell.add_child(sign)
	var subtitle := Label3D.new()
	subtitle.text = "MUEBLES Y DECORACIÓN · PISO 2"
	subtitle.font_size = 26
	subtitle.pixel_size = 0.005
	subtitle.outline_size = 8
	subtitle.modulate = Color("f7fbfc")
	subtitle.position = Vector3(-0.55, NT_UPPER_Y + 2.47, 5.15)
	upper_shell.add_child(subtitle)
	_nt_labels(props)
	await _nt_showroom(props)


func _nt_stairs(parent: Node3D, tread_material: Material) -> void:
	var flight_x := [NT_STAIR_X0 + NT_STAIR_WIDTH * 0.5, NT_STAIR_X1 - NT_STAIR_WIDTH * 0.5]
	var landing_y := NT_STAIR_RISE * NT_STAIR_STEPS
	var divider := (NT_STAIR_X1 - NT_STAIR_X0) - 2.0 * NT_STAIR_WIDTH
	# Solid step blocks like the house stair kit. The walking collision is one
	# continuous ramp per flight plus the flat landing, so the capsule can never
	# snag on a step edge while the stairs read as a real mass, not floating
	# treads.
	for i in NT_STAIR_STEPS:
		var top := (i + 1) * NT_STAIR_RISE
		var z_a := NT_STAIR_Z1 - (i + 0.5) * NT_STAIR_RUN
		_nt_box(parent, Vector3(NT_STAIR_WIDTH + divider, top, NT_STAIR_RUN + 0.012),
			Vector3(flight_x[1] - divider * 0.5, top * 0.5, z_a), tread_material, false)
		var top_b := landing_y + (i + 1) * NT_STAIR_RISE
		var z_b := NT_STAIR_Z1 - 3.4 + (i + 0.5) * NT_STAIR_RUN + 0.0
		_nt_box(parent, Vector3(NT_STAIR_WIDTH, top_b, NT_STAIR_RUN + 0.012),
			Vector3(flight_x[0], top_b * 0.5, z_b), tread_material, false)
	_nt_box(parent, Vector3(NT_STAIR_X1 - NT_STAIR_X0, landing_y, 1.2),
		Vector3((NT_STAIR_X0 + NT_STAIR_X1) * 0.5, landing_y * 0.5, -3.2),
		tread_material, true, "UnderStairLanding")
	_under_stair_collision(parent, Vector2(NT_STAIR_X0, 4.10), landing_y, NT_UPPER_Y)
	_under_stair_collision(parent, Vector2(4.10, NT_STAIR_X1), landing_y, 0.0)
	var ramps := PackedVector3Array()
	# Two flights meeting on the back landing. Written from the landing out to
	# the shop floor and to the deck so each quad's front face points up, like
	# the house stair kit; the lower flight rises toward -Z, the upper one
	# rises toward +Z.
	ramps.append_array(_stair_quad(
		AABB(Vector3(4.30, 0, 0), Vector3(NT_STAIR_WIDTH, 0, 0)),
		-2.60, NT_STAIR_Z1, landing_y, 0.0))
	ramps.append_array(_stair_quad(
		AABB(Vector3(NT_STAIR_X0, 0, 0), Vector3(NT_STAIR_WIDTH, 0, 0)),
		-2.60, NT_STAIR_Z1, landing_y, NT_UPPER_Y))
	_walk_surface(parent, ramps, "UpperStairRamps")


## Close the volume below each flight without raising its walking surface.
func _under_stair_collision(parent: Node3D, span: Vector2, back_y: float, front_y: float) -> void:
	var points := PackedVector3Array()
	for x in [span.x, span.y]:
		points.append_array([Vector3(x, 0, -2.60), Vector3(x, 0, NT_STAIR_Z1),
			Vector3(x, back_y - 0.025, -2.60), Vector3(x, maxf(0, front_y - 0.025), NT_STAIR_Z1)])
	var volume := ConvexPolygonShape3D.new()
	volume.points = points
	var body := StaticBody3D.new()
	body.name = "UnderStairCollision"
	var hitbox := CollisionShape3D.new()
	hitbox.shape = volume
	body.add_child(hitbox)
	parent.add_child(body, true)


## Open glass guard along one flight edge. The panel follows the flight pitch
## and carries collision, so the capsule cannot step off the open staircase;
## a steel handrail runs along its sloped top edge.
func _stair_side_guard(parent: Node3D, x: float, z0: float, z1: float, y0: float, y1: float,
		glass: Material, steel: Material) -> void:
	var run := z1 - z0
	var rise := y1 - y0
	var length := sqrt(run * run + rise * rise)
	var panel := _nt_box(parent, Vector3(0.04, 1.10, length),
		Vector3(x, (y0 + y1) * 0.5 + 0.55, (z0 + z1) * 0.5), glass, true, "UpperStairGuard")
	panel.rotation.x = -atan2(rise, run)
	_nt_box(panel, Vector3(0.08, 0.055, length + 0.04), Vector3(0, 0.55, 0), steel, false, "UpperHandrail")


func _nt_railing(parent: Node3D, size: Vector3, at: Vector3, glass: Material, steel: Material) -> void:
	_nt_box(parent, size, at, glass)
	_nt_box(parent, Vector3(size.x + 0.04, 0.055, size.z + 0.04),
		at + Vector3.UP * (size.y * 0.5 + 0.03), steel, false, "UpperHandrail")


func _nt_box(parent: Node3D, size: Vector3, at: Vector3, material: Material,
		solid := true, box_name := "UpperBox") -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	_upper_box_index += 1
	mesh.name = "%s_%d" % [box_name, _upper_box_index]
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		mesh.add_child(body)
	return mesh


## Makes every authored window transparent while leaving doors, frames and the
## Ntronix procedural showroom alone. The collision pass runs afterwards and is
## unchanged.
func _clear_building_glass(building: Node3D) -> void:
	var skipped := ["Puerta", "Entrada", "Tirador", "Perfil", "Marco", "Jamba",
		"Umbral", "Escalera", "Baranda", "Pasamanos"]
	var cleared := {}
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		var skip := false
		for token in skipped:
			if label.contains(token):
				skip = true
				break
		if skip:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface)
			if source == null or not (source.resource_name.contains("Vidrio")
					or source.resource_name.contains("Cristal")):
				continue
			var key := source.get_instance_id()
			if not cleared.has(key):
				var clear := source.duplicate() as StandardMaterial3D
				clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				clear.albedo_color = Color(0.74, 0.86, 0.92, 0.18)
				clear.roughness = 0.05
				clear.metallic = 0.0
				clear.cull_mode = BaseMaterial3D.CULL_DISABLED
				clear.emission_enabled = false
				clear.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				cleared[key] = clear
			mesh.set_surface_override_material(surface, cleared[key])


func _transparent_glass_material(alpha := 0.22) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.74, 0.86, 0.92, alpha)
	material.roughness = 0.05
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = false
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return material


## Showroom-style wall: one thin glass panel per segment between door gaps,
## vertical mullions every ~1.9 m, and top/bottom frame bands. Glass panels get
## their own thin collider; frames are visual only.
func _glass_wall(parent: Node3D, width: float, height: float, center: Vector3, yaw: float,
		glass: Material, frame: Material, gaps: Array[Vector2], name_prefix: String,
		end_mullions := true) -> void:
	const MULLION_WIDTH := 0.08
	const BAND_HEIGHT := 0.10
	const PANE_CLEARANCE := 0.002
	var basis := Basis(Vector3.UP, yaw)
	for segment: Vector2 in _glass_segments(width, gaps):
		var segment_width := segment.y
		var count := maxi(1, roundi(segment_width / 1.9))
		var step := segment_width / float(count)
		var start := segment.x - segment_width * 0.5
		var pane_width := step - MULLION_WIDTH - PANE_CLEARANCE
		var pane_height := height - 2.0 * BAND_HEIGHT - PANE_CLEARANCE
		for index in count:
			var at := center + basis * Vector3(start + step * (index + 0.5), 0.0, 0.02)
			var panel := _nt_box(parent, Vector3(pane_width, pane_height, 0.04), at, glass,
				true, name_prefix)
			panel.rotation.y = yaw
		# The adjoining full-height panes already frame both ends of a transom.
		var first_post := 0 if end_mullions else 1
		var last_post := count + 1 if end_mullions else count
		for index in range(first_post, last_post):
			var mullion := _nt_box(parent, Vector3(MULLION_WIDTH, height, 0.10),
				center + basis * Vector3(start + step * index, 0.0, 0.05), frame,
				true, name_prefix + "Frame")
			mullion.rotation.y = yaw
		var band_width := segment_width - MULLION_WIDTH
		for side in [-1.0, 1.0]:
			var band := _nt_box(parent, Vector3(band_width, BAND_HEIGHT, 0.10),
				center + basis * Vector3(segment.x, side * (height * 0.5 - BAND_HEIGHT * 0.5), 0.04),
				frame, true, name_prefix + "Frame")
			band.rotation.y = yaw


## Splits a wall into solid segments around its door gaps. Each result is
## Vector2(local centre x, width).
func _glass_segments(width: float, gaps: Array[Vector2]) -> Array[Vector2]:
	var segments: Array[Vector2] = []
	var half := width * 0.5
	var sorted: Array[Vector2] = []
	sorted.assign(gaps)
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var cursor := -half
	for gap: Vector2 in sorted:
		var start := maxf(-half, gap.x - gap.y * 0.5)
		var end := minf(half, gap.x + gap.y * 0.5)
		if start > cursor + 0.01:
			segments.append(Vector2((cursor + start) * 0.5, start - cursor))
		cursor = maxf(cursor, end)
	if cursor < half - 0.01:
		segments.append(Vector2((cursor + half) * 0.5, half - cursor))
	return segments


## Trim the imported facade before making collisions so the new glazing is the
## only surface on the upper floors. Mixed meshes retain their ground-floor part.
func _trim_office_facade(building: Node3D, enterprise: bool) -> void:
	var front := ["Fachada con vanos", "Fachada · Muros entre vanos", "Marcos",
		"Alféizares", "Divisiones de ventana", "Vidrios de fachada", "Pilastrones de piedra oscura"]
	var perimeter := ["Muro posterior", "Muros laterales", "Marcos laterales", "Vidrios laterales"]
	var inverse := building.global_transform.affine_inverse()
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		var local := inverse * mesh.global_transform
		var bounds := local * mesh.get_aabb()
		var cut_y := -1.0
		if front.any(func(prefix: String) -> bool:
			return label == "Marcos" if prefix == "Marcos" else label.begins_with(prefix)):
			cut_y = 3.50 if enterprise else 3.17
		elif perimeter.any(func(prefix: String) -> bool: return label.begins_with(prefix)):
			cut_y = 3.17 if not enterprise else (6.42 if label.begins_with("Muro posterior") else 3.50)
		elif label.begins_with("Líneas horizontales de la fachada"):
			cut_y = 3.50 if bounds.position.z > 4.0 else 6.58
		elif not enterprise and label.begins_with("Cornisa superior"):
			cut_y = 3.17
		if cut_y < 0.0:
			continue
		if bounds.position.y >= cut_y - 0.001:
			_remove(mesh)
		elif bounds.end.y > cut_y + 0.001:
			var clipped := _clip_facade_mesh(mesh, local, cut_y)
			if clipped.get_surface_count() == 0:
				_remove(mesh)
			else:
				mesh.mesh = clipped
				# Baking the sliced surfaces can make the opaque facade disappear.
				mesh.add_to_group(&"trimmed_facade")


func _clip_facade_mesh(mesh: MeshInstance3D, local: Transform3D, cut_y: float) -> ArrayMesh:
	var result := ArrayMesh.new()
	for index in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := indices.size() if not indices.is_empty() else vertices.size()
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(mesh.get_active_material(index))
		var emitted := false
		for start in range(0, count, 3):
			var polygon: Array[Vector3] = []
			for edge in 3:
				var a := indices[start + edge] if not indices.is_empty() else start + edge
				var next := start + (edge + 1) % 3
				var b := indices[next] if not indices.is_empty() else next
				var ya := (local * vertices[a]).y
				var yb := (local * vertices[b]).y
				if ya <= cut_y:
					polygon.append(Vector3(a, a, 0))
				if (ya < cut_y and yb > cut_y) or (ya > cut_y and yb < cut_y):
					polygon.append(Vector3(a, b, (cut_y - ya) / (yb - ya)))
			for triangle in range(1, polygon.size() - 1):
				for vertex in [polygon[0], polygon[triangle], polygon[triangle + 1]]:
					var a := int(vertex.x)
					var b := int(vertex.y)
					surface.set_normal(normals[a].lerp(normals[b], vertex.z).normalized())
					if not uvs.is_empty():
						surface.set_uv(uvs[a].lerp(uvs[b], vertex.z))
					surface.add_vertex(vertices[a].lerp(vertices[b], vertex.z))
				emitted = true
		if emitted:
			surface.commit(result)
	return result


func _first_material(building: Node3D, prefix: String, fallback: Color, transparent: bool) -> Material:
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).begins_with(prefix):
			var material := mesh.get_active_material(0)
			if material != null:
				return material
	var made := StandardMaterial3D.new()
	made.albedo_color = fallback
	made.roughness = 0.55 if not transparent else 0.12
	if transparent and fallback.a >= 1.0:
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.albedo_color.a = 0.30
	return made


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.72
	return material


func _nt_labels(parent: Node3D) -> void:
	for entry in [["DORMITORIO", Vector3(-4.6, 7.02, -4.86), 0.0],
			["SALA", Vector3(-6.84, 7.02, 0.4), PI * 0.5],
			["COMEDOR", Vector3(5.78, 7.02, 3.0), -PI * 0.5],
			["OFICINA", Vector3(5.78, 7.02, 2.0), -PI * 0.5],
			["BAÑO", Vector3(2.2, 7.02, -4.86), 0.0]]:
		var label := Label3D.new()
		label.text = entry[0]
		label.font_size = 34
		label.pixel_size = 0.0045
		label.outline_size = 8
		label.modulate = Color("d9e6ea")
		label.position = entry[1]
		label.rotation.y = entry[2]
		parent.add_child(label)


func _nt_showroom(parent: Node3D) -> void:
	# Bedroom, west wall: the long side runs east-west and the headboards sit
	# near x=-6.95, leaving a clear walkway in front of the poster wall.
	_display_furniture(parent, &"cama_doble", Vector3(-5.9, NT_UPPER_Y, -2.9), PI * 0.5)
	_display_furniture(parent, &"cama_individual", Vector3(-5.9, NT_UPPER_Y, -0.9), PI * 0.5)
	for entry in [["robot_workflow_poster", &"decoracion_cuadro", -6.2],
			["sawyers_poster", &"decoracion_poster_aserrador", -4.9],
			["token_guard_poster", &"decoracion_poster_token", -3.6],
			["saltman_vs_husk_poster", &"decoracion_poster_saltman", -2.3]]:
		await BuildPacer.breathe()
		_display_furniture(parent, entry[1], Vector3(entry[2], NT_UPPER_Y + 1.5, -4.92), 0.0)
	# The shower is 2.32 m wide; it sits fully on the deck so the wider stair
	# mouth at x=2.5 stays clean instead of running under the sample.
	var shower := make_furniture(parent, &"ducha", Vector3(0.80, NT_UPPER_Y, -3.6))
	_activate_bathroom(shower)
	_display_product(shower, &"ntronix", &"ducha")
	# Living room, left front.
	_display_furniture(parent, &"sofa_tres_puestos", Vector3(-5.4, NT_UPPER_Y, 0.2), 0.0)
	_display_furniture(parent, &"sofa_un_puesto", Vector3(-3.0, NT_UPPER_Y, 0.2), 0.0)
	_display_furniture(parent, &"pouf", Vector3(-3.0, NT_UPPER_Y, 1.4), 0.0)
	var coffee := _display_furniture(parent, &"mesa_centro", Vector3(-5.4, NT_UPPER_Y, 1.6), 0.0)
	var plant := make_furniture(parent, &"decoracion_planta",
		Vector3(-5.4, NT_UPPER_Y + _bounds(coffee).end.y, 1.6))
	_display_product(plant, &"ntronix", &"decoracion_planta")
	_display_furniture(parent, &"lampara_pie", Vector3(-6.3, NT_UPPER_Y, 1.9), 0.0)
	_display_furniture(parent, &"planta_alta", Vector3(-6.3, NT_UPPER_Y, 4.4), 0.0)
	var tv_stand := _display_furniture(parent, &"mueble_tv", Vector3(-5.4, NT_UPPER_Y, 3.3), PI)
	var tv := make_furniture(parent, &"televisor",
		Vector3(-5.4, NT_UPPER_Y + _bounds(tv_stand).end.y, 3.3))
	tv.rotation.y = PI
	_display_product(tv, &"ntronix", &"televisor")
	# Dining area, centre front: the table is 3.6 m wide when scaled for eight.
	_display_furniture(parent, &"mesa_reuniones", Vector3(1.4, NT_UPPER_Y, 3.2), 0.0)
	_display_furniture(parent, &"silla", Vector3(-0.1, NT_UPPER_Y, 2.25), 0.0)
	for entry in [[Vector3(2.9, NT_UPPER_Y, 2.25), 0.0], [Vector3(-0.8, NT_UPPER_Y, 3.2), PI * 0.5],
			[Vector3(3.6, NT_UPPER_Y, 3.2), -PI * 0.5]]:
		var chair := make_furniture(parent, &"silla", entry[0])
		chair.rotation.y = entry[1]
		_add_seats(chair, &"silla")
		_solid_furniture(chair, &"silla")
	var sculpture := make_furniture(parent, &"decoracion_escultura", Vector3(1.4, NT_UPPER_Y + 0.75, 3.2))
	_display_product(sculpture, &"ntronix", &"decoracion_escultura")
	# Office corner, right front.
	_display_furniture(parent, &"silla_gaming", Vector3(5.0, NT_UPPER_Y, 3.15), 0.0)
	var desk := _display_furniture(parent, &"escritorio", Vector3(5.0, NT_UPPER_Y, 4.2), PI)
	var desk_y := NT_UPPER_Y + _bounds(desk).end.y
	var monitor := make_furniture(parent, &"monitor", Vector3(5.2, desk_y, 4.2))
	monitor.rotation.y = PI
	_display_product(monitor, &"ntronix", &"monitor")
	var lamp := make_furniture(parent, &"decoracion_lampara", Vector3(4.5, desk_y, 4.2))
	lamp.rotation.y = PI
	_display_product(lamp, &"ntronix", &"decoracion_lampara")
	# Bedroom back wall, between the last poster and the shower.
	_display_furniture(parent, &"armario", Vector3(-1.2, NT_UPPER_Y, -4.6), 0.0)


func _display_furniture(parent: Node3D, product: StringName, at: Vector3, angle := 0.0) -> Node3D:
	var display := make_furniture(parent, product, at)
	display.rotation.y = angle
	_display_product(display, &"ntronix", product)
	if not product in WALL_DECOR and not product.begins_with("decoracion_") \
			and product not in SCREEN_PRODUCTS and product != &"ducha":
		_solid_furniture(display, product)
	if product in SEATS:
		_add_seats(display, product, true)
	return display


## Every furniture model path, so the session can load them on a loader thread
## while the map builds instead of blocking on the first purchase (T-233).
func furniture_model_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for entry: Array in FURNITURE.values():
		var path := ASSETS + String(entry[0]) + ".glb"
		if not paths.has(path):
			paths.append(path)
	return paths


func can_furnish(product: StringName) -> bool:
	return FURNITURE.has(product) or product in [&"decoracion_escultura", &"armario"]


## The model scene of a furnishable product, for inventory previews; null when it has none.
func furniture_model(product: StringName) -> PackedScene:
	if product == &"armario":
		if _wardrobe_scene == null:
			_wardrobe_scene = _pack_procedural(product)
		return _wardrobe_scene
	if product == &"decoracion_escultura":
		if _sculpture_scene == null:
			_sculpture_scene = _pack_procedural(product)
		return _sculpture_scene
	if not FURNITURE.has(product):
		return null
	return load(ASSETS + String(FURNITURE[product][0]) + ".glb") as PackedScene


## A procedural product saved as a scene, for the inventory preview, which only
## shows meshes and scenes. Node references in metadata cannot be packed.
func _pack_procedural(product: StringName) -> PackedScene:
	var holder := Node3D.new()
	var model := make_furniture(holder, product, Vector3.ZERO)
	holder.remove_child(model)
	holder.free()
	for meta in model.get_meta_list():
		model.remove_meta(meta)
	for node: Node in model.find_children("*", "", true, false):
		node.owner = model
	var scene := PackedScene.new()
	var error := scene.pack(model)
	model.free()
	if error != OK:
		push_error("Cannot pack the %s preview: %s" % [product, error_string(error)])
		return null
	return scene


func make_furniture(parent: Node3D, product: StringName, at: Vector3, preview := false) -> Node3D:
	if product == &"decoracion_escultura":
		var sample := Node3D.new()
		parent.add_child(sample)
		sample.position = at
		_add_sculpture(sample)
		return sample
	if product == &"wastestation":
		return _make_waste_station(parent, at)
	if product == &"armario":
		return _make_wardrobe(parent, at)
	if product in SCREEN_PRODUCTS:
		return _make_screen(parent, product, at, false, preview)
	var asset: Array = FURNITURE[product]
	var model := _model(parent, asset[0], at, asset[1])
	if product == &"mesa_reuniones":
		# Four 64 cm chairs per side, with a normal 75 cm tabletop height.
		model.get_child(0).scale = Vector3(3.60 / 2.80, 1.0, 1.18 / 1.10)
	return model


## The WasteStation is a small console: it keeps the same 52 cm maximum
## dimension as the session-mounted prop, independent of its tall authored
## bounding box.
func _make_waste_station(parent: Node3D, at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "wastestation"
	parent.add_child(holder)
	holder.position = at
	var model := _model(holder, "waste_station", Vector3.ZERO)
	var bounds := _bounds(holder)
	if bounds.has_volume():
		var fit := 0.52 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
		model.scale *= fit
		model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit
	return holder


## Procedural wardrobe: a carcass with a rail of shirts and two doors on hinge
## pivots at the front corners. The front faces +Z. It is built closed and
## without bodies, so the placement preview stays purely visual. Only placed
## copies swing: they live under FurnishedItems, which static batching skips,
## while the showroom sample is baked shut.
func _make_wardrobe(parent: Node3D, at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "armario"
	parent.add_child(holder)
	holder.position = at
	var width := WARDROBE_SIZE.x
	var height := WARDROBE_SIZE.y
	var depth := WARDROBE_SIZE.z
	var wood := Color("7a5236")
	var door_wood := wood.lightened(0.12)
	var metal := Color("c4c4c0")
	var panel := 0.03
	# Carcass: back, two sides, floor, roof and one low shelf; the front stays open for the doors.
	_sample_box(holder, Vector3(width, height, panel), Vector3(0, height * 0.5, -depth * 0.5 + panel * 0.5), wood)
	for side in [-1.0, 1.0]:
		_sample_box(holder, Vector3(panel, height, depth - panel),
			Vector3(side * (width - panel) * 0.5, height * 0.5, -panel * 0.5), wood)
	for y in [panel * 0.5, height - panel * 0.5]:
		_sample_box(holder, Vector3(width, panel, depth - panel), Vector3(0, y, -panel * 0.5), wood)
	_sample_box(holder, Vector3(width - panel * 2.0, panel, depth - panel * 2.0), Vector3(0, 0.42, -panel), wood)
	var rail_y := height - 0.22
	_sample_box(holder, Vector3(width - panel * 2.0, 0.025, 0.025), Vector3(0, rail_y, -panel), metal)
	var shirts := [Color("3f7fbf"), Color("b3473c"), Color("2c2f36")]
	for index in 5:
		var x := lerpf(-width * 0.34, width * 0.34, float(index) / 4.0)
		_sample_box(holder, Vector3(0.05, 0.72, depth * 0.7), Vector3(x, rail_y - 0.40, -panel), shirts[index % shirts.size()])
	var hinges: Array[Node3D] = []
	var door_width := width * 0.5 - 0.005
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "LeftHinge" if side < 0.0 else "RightHinge"
		hinge.position = Vector3(side * width * 0.5, 0, depth * 0.5 - panel * 0.5)
		holder.add_child(hinge)
		_sample_box(hinge, Vector3(door_width, height - 0.01, panel),
			Vector3(-side * door_width * 0.5, height * 0.5, 0), door_wood)
		_sample_box(hinge, Vector3(0.025, 0.22, 0.03),
			Vector3(-side * (door_width - 0.07), height * 0.52, panel), metal)
		hinges.append(hinge)
	for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var color := (mesh.material_override as StandardMaterial3D).albedo_color
		if not _wardrobe_materials.has(color):
			_wardrobe_materials[color] = mesh.material_override
		mesh.material_override = _wardrobe_materials[color]
	holder.set_meta(&"wardrobe_hinges", hinges)
	return holder


## Swings a wardrobe built by [method make_furniture] open or shut and returns
## the tween, so the caller can wait for the doors before covering the view.
## Returns null for any other model.
func set_wardrobe_open(model: Node3D, open: bool) -> Tween:
	if not is_instance_valid(model) or not model.has_meta(&"wardrobe_hinges"):
		return null
	var hinges: Array = model.get_meta(&"wardrobe_hinges")
	var tween := model.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for index in hinges.size():
		var hinge: Node3D = hinges[index]
		var side := -1.0 if index == 0 else 1.0
		tween.tween_property(hinge, ^"rotation:y", side * WARDROBE_OPEN_ANGLE if open else 0.0, WARDROBE_SWING_TIME)
	return tween


## Whether the wardrobe's doors currently stand open (for tests).
func is_wardrobe_open(model: Node3D) -> bool:
	if not is_instance_valid(model) or not model.has_meta(&"wardrobe_hinges"):
		return false
	var hinges: Array = model.get_meta(&"wardrobe_hinges")
	return absf((hinges[0] as Node3D).rotation.y) > WARDROBE_OPEN_ANGLE * 0.5


## Procedural screen around the authored panel model. The QuadMesh is the
## assignable surface the WasteStation renders into; it stays in its group so
## the static batcher leaves it alone. Shop samples get no waste target; only a
## mounted unit does.
func _make_screen(parent: Node3D, product: StringName, at: Vector3, wall_mounted := false,
		preview := false) -> Node3D:
	var holder := Node3D.new()
	holder.name = String(product)
	parent.add_child(holder)
	holder.position = at
	var asset: Array = FURNITURE[product]
	_model(holder, asset[0], Vector3.ZERO, asset[1])
	var panel_size := Vector2(1.36, 0.78) if product == &"televisor" else Vector2(0.60, 0.34)
	var surface := holder.find_child("Pantalla de vidrio", true, false) as MeshInstance3D
	var glass_bounds := holder.global_transform.affine_inverse() * surface.global_transform * surface.get_aabb()
	var center_y := glass_bounds.get_center().y
	var panel_z := glass_bounds.end.z + 0.006
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = panel_size
	panel.mesh = quad
	var off := StandardMaterial3D.new()
	off.albedo_color = Color("121923")
	panel.material_override = off
	panel.position = Vector3(0, center_y, panel_z)
	panel.add_to_group(&"waste_display_surface")
	panel.set_meta(&"default_waste_display", false)
	holder.add_child(panel)
	holder.set_meta(&"screen_surface", panel)
	if product == &"televisor":
		var stand := _sample_box(holder, Vector3(0.42, 0.06, 0.18), Vector3(0, 0.03, 0), Color("181b22"))
		stand.name = "ScreenStand"
	if not preview:
		# Only a mounted screen is solid. The placement preview is purely
		# visual: its collider used to push the player and nearby props around
		# while the TV followed the aim.
		var back := StaticBody3D.new()
		var back_shape := BoxShape3D.new()
		back_shape.size = Vector3(panel_size.x, panel_size.y, 0.06)
		var back_collision := CollisionShape3D.new()
		back_collision.shape = back_shape
		back_collision.position = Vector3(0, center_y, panel_z - 0.048)
		back.add_child(back_collision)
		holder.add_child(back)
	if wall_mounted:
		set_screen_mounted(holder, true)
	return holder


## Hides or restores the screen stand: the named TV box or the imported monitor
## base and neck. Non-screen models have neither, so the call is a no-op.
func set_screen_mounted(model: Node3D, wall: bool) -> void:
	if not is_instance_valid(model):
		return
	var stand := model.find_child("ScreenStand", true, false) as MeshInstance3D
	if stand != null:
		stand.visible = not wall
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var piece := String(mesh.name)
		if piece.begins_with("Base del soporte") or piece.begins_with("Cuello del soporte"):
			mesh.visible = not wall


## Same as [method _bounds] but leaves out the meshes whose name starts with one
## of [param prefixes]. Used to measure a screen without its stand.
func bounds_excluding(node: Node3D, prefixes: Array[String]) -> AABB:
	var box := AABB()
	var inverse := node.global_transform.affine_inverse()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var skip := false
		for prefix: String in prefixes:
			if String(mesh.name).begins_with(prefix):
				skip = true
				break
		if skip:
			continue
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		box = box.merge(piece) if box.has_volume() else piece
	return box


func mount_furniture(product: StringName, pose: Transform3D, wall_mounted := false) -> Node3D:
	var holder := _furnished_holder_for(pose.origin)
	var model := make_furniture(holder, product, Vector3.ZERO)
	model.global_transform = pose
	# Only the house is drawn by the creator preview (T-214); a piece placed in
	# another building joins the city layer, as `_assign_city_layer` did at load.
	if holder != _furnished_by_building[&"house"]:
		_set_city_layer(model)
	_disable_shadows(model)
	if product in SCREEN_PRODUCTS:
		set_screen_mounted(model, wall_mounted)
	if product == &"ducha":
		_activate_bathroom(model)
		var tray := model.find_child("shower_tray*", true, false) as MeshInstance3D
		if tray != null:
			var tray_bounds := model.global_transform.affine_inverse() * tray.global_transform * tray.get_aabb()
			var volume := AABB(tray_bounds.position + Vector3.UP * 0.72,
				Vector3(tray_bounds.size.x, 0.60, tray_bounds.size.z))
			_target(model, volume, &"use_furniture_shower", "Usar ducha", Vector3.ZERO)
	else:
		if product not in SCREEN_PRODUCTS:
			_solid_furniture(model, product)
		_add_seats(model, product)
		_add_sleep_target(model, product)
		if product == &"wastestation":
			var console_bounds := _bounds(model)
			_target(model, console_bounds.grow(0.18), &"wastestation", "Jugar en la Waste Station", Vector3.ZERO)
		elif product in SCREEN_PRODUCTS:
			_attach_screen_target(model)
		elif product == &"armario":
			var wardrobe := _target(model, _bounds(model), &"use_furniture_wardrobe", "Abrir armario", Vector3.ZERO)
			wardrobe.set_meta(&"wardrobe_model", model)
		elif product in [&"computer_basic_laptop", &"computer_desktop", &"computer_workstation", &"computer_high_end_tower"]:
			_target(model, _bounds(model), &"computer", "Usar computador", Vector3(0.22, 0.20, 0.22))
			StaticMeshBatcher.opt_out_named(model, COMPUTER_LOOKED_UP_MESHES)
	_batch_placed_furniture.call_deferred(model)
	# After the collider exists: dropping the graphs earlier lets a request in between
	# cache the old floor for good. The physics server only sees a new body on its next
	# step, so the graphs are dropped once more then.
	invalidate_office_navigation()
	if is_inside_tree() and not get_tree().physics_frame.is_connected(invalidate_office_navigation):
		get_tree().physics_frame.connect(invalidate_office_navigation, CONNECT_ONE_SHOT)
	return model


## Runs deferred, so the furniture may already be stored or replaced and freed. The
## argument stays a Variant: a typed Node3D parameter rejects a freed object before
## the validity check below can run.
func _batch_placed_furniture(model: Variant) -> void:
	if not is_instance_valid(model):
		return
	var furniture := model as Node3D
	if furniture == null or not furniture.is_inside_tree() or furniture.is_queued_for_deletion():
		return
	_disable_shadows(furniture)
	StaticMeshBatcher.batch(furniture, {
		"cell_size": FURNITURE_BATCH_CELL_SIZE,
		"shadow_cell_size": StaticMeshBatcher.DEFAULT_SHADOW_CELL_SIZE,
		"ignore_hidden_ancestors": true,
		"excluded_names": [&"LeftHinge", &"RightHinge"],
	})


func _add_seats(model: Node3D, product: StringName, showroom := false) -> void:
	if not SEATS.has(product):
		return
	var bounds := _bounds(model)
	var native_width := {&"silla": 0.688, &"silla_gaming": 0.688,
		&"sofa_un_puesto": 0.98, &"sofa_tres_puestos": 2.26}
	var fit := bounds.size.x / float(native_width.get(product, bounds.size.x))
	var swivel: Node3D = null
	if product in [&"silla", &"silla_gaming"]:
		swivel = _add_chair_swivel(model)
	var yaw := model.global_rotation.y + PI
	var seats: Array = SEATS[product]
	for index in seats.size():
		var seat: Array = seats[index]
		var x := bounds.get_center().x + float(seat[0]) * fit
		var z := bounds.get_center().z + float(seat[1])
		var target := WorldInteractable.new()
		target.interactable_id = &"sit"
		target.interaction_kind = &"sit"
		target.prompt_text = "Sentarse"
		target.collision_mask = 0
		target.monitoring = false
		target.set_meta(&"seat_pose", Transform3D(Basis(Vector3.UP, yaw), model.to_global(Vector3(x, 0.0, z))))
		target.set_meta(&"seat_eye", bounds.end.y + 0.68 if product == &"pouf" else float(seat[2]))
		if swivel != null:
			target.set_meta(&"seat_swivel", swivel)
		var volume := bounds.grow(0.06)
		# Split the whole sofa into columns so its sides and back still pick a seat.
		if index > 0:
			var left := x - (float(seat[0]) - float(seats[index - 1][0])) * fit * 0.5
			volume.size.x = volume.end.x - left
			volume.position.x = left
		if index < seats.size() - 1:
			var right := x + (float(seats[index + 1][0]) - float(seat[0])) * fit * 0.5
			volume.size.x = right - volume.position.x
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.62, 0.68, 0.18) if showroom else volume.size
		var hitbox := CollisionShape3D.new()
		hitbox.shape = shape
		hitbox.position = Vector3(
			x,
			clampf(bounds.size.y * 0.55 + 0.16, 0.45, 1.05),
			bounds.end.z + 0.10) if showroom else volume.get_center()
		target.add_child(hitbox)
		model.add_child(target)


func _add_chair_swivel(model: Node3D) -> Node3D:
	var swivel := Node3D.new()
	swivel.name = "SeatSwivel"
	model.add_child(swivel)
	var column := model.find_child("Columna inferior", true, false) as MeshInstance3D
	if column != null:
		var center := model.to_local(column.to_global(column.get_aabb().get_center()))
		swivel.position = Vector3(center.x, 0, center.z)
	var base := ["Columna inferior", "Pistón", "Radio de base", "Rueda", "Soporte de rueda"]
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var label := String(part.name)
		if base.any(func(prefix: String) -> bool: return label.begins_with(prefix)):
			continue
		part.reparent(swivel, true)
		part.add_to_group(&"swivel_chair_parts")
	return swivel


func _add_sleep_target(model: Node3D, product: StringName) -> void:
	if not product in BED_PRODUCTS:
		return
	var bounds := _bounds(model)
	var target := _target(model, bounds.grow(0.06), &"bed", "Dormir", Vector3.ZERO)
	target.interaction_kind = &"sleep"
	var head := Vector3(bounds.get_center().x, bounds.end.y - 0.21, bounds.position.z + 0.35)
	var pillow := model.find_child("Almohada", true, false) as MeshInstance3D
	if pillow != null:
		var rest := model.global_transform.affine_inverse() * pillow.global_transform * pillow.get_aabb()
		head = Vector3(rest.get_center().x, rest.end.y, rest.get_center().z)
	target.set_meta(&"sleep_pose", Transform3D(Basis(Vector3.UP, model.global_rotation.y + PI),
		model.to_global(head)))
	target.set_meta(&"sleep_eye", 0.14)


func _attach_screen_target(model: Node3D) -> void:
	var panel := model.get_meta(&"screen_surface", null) as MeshInstance3D
	if panel == null:
		return
	var quad := panel.mesh as QuadMesh
	if quad == null:
		return
	var target := WorldInteractable.new()
	target.interactable_id = &"waste_display"
	target.prompt_text = "Cambiar fondo · Apagada"
	target.collision_mask = 0
	target.monitoring = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(quad.size.x + 0.08, quad.size.y + 0.08, 0.06)
	var cover := CollisionShape3D.new()
	cover.shape = shape
	cover.position = Vector3(0, 0, 0.035)
	target.add_child(cover)
	panel.add_child(target)


func _solid_furniture(model: Node3D, product: StringName) -> void:
	if product in WALL_DECOR:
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


func _checkout(interior: Node3D, at: Vector3, shop_id: StringName) -> void:
	var is_d2 := shop_id == &"shop_d2"
	var counter := _fixture(interior, "cash_register" if is_d2 else "display_case", at,
		2.69 if is_d2 else 1.70, PI if is_d2 else -PI * 0.5)
	if is_d2:
		var task_light := OmniLight3D.new()
		task_light.position = at + Vector3(-0.40, 2.65, -0.20)
		task_light.omni_range = 3.2
		task_light.light_energy = 0.65
		task_light.shadow_enabled = false
		task_light.distance_fade_enabled = true
		task_light.distance_fade_begin = 10.0
		task_light.distance_fade_length = 5.0
		interior.add_child(task_light)
	else:
		# Seat the register on the glass lid, not on the taller frame rail that
		# _bounds() reports, so it neither floats nor shares the lid's plane.
		var lid := counter.find_child("Cubierta cristal", true, false) as MeshInstance3D
		var lid_top := (counter.global_transform.affine_inverse() * lid.global_transform * lid.get_aabb()).end.y
		_separate_register_parts(_model(counter, "cash_register", Vector3(0.12, lid_top + 0.001, 0.0), 0.40))
		# The case is open at the back and glazed toward the sales floor, so the
		# clerk's whole body showed through the empty cabinet. The vertical panes
		# become the counter front; the lid stays glass for the register.
		_close_checkout_front(counter)
	if is_d2:
		_separate_register_parts(counter)
	# The playtest map rebuilds the shops from the authored GLB, so the original
	# door target is gone. Purchases are physical (the product displays); the counter
	# only opens the sell panel.
	var shop_name := "Ntronix" if shop_id == &"shop_ntronix" else "D2"
	var target := _target(counter, _bounds(counter), shop_id, "Vender en %s" % shop_name, Vector3.ZERO)
	target.interaction_kind = &"shop"
	await _shop_clerk(interior, counter, shop_id)


## The cash register GLB authors some parts on the exact plane of a neighbour
## (platform and packing-zone tops, the packing-zone edge and exit rail ends,
## the laser stripe on the scanner lens), so those faces z-fight. Blender is
## not part of the toolchain, so the parts are pulled apart here, in model
## space, until cash_register.blend is fixed and re-exported. Offsets stay
## above the depth-buffer limit even at the Ntronix register's ~0.15 scale.
func _separate_register_parts(register: Node3D) -> void:
	const OFFSETS := {
		"Plataforma de la caja": Vector3(0.0, 0.002, 0.0),
		"Borde frontal de la zona de empaque": Vector3(-0.002, 0.0, 0.0),
		"Franja del láser": Vector3(0.0, 0.0, -0.0015),
	}
	for part: String in OFFSETS:
		var mesh := register.find_child(part, true, false) as Node3D
		if mesh != null:
			mesh.position += OFFSETS[part]


## Vertical panes only. The importer renames "Cristal lateral.001" to
## "Cristal lateral_001". The lid stays glass so the register can sit on it.
func _close_checkout_front(counter: Node3D) -> void:
	var shelf := counter.find_child("Bandeja vacía", true, false) as MeshInstance3D
	var panel := (shelf.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	panel.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	panel.albedo_color.a = 1.0
	panel.cull_mode = BaseMaterial3D.CULL_DISABLED
	for pane_name in ["Cristal frontal", "Cristal lateral", "Cristal lateral_001"]:
		var pane := counter.find_child(pane_name, true, false) as MeshInstance3D
		if pane != null:
			pane.material_override = panel


func _shop_clerk(interior: Node3D, counter: Node3D, shop_id: StringName) -> void:
	var is_d2 := shop_id == &"shop_d2"
	var vendor: Dictionary = SHOP_VENDORS[shop_id]
	var look := Mannequin.normalize(vendor["look"])
	var sex: String = look["sex"]
	var clerk := Mannequin.new()
	clerk.name = "ShopClerk"
	clerk.set_meta(&"shop_id", shop_id)
	clerk.set_meta(&"vendor_id", vendor["vendor_id"])
	clerk.set_meta(&"display_name", vendor["display_name"])
	var bounds := _bounds(counter)
	var offset := Vector3(-0.51, 0, -bounds.position.z + 0.55) if is_d2 else Vector3(0.16, 0, bounds.position.z - 0.55)
	clerk.position = counter.position + (offset if is_d2 else counter.basis * offset)
	clerk.rotation.y = counter.rotation.y
	interior.add_child(clerk)
	var _trace_dress := StartupTrace.mark()
	await clerk.build_paced(look)
	clerk.wear_uniform(SHOP_UNIFORMS[shop_id][sex])
	StartupTrace.accumulate("avatar_dressing", _trace_dress)
	clerk.play_loop(&"Reposo")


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
	var material: StandardMaterial3D = _materialize_materials.get(color)
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.71
		_materialize_materials[color] = material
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


func _model(parent: Node3D, model: String, at: Vector3, width: float = 0.0, angle: float = 0.0) -> Node3D:
	var path := model if model.begins_with("res://") else ASSETS + model + ".glb"
	var packed := load(path) as PackedScene
	var holder := Node3D.new()
	holder.name = model.get_file().get_basename()
	parent.add_child(holder)
	holder.position = at
	holder.rotation.y = angle
	var imported := packed.instantiate() as Node3D
	holder.add_child(imported)
	CoplanarParts.apply(imported, StringName(model.get_file().get_basename()))
	if width > 0:
		var bounds := _bounds(holder)
		if bounds.size.x > 0.01:
			var fit := width / bounds.size.x
			imported.scale *= fit
			imported.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit
	return holder


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inverse := node.global_transform.affine_inverse()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		# A flat mesh has no volume but is still part of the footprint.
		box = piece if first else box.merge(piece)
		first = false
	return box


func _remove(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.queue_free()
