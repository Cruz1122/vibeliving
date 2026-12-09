extends RefCounted
## Sidewalks and pedestrian crossings around the playtest roundabout.
##
## Each edge is a stretch a walker may take in either direction. Junctions are
## the only places a walker chooses: the next stretch is random, and they do not
## turn straight back unless the path ends. The line sits just off the lamp
## posts, on the pavement, and only crosses the carriageway on a crossing.

const SIDE := 6.55
const ALONG := 14.55
const CROSS := 17.2
## Inside the road closures. The west truck's inner face is at 30 m, the east
## barricades at about 31 m and the south landslide at about 28 m.
const FAR := 26.0
const SOUTH := 23.0
const CURVE := 15.95
## Above the sidewalk mesh so the capsule does not scrape the pavement and turn back.
const WALK_Y := 0.32
const ROAD_Y := 0.32
const RAMP := 5.2

var points := PackedVector3Array()
var neighbors: Array[PackedInt32Array] = []
var _ids: Dictionary = {}


func _init() -> void:
	_build()


func nearest(at: Vector2) -> int:
	var best := 0
	var best_distance := INF
	for index in points.size():
		var flat := Vector2(points[index].x, points[index].z)
		var distance := flat.distance_to(at)
		if distance < best_distance:
			best_distance = distance
			best = index
	return best


## Like [method nearest], skipping [param avoid] so a blocked node is not chosen again.
func nearest_except(at: Vector2, avoid: int) -> int:
	var best := -1
	var best_distance := INF
	for index in points.size():
		if index == avoid:
			continue
		var flat := Vector2(points[index].x, points[index].z)
		var distance := flat.distance_to(at)
		if distance < best_distance:
			best_distance = distance
			best = index
	if best < 0:
		return nearest(at)
	return best


## A neighbor of [param current] other than [param previous], picked at random.
## A dead end returns [param previous].
func next_index(current: int, previous: int, rng: RandomNumberGenerator) -> int:
	var options := neighbors[current]
	var pool := PackedInt32Array()
	for index in options.size():
		var candidate := options[index]
		if candidate != previous:
			pool.append(candidate)
	if pool.is_empty():
		return previous if previous >= 0 else current
	return pool[rng.randi_range(0, pool.size() - 1)]


func _build() -> void:
	_arm("en", ALONG, -SIDE, CROSS, -SIDE, FAR, -SIDE)
	_arm("es", ALONG, SIDE, CROSS, SIDE, FAR, SIDE)
	_arm("wn", -ALONG, -SIDE, -CROSS, -SIDE, -FAR, -SIDE)
	_arm("ws", -ALONG, SIDE, -CROSS, SIDE, -FAR, SIDE)
	_arm("ne", SIDE, -ALONG, SIDE, -CROSS, SIDE, -FAR)
	_arm("nw", -SIDE, -ALONG, -SIDE, -CROSS, -SIDE, -FAR)
	_arm("se", SIDE, ALONG, SIDE, CROSS, SIDE, SOUTH)
	_arm("sw", -SIDE, ALONG, -SIDE, CROSS, -SIDE, SOUTH)
	var bend := CURVE * 0.70710678
	_bend("ne", "en", bend, -bend)
	_bend("nw", "wn", -bend, -bend)
	_bend("se", "es", bend, bend)
	_bend("sw", "ws", -bend, bend)
	_crossing("en", "es", CROSS, -RAMP, CROSS, 0.0, CROSS, RAMP)
	_crossing("wn", "ws", -CROSS, -RAMP, -CROSS, 0.0, -CROSS, RAMP)
	_crossing("ne", "nw", RAMP, -CROSS, 0.0, -CROSS, -RAMP, -CROSS)
	_crossing("se", "sw", RAMP, CROSS, 0.0, CROSS, -RAMP, CROSS)


func _arm(prefix: String, ix: float, iz: float, xx: float, xz: float, fx: float, fz: float) -> void:
	_point(prefix + "_in", ix, iz, WALK_Y)
	_point(prefix + "_x", xx, xz, WALK_Y)
	_point(prefix + "_far", fx, fz, WALK_Y)
	_link(prefix + "_in", prefix + "_x")
	_link(prefix + "_x", prefix + "_far")


func _bend(a: String, b: String, x: float, z: float) -> void:
	var mid := a + b + "_bend"
	_point(mid, x, z, WALK_Y)
	_link(a + "_in", mid)
	_link(mid, b + "_in")


func _crossing(a: String, b: String, ax: float, az: float, mx: float, mz: float, bx: float, bz: float) -> void:
	var ramp_a := a + b + "_ramp_a"
	var middle := a + b + "_mid"
	var ramp_b := a + b + "_ramp_b"
	_point(ramp_a, ax, az, ROAD_Y)
	_point(middle, mx, mz, ROAD_Y)
	_point(ramp_b, bx, bz, ROAD_Y)
	_link(a + "_x", ramp_a)
	_link(ramp_a, middle)
	_link(middle, ramp_b)
	_link(ramp_b, b + "_x")


func _point(key: String, x: float, z: float, y: float) -> void:
	_ids[key] = points.size()
	points.append(Vector3(x, y, z))
	neighbors.append(PackedInt32Array())


func _link(a: String, b: String) -> void:
	var left := int(_ids[a])
	var right := int(_ids[b])
	var from_left := neighbors[left]
	from_left.append(right)
	neighbors[left] = from_left
	var from_right := neighbors[right]
	from_right.append(left)
	neighbors[right] = from_right
