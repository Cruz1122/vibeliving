extends SceneTree
## Psychosis hallucinations: the ghosts appear at the edge of the view or behind the
## player and stare at it, fade when looked at or walked up to, honour reduce motion,
## repeat with a seed, stay in front of walls and never collide. Driven with step() so no test waits real seconds.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_psychosis_hallucinations.gd

const Hallucinations := preload("res://game/presentation/hud/psychosis_hallucinations.gd")
const DT := 0.1
const FEET := Vector3(2.0, 0.5, -3.0)

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var feet := Node3D.new()
	feet.position = FEET
	stage.add_child(feet)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.6, 0.0)
	camera.fov = 75.0
	feet.add_child(camera)
	camera.current = true
	await process_frame

	_test_activation_and_edges(stage, camera, feet)
	_test_gaze_fades(stage, camera, feet)
	_test_approach_vanishes(stage, camera, feet)
	_test_reduce_motion(stage, camera, feet)
	_test_deterministic(stage, camera, feet)
	await _test_walls(stage, camera, feet)
	_finish()


func _test_activation_and_edges(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var node := _make(stage, camera, feet, 11)
	_check(node.find_children("*", "CollisionObject3D", true, false).is_empty(), "the figures have no collision")
	_steps(node, 50)
	_check(node.get_apparitions().is_empty(), "inactive: no figures after 5 s")

	node.set_active(true)
	_check(node.is_active(), "set_active(true) turns it on")
	var waited := 0
	while node.get_apparitions().is_empty() and waited < 30:
		_steps(node, 1)
		waited += 1
	_check(node.get_apparitions().size() == 1, "a first figure appears within 3 s (%d steps)" % waited)
	var first: Dictionary = node.get_apparitions()[0]
	_check(float(first.opacity) < 0.2, "it fades in instead of popping (%.2f)" % float(first.opacity))

	var half_width := atan(tan(deg_to_rad(camera.fov) * 0.5) * _aspect(camera))
	var most := 0
	var spawns := 1
	var previous := 1
	var edges := true
	var at_edges := 0
	var behind := 0
	var apart := true
	for i in 200:
		_steps(node, 1)
		var shown: Array[Dictionary] = node.get_apparitions()
		most = maxi(most, shown.size())
		spawns += maxi(shown.size() - previous, 0)
		previous = shown.size()
		for a in shown.size():
			for b in range(a + 1, shown.size()):
				var gap := (shown[a].position as Vector3) - (shown[b].position as Vector3)
				apart = apart and Vector2(gap.x, gap.z).length() > 1.0
		for figure in shown:
			var flat := _flat(figure.position as Vector3, camera)
			var angle := rad_to_deg(_forward(camera).angle_to(flat))
			var at_edge := angle > rad_to_deg(half_width) * Hallucinations.EDGE_FRACTION.x - 0.5 \
				and angle > Hallucinations.GAZE_ANGLE_DEGREES and angle < rad_to_deg(half_width) + 0.5
			var at_back := angle > 180.0 - Hallucinations.BEHIND_SPREAD_DEGREES - 0.5
			at_edges += int(at_edge)
			behind += int(at_back)
			var near := flat.length() > Hallucinations.NEAR_VANISH_METRES - 0.1 and flat.length() < 6.6
			var on_floor := is_equal_approx((figure.position as Vector3).y, FEET.y)
			var staring := (figure.front as Vector3).dot(-flat.normalized()) > 0.99
			if edges and not ((at_edge or at_back) and near and on_floor and staring):
				_check(false, "ghost at %.1f of %.1f degrees, %.2f m, y %.2f, stare %.2f: edge of view or behind, a few metres, feet height, facing the player" % [
					angle, rad_to_deg(half_width), flat.length(), (figure.position as Vector3).y,
					(figure.front as Vector3).dot(-flat.normalized())])
				edges = false
	_check(edges, "every ghost stands at the edge of the view or behind, a few metres away, at feet height, staring at the player")
	_check(at_edges > 0 and behind > 0, "ghosts appear both at the edges and behind the player (%d / %d samples)" % [at_edges, behind])
	_check(most >= 2 and most <= 3, "one to three figures at once (max %d)" % most)
	_check(spawns >= 4, "figures keep respawning (%d spawns in 20 s)" % spawns)
	_check(apart, "two ghosts never overlap")

	var before := _positions(node)
	node.set_active(true)
	_check(_positions(node) == before, "a repeated set_active(true) keeps the figures")

	# Unwatched figures fade fully in and creep toward the player.
	var watched: Dictionary = {}
	for figure: Dictionary in node.get_apparitions():
		if not figure.leaving and _flat(figure.position as Vector3, camera).length() > Hallucinations.NEAR_VANISH_METRES + 0.5:
			watched = figure
	var start_distance := _flat(watched.position as Vector3, camera).length()
	_steps(node, 4)
	var later := _find_at(node, watched.position as Vector3)
	_check(not later.is_empty() and _flat(later.position as Vector3, camera).length() < start_distance,
		"the ghost creeps toward the player")

	node.set_active(false)
	_check(node.get_apparitions().all(func(figure: Dictionary) -> bool: return figure.leaving), "set_active(false) fades every figure out")
	_steps(node, 14)
	_check(node.get_apparitions().is_empty(), "the figures are gone 1.4 s after psychosis ends")
	_steps(node, 100)
	_check(node.get_apparitions().is_empty(), "no new figure while inactive")
	node.queue_free()


func _test_gaze_fades(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var node := _make(stage, camera, feet, 23)
	node.set_active(true)
	_steps(node, 40)
	var target: Dictionary = {}
	for figure: Dictionary in node.get_apparitions():
		if not figure.leaving:
			target = figure
	_check(not target.is_empty(), "a figure to look at")
	if target.is_empty():
		node.queue_free()
		return
	# 15 degrees off its centre is not "straight at it".
	camera.look_at(target.aim as Vector3)
	camera.global_rotate(Vector3.UP, deg_to_rad(15.0))
	_steps(node, 1)
	var near_miss := _find_at(node, target.position as Vector3)
	_check(not near_miss.is_empty() and not near_miss.leaving, "15 degrees off the ghost does not fade it")
	camera.look_at(target.aim as Vector3)
	_steps(node, 1)
	var looked := _find_at(node, target.position as Vector3)
	_check(not looked.is_empty() and looked.leaving, "looking straight at the ghost makes it fade")
	_steps(node, 5)
	_check(_find_at(node, target.position as Vector3).is_empty(), "the ghost is gone half a second later")
	camera.rotation = Vector3.ZERO
	node.free()


func _test_approach_vanishes(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var node := _make(stage, camera, feet, 23)
	node.set_active(true)
	_steps(node, 40)
	var target: Dictionary = {}
	for figure: Dictionary in node.get_apparitions():
		if not figure.leaving:
			target = figure
	_check(not target.is_empty(), "a ghost to walk up to")
	if target.is_empty():
		node.free()
		return
	# Walk to 1.2 m from it, still facing forward, so the gaze plays no part.
	var at := target.position as Vector3
	var away := Vector3(FEET.x - at.x, 0.0, FEET.z - at.z).normalized()
	feet.global_position = Vector3(at.x, FEET.y, at.z) + away * 1.2
	_steps(node, 1)
	var close := _find_at(node, at)
	_check(not close.is_empty() and close.leaving, "walking up to a ghost makes it vanish")
	_steps(node, 5)
	_check(_find_at(node, at).is_empty(), "the ghost is gone half a second later")
	feet.global_position = FEET
	node.free()


func _test_reduce_motion(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var node := _make(stage, camera, feet, 31)
	node.set_reduce_motion(true)
	node.set_active(true)
	var most := 0
	var spawned := 0
	var still := true
	var last := {}
	for i in 300:
		_steps(node, 1)
		var shown: Array[Dictionary] = node.get_apparitions()
		most = maxi(most, shown.size())
		if shown.is_empty():
			last = {}
			continue
		var figure: Dictionary = shown[0]
		if last.is_empty():
			spawned += 1
		elif not (last.position as Vector3).is_equal_approx(figure.position as Vector3):
			still = false
		last = figure
	_check(spawned >= 2, "reduce motion still shows figures (%d)" % spawned)
	_check(most == 1, "reduce motion: one figure at a time (max %d)" % most)
	_check(still, "reduce motion: figures never move")
	node.free()

	# Turning it on with several figures out sends the extras away.
	var busy := _make(stage, camera, feet, 11)
	busy.set_active(true)
	var tries := 0
	while busy.get_apparitions().size() < 2 and tries < 200:
		_steps(busy, 1)
		tries += 1
	busy.set_reduce_motion(true)
	_steps(busy, 14)
	_check(busy.get_apparitions().size() <= 1, "switching to reduce motion leaves one figure (%d)" % busy.get_apparitions().size())
	busy.free()


func _test_deterministic(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var a := _make(stage, camera, feet, 7)
	var b := _make(stage, camera, feet, 7)
	var c := _make(stage, camera, feet, 8)
	for node: Hallucinations in [a, b, c]:
		node.set_active(true)
	var same := true
	var differs := false
	for i in 120:
		for node: Hallucinations in [a, b, c]:
			_steps(node, 1)
		same = same and _positions(a) == _positions(b)
		differs = differs or _positions(a) != _positions(c)
	_check(same, "the same seed gives the same figures in the same places")
	_check(differs, "another seed gives other places")
	for node: Hallucinations in [a, b, c]:
		node.free()


## A 5.2 m room: every figure must stand inside it, in front of the walls.
func _test_walls(stage: Node3D, camera: Camera3D, feet: Node3D) -> void:
	var room := Node3D.new()
	stage.add_child(room)
	for wall: Array in [[Vector3(0, 0, -2.6), Vector3(5.4, 4, 0.2)], [Vector3(0, 0, 2.6), Vector3(5.4, 4, 0.2)],
			[Vector3(-2.6, 0, 0), Vector3(0.2, 4, 5.4)], [Vector3(2.6, 0, 0), Vector3(0.2, 4, 5.4)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = wall[1]
		body.add_child(shape)
		body.position = FEET + wall[0] + Vector3(0, 2, 0)
		room.add_child(body)
	await physics_frame
	await physics_frame
	var node := _make(stage, camera, feet, 5)
	node.set_active(true)
	var shown := 0
	var inside := true
	for i in 200:
		_steps(node, 1)
		for figure: Dictionary in node.get_apparitions():
			shown += 1
			var offset := (figure.position as Vector3) - FEET
			inside = inside and absf(offset.x) < 2.5 and absf(offset.z) < 2.5
	_check(shown > 0, "figures still appear in a small room")
	_check(inside, "every figure stands in front of the walls")
	node.free()
	room.free()


# --- Helpers ----------------------------------------------------------------------

func _make(stage: Node3D, camera: Camera3D, feet: Node3D, seed_value: int) -> Hallucinations:
	var node: Hallucinations = Hallucinations.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	node.set_random(rng)
	node.set_camera(camera, feet)
	stage.add_child(node)
	node.set_process(false)
	return node


func _steps(node: Hallucinations, count: int) -> void:
	for i in count:
		node.step(DT)


func _positions(node: Hallucinations) -> Array:
	return node.get_apparitions().map(func(figure: Dictionary) -> String:
		return "%v" % figure.position)


## The ghost nearest to [param position], if one is within 0.5 m.
func _find_at(node: Hallucinations, position: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := 0.5
	for figure: Dictionary in node.get_apparitions():
		var distance := (figure.position as Vector3).distance_to(position)
		if distance < best_distance:
			best = figure
			best_distance = distance
	return best


func _flat(point: Vector3, camera: Camera3D) -> Vector3:
	var offset := point - camera.global_position
	offset.y = 0.0
	return offset


func _forward(camera: Camera3D) -> Vector3:
	var forward := -camera.global_basis.z
	forward.y = 0.0
	return forward.normalized()


func _aspect(camera: Camera3D) -> float:
	var size := camera.get_viewport().get_visible_rect().size
	return size.aspect() if size.y > 0.0 else 16.0 / 9.0


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		printerr("FAIL: ", label)


func _finish() -> void:
	if _failures.is_empty():
		print("test_psychosis_hallucinations: OK")
		quit(0)
	else:
		printerr("test_psychosis_hallucinations: %d failure(s)" % _failures.size())
		quit(1)
