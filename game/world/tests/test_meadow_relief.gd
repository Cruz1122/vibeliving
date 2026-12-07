extends SceneTree
## Headless checks for the meadow relief: the open grass is no longer a flat sheet, the built-up
## core stays flat, slopes stay walkable, the surface has no holes or seams, and trees, collision
## and the rendered mesh all follow the same heights.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_meadow_relief.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const MapScript := preload("res://game/world/environment/model_playtest_map.gd")

const RAY_TOP := 80.0
const RAY_BOTTOM := -20.0
## Relief must lift or sink the meadow by at least this much, and no more than a few metres.
const MIN_RELIEF_RANGE := 2.0
const MAX_RELIEF_RANGE := 5.0
const MIN_HEIGHT_DEVIATION := 0.35
const MAX_WALK_SLOPE_DEGREES := 30.0
const FLAT_TOLERANCE := 0.001
const GROUND_TOLERANCE := 0.06
## Two surfaces 6 cm apart across a seam differ by the slope there; a step would be far larger.
const SEAM_TOLERANCE := 0.06
const SOUTH_SEAM_Z := 35.0
const VISUAL_TOLERANCE := 0.02
const MAX_RING_TRIANGLES := 40000

var _failures: Array[String] = []
## Bodies that stand on the ground rather than being it: the slab, trunks and road closures.
var _not_ground: Array[RID] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	for _frame in 4:
		await physics_frame
	var canyon := map.get_node("CanyonRim") as CanyonRim
	var space := map.get_world_3d().direct_space_state
	var slab := (map.get_node("PlaytestGround") as StaticBody3D).get_rid()
	for holder in ["MeadowForest", "RoadWorks"]:
		for body: CollisionObject3D in map.get_node(holder).find_children("*", "CollisionObject3D", true, false):
			_not_ground.append(body.get_rid())
	_check_flat_zones(map, space, slab)
	_check_relief_exists(space, slab)
	_check_walkable_slopes(space, slab, canyon)
	_check_visual_matches_collision(canyon, space, slab)
	_check_seams(canyon, space, slab)
	_check_trees(map, space, slab)
	_check_budget(canyon)
	if _failures.is_empty():
		print("[test_meadow_relief] PASS: relief varies the meadow, the built-up core stays flat, slopes are walkable, mesh and collision agree, trees are grounded.")
		quit(0)
		return
	for failure in _failures:
		print("[test_meadow_relief] FAIL: %s" % failure)
	quit(1)


func _ground(space: PhysicsDirectSpaceState3D, slab: RID, point: Vector2) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, RAY_TOP, point.y), Vector3(point.x, RAY_BOTTOM, point.y))
	query.exclude = _not_ground + [slab]
	var hit := space.intersect_ray(query)
	return float(hit["position"].y) if not hit.is_empty() else NAN


func _check_flat_zones(map: Node3D, space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var zone := MeadowRelief.CORE.grow(MeadowRelief.FLAT_MARGIN)
	var worst := 0.0
	var x := zone.position.x
	while x <= zone.end.x:
		var z := zone.position.y
		while z <= zone.end.y:
			worst = maxf(worst, absf(MeadowRelief.height(Vector2(x, z))))
			z += 1.0
		x += 1.0
	_check(worst <= FLAT_TOLERANCE, "the built-up core and its margin carry no relief (worst %.3f m)" % worst)
	var anchors := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 34.0), Vector2(34.0, 0.0), Vector2(-34.0, 0.0)])
	var spawn := map.get_node("Spawn") as Node3D
	anchors.append(Vector2(spawn.global_position.x, spawn.global_position.z))
	for footprint in MapScript.FOOTPRINTS:
		for corner in [footprint.position, footprint.end, footprint.get_center()]:
			anchors.append(corner)
	for target in get_nodes_in_group(&"world_interaction_target"):
		anchors.append(Vector2((target as Node3D).global_position.x, (target as Node3D).global_position.z))
	var raised := 0
	for point in anchors:
		if absf(MeadowRelief.height(point)) > FLAT_TOLERANCE:
			raised += 1
	_check(raised == 0, "roads, buildings, spawn and interaction targets stand on flat ground (%d of %d raised)" % [raised, anchors.size()])
	# The 3-4 m margin: ground just outside the core is still flat, then it eases in.
	_check(absf(_ground(space, slab, Vector2(MeadowRelief.CORE.end.x + 3.0, 10.0))) < 1.3,
			"the ground eases away from the core instead of stepping")


func _check_relief_exists(space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var heights := PackedFloat32Array()
	for region: Rect2 in [Rect2(46.0, -30.0, 16.0, 70.0), Rect2(-62.0, -30.0, 16.0, 70.0), Rect2(-60.0, 41.0, 120.0, 4.0)]:
		var x := region.position.x
		while x <= region.end.x:
			var z := region.position.y
			while z <= region.end.y:
				var height := _ground(space, slab, Vector2(x, z))
				if not is_nan(height):
					heights.append(height)
				z += 2.0
			x += 2.0
	var mean := 0.0
	for height in heights:
		mean += height
	mean /= float(maxi(heights.size(), 1))
	var deviation := 0.0
	var lowest := INF
	var highest := -INF
	for height in heights:
		deviation += (height - mean) * (height - mean)
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	deviation = sqrt(deviation / float(maxi(heights.size(), 1)))
	_check(heights.size() > 300, "the meadow was sampled (%d points)" % heights.size())
	_check(deviation >= MIN_HEIGHT_DEVIATION, "the meadow is not flat: height deviation %.2f m" % deviation)
	_check(highest - lowest >= MIN_RELIEF_RANGE and highest - lowest <= MAX_RELIEF_RANGE,
			"mounds and hollows span a few metres (%.2f m)" % (highest - lowest))
	_check(lowest > -1.4, "hollows stay above the safety floor (%.2f m)" % lowest)


## Walks the meadow in plan: every step of one metre must climb or drop less than the slope limit.
func _check_walkable_slopes(space: PhysicsDirectSpaceState3D, slab: RID, canyon: CanyonRim) -> void:
	var worst := 0.0
	var holes := 0
	var step := 1.0
	var x := -80.0
	while x <= 80.0:
		var z := -34.0
		while z <= 70.0:
			var point := Vector2(x, z)
			var angle := atan2(point.y - CanyonRim.CENTER.y, point.x - CanyonRim.CENTER.x)
			var inside_meadow := point.distance_to(CanyonRim.CENTER) < canyon.get_cliff_toe_distance(angle) - 4.0
			if inside_meadow and MeadowRelief.ease_mask(point) > 0.0:
				var here := _ground(space, slab, point)
				var east := _ground(space, slab, point + Vector2(step, 0.0))
				var south := _ground(space, slab, point + Vector2(0.0, step))
				if is_nan(here) or is_nan(east) or is_nan(south):
					holes += 1
				else:
					worst = maxf(worst, rad_to_deg(atan(maxf(absf(east - here), absf(south - here)) / step)))
			z += step
		x += step
	_check(holes == 0, "the relief leaves no hole in the ground (%d)" % holes)
	_check(worst < MAX_WALK_SLOPE_DEGREES, "relief slopes stay walkable (steepest %.1f degrees)" % worst)


func _check_visual_matches_collision(canyon: CanyonRim, space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var visual := (canyon.get_node("RimVisual") as MeshInstance3D).mesh.generate_triangle_mesh()
	var worst := 0.0
	var checked := 0
	for angle_index in 97:
		var angle := TAU * (float(angle_index) + 0.31) / 97.0
		var direction := Vector2(cos(angle), sin(angle))
		var edge := canyon.get_content_edge_distance(angle)
		for along: float in [0.5, 3.0, 8.0, 14.0]:
			var point: Vector2 = CanyonRim.CENTER + direction * (edge + float(along))
			var shown := visual.intersect_ray(Vector3(point.x, 1000.0, point.y), Vector3.DOWN)
			var walked := _ground(space, slab, point)
			if shown.is_empty() or is_nan(walked):
				continue
			checked += 1
			worst = maxf(worst, absf(float(shown["position"].y) - walked))
	_check(checked > 300, "enough meadow points compare the render mesh to the collision (%d)" % checked)
	_check(worst <= VISUAL_TOLERANCE, "the rendered meadow matches the collision within %.2f m (worst %.3f m)" % [VISUAL_TOLERANCE, worst])


## The terrain pieces and the ring share their seams: the surface does not step across them.
func _check_seams(canyon: CanyonRim, space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var rim_min := CanyonRim.CENTER - CanyonRim.CONTENT_HALF_SIZE
	var rim_max := CanyonRim.CENTER + CanyonRim.CONTENT_HALF_SIZE
	var pairs: Array[Array] = []
	for t in range(0, 100):
		var u := float(t) / 99.0
		var z := lerpf(-30.0, rim_max.y, u)
		pairs.append([Vector2(rim_min.x + 0.03, z), Vector2(rim_min.x - 0.03, z)])
		pairs.append([Vector2(rim_max.x - 0.03, z), Vector2(rim_max.x + 0.03, z)])
		var x := lerpf(rim_min.x, rim_max.x, u)
		pairs.append([Vector2(x, rim_max.y - 0.03), Vector2(x, rim_max.y + 0.03)])
		# Side terrains hand over to the southern terrain along z = 35.
		var side_x := lerpf(44.0, 63.0, u)
		pairs.append([Vector2(side_x, SOUTH_SEAM_Z - 0.03), Vector2(side_x, SOUTH_SEAM_Z + 0.03)])
	var worst := 0.0
	for pair in pairs:
		var a := _ground(space, slab, pair[0])
		var b := _ground(space, slab, pair[1])
		if is_nan(a) or is_nan(b):
			worst = INF
		else:
			worst = maxf(worst, absf(a - b))
	_check(worst <= SEAM_TOLERANCE, "terrain seams are flush (worst step %.3f m)" % worst)


func _check_trees(map: Node3D, space: PhysicsDirectSpaceState3D, slab: RID) -> void:
	var forest := map.get_node("MeadowForest")
	var sites: PackedVector3Array = forest.call("get_tree_sites")
	var on_relief := 0
	var loose := 0
	for site in sites:
		if absf(site.y) > 0.2:
			on_relief += 1
		var query := PhysicsRayQueryParameters3D.create(site + Vector3.UP * 30.0, site + Vector3.DOWN * 10.0)
		query.exclude = [slab, (forest.get_node("MeadowForestCollision") as StaticBody3D).get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty() or absf(float(hit["position"].y) - site.y) > GROUND_TOLERANCE:
			loose += 1
	_check(on_relief >= 20, "trees follow the relief (%d stand on mounds or in hollows)" % on_relief)
	_check(loose == 0, "%d trees float above or sink into the relief" % loose)


func _check_budget(canyon: CanyonRim) -> void:
	var triangles := canyon.get_ring_mesh().get_faces().size() / 3
	_check(triangles <= MAX_RING_TRIANGLES, "the ring with its meadow rows stays light (%d triangles)" % triangles)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
