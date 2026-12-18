extends CharacterBody3D
## Walks the outdoor sidewalk network, or back and forth on one segment.
##
## On the network the walker picks a random stretch at each junction and takes
## it in the chosen direction. A wall stops them; they turn back instead of
## sliding along it. Talking freezes the route and turns the body toward the player.

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FaceMoodWander := preload("res://game/world/characters/mannequins/face_mood_wander.gd")
const Interactable := preload("res://game/core/interaction/world_interactable.gd")
const Attention := preload("res://game/world/characters/npc_attention.gd")
const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")
const SPEED := 1.25
const TURN_PAUSE := 0.55
## Wide enough to meet a post standing 0.40 m off the walk line. The mesh is about
## 0.53 m across, so the capsule also covers the visible body.
const CAPSULE_RADIUS := 0.30
const CAPSULE_HEIGHT := 1.7
const ARRIVE := 0.08
const STUCK_SECONDS := 0.8
## Farther than this from the current stretch, the walker walks back to the path.
const OFF_PATH := 1.2
## Beyond this distance from the camera (or while the player is inside a building) the
## walker sleeps: no physics probes and no animation. It wakes WAKE_MARGIN closer.
const ACTIVE_DISTANCE := 45.0
const WAKE_MARGIN := 5.0
## With the player inside a building only the walkers this close stay awake: the ones
## seen through its windows and door. The rest of the street sleeps.
const INDOOR_DISTANCE := 25.0
## Seconds between the distance checks of a sleeping or awake walker.
const WATCH_INTERVAL := 0.25

var _avatar: Node3D
var _route: PackedVector3Array
var _target := 1
var _turn_left := 0.0
var _network: RefCounted
var _rng: RandomNumberGenerator
var _node := -1
var _from := -1
var _waypoints := PackedVector3Array()
var _cursor := 1
var _stuck := 0.0
var _reversals := 0
var _conversation_animation_overridden := false
var _attention: Node
var _asleep := false
var _player_indoors := false
## Which side of a lamp the walker is using to get past it.
var _pass_side := 1


func begin(
	look: Dictionary,
	start: Vector3,
	end: Vector3,
	character_id: StringName = &"",
	display_name: String = "",
) -> void:
	_route = PackedVector3Array([start, end])
	position = start
	rotation.y = _heading(end - start)
	_body()
	await _dress(look, character_id, display_name)


## Roam [param network]. [param start_at] is a node index, or the nearest node to
## that point when it is a Vector2. A negative index picks a random node.
func begin_network(
	look: Dictionary,
	network: RefCounted,
	character_id: StringName,
	display_name: String,
	rng: RandomNumberGenerator,
	start_at: Variant = -1,
) -> void:
	_network = network
	_rng = rng
	var start := _resolve_start(start_at)
	var nxt: int = network.call(&"next_index", start, -1, rng)
	_from = start
	_node = nxt
	var points: PackedVector3Array = network.get(&"points")
	_waypoints = PackedVector3Array([points[start], points[nxt]])
	_cursor = 1
	position = points[start]
	rotation.y = _heading(points[nxt] - points[start])
	_body()
	await _dress(look, character_id, display_name)


func _resolve_start(start_at: Variant) -> int:
	if start_at is Vector2:
		return int(_network.call(&"nearest", start_at))
	var index := int(start_at)
	if index < 0:
		var points: PackedVector3Array = _network.get(&"points")
		return _rng.randi_range(0, points.size() - 1)
	return index


func _body() -> void:
	add_to_group(&"street_pedestrians")
	var watch := Timer.new()
	watch.name = "WatchTimer"
	watch.wait_time = WATCH_INTERVAL
	watch.timeout.connect(_refresh_sleep)
	add_child(watch)
	watch.start()
	collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	collision_mask = CollisionLayers.STATIC_WORLD
	safe_margin = 0.01
	var shape := CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = CAPSULE_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = CAPSULE_HEIGHT * 0.5
	add_child(collision)


func _dress(look: Dictionary, character_id: StringName, display_name: String) -> void:
	_avatar = Avatar.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	await _avatar.build_paced(Avatar.normalize(look))
	_avatar.play_loop(&"Caminar")
	var moods := FaceMoodWander.new()
	moods.name = "Moods"
	_avatar.add_child(moods)
	if character_id.is_empty():
		return
	set_meta(&"character_id", character_id)
	var talk := Interactable.new() as WorldInteractable
	talk.interactable_id = &"npc_talk"
	talk.interaction_kind = &"dialogue"
	talk.prompt_text = "Hablar con %s" % display_name
	talk.set_meta(&"character_id", character_id)
	add_child(talk)
	var attention := Attention.new()
	attention.name = "Attention"
	add_child(attention)
	_attention = attention


func hold_for_conversation(focus: Vector3) -> void:
	_conversation_animation_overridden = true
	var moods := _avatar.get_node_or_null(^"Moods") if _avatar != null else null
	if moods != null:
		moods.call(&"react", "feliz" if randf() < 0.7 else "sorprendido", 6.0)
	var attention := get_node_or_null(^"Attention")
	if attention != null:
		attention.call(&"hold_for_conversation", focus)


func release_conversation() -> void:
	var attention := get_node_or_null(^"Attention")
	if attention != null:
		attention.call(&"release_conversation")


func _in_conversation() -> bool:
	return is_instance_valid(_attention) and bool(_attention.call(&"is_holding"))


## True while the walker is not simulated (far from the camera, or the player is inside).
func is_asleep() -> bool:
	return _asleep


## The map tells the walkers when the player goes inside a building or comes out: from
## there only the street by its windows and door shows, so only nearby walkers keep walking.
func set_player_indoors(indoors: bool) -> void:
	_player_indoors = indoors
	_refresh_sleep()


func _refresh_sleep() -> void:
	var sleep := _should_sleep()
	if sleep == _asleep:
		return
	_asleep = sleep
	set_physics_process(not sleep)
	if _avatar != null:
		# Disabling the avatar also pauses its animation and the NPC head look under it.
		_avatar.process_mode = Node.PROCESS_MODE_DISABLED if sleep else Node.PROCESS_MODE_INHERIT


func _should_sleep() -> bool:
	if _in_conversation():
		return false
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return _player_indoors  # Nothing to judge by: keep walking unless indoors.
	var limit := (INDOOR_DISTANCE if _player_indoors else ACTIVE_DISTANCE) - (WAKE_MARGIN if _asleep else 0.0)
	return camera.global_position.distance_squared_to(global_position) > limit * limit


func _physics_process(delta: float) -> void:
	if _in_conversation():
		_conversation_animation_overridden = true
		return
	if _conversation_animation_overridden:
		_conversation_animation_overridden = false
		_resume_locomotion_animation()
	if _network != null:
		_walk_network(delta)
		return
	if _route.is_empty():
		return
	var destination := _route[_target]
	if _turn_left > 0.0:
		_turn_left -= delta
		rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
		if _turn_left <= 0.0 and _avatar != null:
			_avatar.play_loop(&"Caminar")
		return
	rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
	_step(destination, delta, true)
	_plant(_route[1 - _target], destination)
	var remaining := destination - global_position
	remaining.y = 0.0
	if remaining.length() <= ARRIVE:
		_target = 1 - _target
		_turn_left = TURN_PAUSE
		if _avatar != null:
			_avatar.play_loop(&"Reposo")


func _resume_locomotion_animation() -> void:
	if _avatar == null:
		return
	var has_route: bool = _network != null or not _route.is_empty()
	var walking: bool = has_route and _turn_left <= 0.0
	_avatar.play_loop(&"Caminar" if walking else &"Reposo")


func _walk_network(delta: float) -> void:
	if _cursor <= 0 or _cursor >= _waypoints.size():
		return
	if _distance_to_segment() > OFF_PATH:
		_rejoin()
		return
	var destination := _waypoints[_cursor]
	if _turn_left > 0.0:
		_turn_left -= delta
		rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
		if _turn_left <= 0.0 and _avatar != null:
			_avatar.play_loop(&"Caminar")
		return
	rotation.y = rotate_toward(rotation.y, _heading(destination - global_position), 6.0 * delta)
	var blocked := _step(destination, delta, false)
	if blocked:
		_pass_around(destination, delta)
	_plant(_waypoints[_cursor - 1], destination)
	# The probes below only run after a blocked step (A21-007). Beside a lamp the line
	# back to the waypoint still crosses the post, but the street ahead is free. A wall
	# blocks that direction too, so they turn back.
	if not blocked or _forward_open(destination) or _forward_open(global_position + _segment_forward()):
		_stuck = 0.0
	else:
		_stuck += delta
	var remaining := destination - global_position
	remaining.y = 0.0
	if remaining.length() <= ARRIVE:
		_arrive_network()
	elif _stuck >= STUCK_SECONDS:
		_reverse_network()


func _arrive_network() -> void:
	var nxt: int = _network.call(&"next_index", _node, _from, _rng)
	_from = _node
	_node = nxt
	var points: PackedVector3Array = _network.get(&"points")
	_push_waypoint(points[nxt])
	_stuck = 0.0
	_reversals = 0
	_pause_for_turn()


func _reverse_network() -> void:
	_reversals += 1
	if _from < 0 or _reversals >= 2:
		_take_another_street()
		return
	var back := _from
	_from = _node
	_node = back
	var points: PackedVector3Array = _network.get(&"points")
	_push_waypoint(points[back])
	_stuck = 0.0
	_pause_for_turn()


## Leave the blocked stretch and continue along a different one.
func _take_another_street() -> void:
	var points: PackedVector3Array = _network.get(&"points")
	var here := Vector2(global_position.x, global_position.z)
	var stand: int = _network.call(&"nearest", here)
	var nxt: int = _network.call(&"next_index", stand, _node, _rng)
	_from = stand
	_node = nxt
	_push_waypoint(points[nxt])
	_stuck = 0.0
	_reversals = 0
	_pause_for_turn()


## Makes [param point] the next waypoint. Only the stretch being walked (the last two
## waypoints) is kept, so the list does not grow for the whole session (A21-016).
func _push_waypoint(point: Vector3) -> void:
	_waypoints.append(point)
	if _waypoints.size() > 2:
		_waypoints = _waypoints.slice(_waypoints.size() - 2)
	_cursor = _waypoints.size() - 1


## Walk back to the nearest stretch of the network.
func _rejoin() -> void:
	var here := Vector2(global_position.x, global_position.z)
	var goal: int = _network.call(&"nearest", here)
	var points: PackedVector3Array = _network.get(&"points")
	_waypoints = PackedVector3Array([global_position, points[goal]])
	_cursor = 1
	_from = -1
	_node = goal
	_stuck = 0.0
	_reversals = 0
	_pause_for_turn()


func _distance_to_segment() -> float:
	var origin := _waypoints[_cursor - 1]
	var destination := _waypoints[_cursor]
	var start := Vector2(origin.x, origin.z)
	var end := Vector2(destination.x, destination.z)
	var at := Vector2(global_position.x, global_position.z)
	var span := end - start
	var length_squared := span.length_squared()
	if length_squared < 0.0001:
		return at.distance_to(start)
	var along := clampf((at - start).dot(span) / length_squared, 0.0, 1.0)
	return at.distance_to(start + span * along)


func _pause_for_turn() -> void:
	var ahead := _waypoints[_cursor] - global_position
	if absf(wrapf(_heading(ahead) - rotation.y, -PI, PI)) <= 0.6:
		return
	_turn_left = TURN_PAUSE
	if _avatar != null:
		_avatar.play_loop(&"Reposo")


func _plant(origin: Vector3, destination: Vector3) -> void:
	var route := destination - origin
	route.y = 0.0
	var span := route.length()
	var along := 0.0
	if span > 0.001:
		var walked := global_position - origin
		walked.y = 0.0
		along = clampf(walked.dot(route / span) / span, 0.0, 1.0)
	global_position.y = lerpf(origin.y, destination.y, along)


func _step(destination: Vector3, delta: float, slide_aside: bool) -> bool:
	var motion := destination - global_position
	motion.y = 0.0
	var distance := motion.length()
	if distance < 0.001:
		return false
	var step := minf(SPEED * delta, distance)
	motion = motion / distance * step
	var hit := move_and_collide(motion)
	if hit != null and hit.get_normal().y > 0.45:
		var rest := hit.get_remainder()
		rest.y = 0.0
		if rest.length() > 0.001:
			var ground := move_and_collide(rest)
			if ground == null or ground.get_normal().y > 0.45:
				hit = null
			else:
				hit = ground
		else:
			hit = null
	if hit == null or not slide_aside:
		return hit != null
	var normal := hit.get_normal()
	normal.y = 0.0
	var slide := Vector3.ZERO
	if normal.length_squared() > 0.0001:
		slide = hit.get_remainder().slide(normal.normalized())
		slide.y = 0.0
	if slide.length() < step * 0.25:
		var side := Vector3(-motion.z, 0.0, motion.x).normalized() * step
		if move_and_collide(side) != null:
			move_and_collide(-side * 0.5)
	elif slide.length_squared() > 0.000001:
		move_and_collide(slide)
	return false


## Step to the side of a lamp, staying close to the path. A wide wall blocks both
## sides, so the walker does not follow it away from the street.
func _segment_forward() -> Vector3:
	var forward := _waypoints[_cursor] - _waypoints[_cursor - 1]
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return Vector3.FORWARD
	return forward.normalized()


func _pass_around(destination: Vector3, delta: float) -> void:
	var forward := _segment_forward()
	var step := minf(SPEED * delta, destination.distance_to(global_position))
	if step < 0.001:
		return
	# Already beside the post: keep walking the street instead of turning into it.
	# A head-on scrape does not count, so the side step still runs.
	if _try_pass(forward * step, _pass_side, step * 0.5):
		return
	var left := Vector3(-forward.z, 0.0, forward.x)
	var sides: Array[int] = [_pass_side, -_pass_side]
	for side in sides:
		if _try_pass(left * float(side) * step + forward * step, side, 0.0):
			return
		if _try_pass(left * float(side) * step, side, 0.0):
			return


## True when a short step toward [param destination] is free. The probe is undone.
func _forward_open(destination: Vector3) -> bool:
	var motion := destination - global_position
	motion.y = 0.0
	var distance := motion.length()
	if distance <= ARRIVE:
		return true
	var step := minf(SPEED * 0.05, distance)
	motion = motion / distance * step
	var before := global_position
	var hit := _wall_hit(motion)
	global_position = before
	return hit == null


func _try_pass(motion: Vector3, side: int, min_along: float) -> bool:
	var before := global_position
	var hit := _wall_hit(motion)
	if hit != null:
		var normal := hit.get_normal()
		normal.y = 0.0
		if normal.length_squared() > 0.0001:
			var slide := hit.get_remainder().slide(normal.normalized())
			slide.y = 0.0
			if slide.length_squared() > 0.000001:
				_wall_hit(slide)
	var moved := global_position - before
	moved.y = 0.0
	# A scrape on the post is not a step. A wide wall lets them creep along its
	# face and leave the street, so that step is cancelled and they turn back.
	if moved.dot(_segment_forward()) < min_along or moved.length() < motion.length() * 0.2 or _distance_to_segment() > 0.75:
		global_position = before
		return false
	_pass_side = side
	return true


## Moves [param motion], ignoring the pavement, and reports a wall that stopped it.
func _wall_hit(motion: Vector3) -> KinematicCollision3D:
	var hit := move_and_collide(motion)
	if hit != null and hit.get_normal().y > 0.45:
		var rest := hit.get_remainder()
		rest.y = 0.0
		if rest.length() > 0.001:
			var ground := move_and_collide(rest)
			if ground == null or ground.get_normal().y > 0.45:
				return null
			return ground
		return null
	return hit


func _heading(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)
