extends Node3D

signal access_requested
signal motion_started(opened: bool, position: Vector3)

const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")
const OPEN_SPAN := 34.0 / 24.0
const PLACEMENT_LAYER := 1 << 4
const SWEEP_STEPS := 16
## Depth of the trigger around the doorway of an automatic door: 1.25 m each side, so a
## pedestrian on the sidewalk in front of the shop does not open it (A20-016).
const AUTOMATIC_PASSAGE_DEPTH := 2.5
## Seconds an automatic door takes to open from closed. A running player (7 m/s) reaches the
## leaves 0.18 s after crossing the trigger, so the leaves also stop blocking as soon as
## they start moving (see [method _sync_leaf_collision]): the player never bumps into them.
const AUTOMATIC_OPEN_SECONDS := 0.4
const HINGED_MOTION_SECONDS := 0.9

const OPEN_PROMPT := "Abrir o cerrar puerta"
const BLOCKED_PROMPT := "Sal del marco para cerrar"
const SWEEP_PROMPT := "Apártate de la puerta"
## Seconds a door opened for staff or a client stays open after their last request.
const STAFF_CLOSE_DELAY := 1.5
## Seconds the refusal prompt stays before the plain prompt returns.
const REFUSAL_PROMPT_SECONDS := 1.5

var is_open := false
var access_locked := false:
	set(value):
		access_locked = value
		_sync_prompts()
## Prompt shown while [member access_locked] (e.g. "Comprar Startup").
## Empty keeps the plain open/close prompt.
var locked_prompt := "":
	set(value):
		locked_prompt = value
		_sync_prompts()
## Price in lucas shown with the money icon next to [member locked_prompt]; 0 shows none.
var locked_price := 0:
	set(value):
		locked_price = value
		_sync_prompts()
var _targets: Array[WorldInteractable] = []
var _tracks: Array[Dictionary] = []
var _passage: Area3D
var _players: Array[CharacterBody3D] = []
var _automatic := false
var _progress := 0.0
var _motion: Tween
var _sound_center := Vector3.ZERO
## Leaf boxes at every sweep step, in door space: {"shape": BoxShape3D, "pose": Transform3D}.
var _sweep_poses: Array[Dictionary] = []
var _leaf_shapes: Array[CollisionShape3D] = []
var _leaves_block := true
var _staff_opened := false
var _staff_hold := 0.0


func _ready() -> void:
	set_physics_process(false)


func bind(player: AnimationPlayer, prefix: String, automatic: bool) -> void:
	_automatic = automatic
	var root := player.get_node(player.root_node)
	var leaves: Array[Node3D] = []
	for animation_name in player.get_animation_list():
		if animation_name == &"RESET":
			continue
		var clip := player.get_animation(animation_name)
		for index in clip.get_track_count():
			var type := clip.track_get_type(index)
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
				continue
			var leaf := root.get_node_or_null(clip.track_get_path(index)) as Node3D
			if leaf == null or not String(leaf.name).begins_with(prefix):
				continue
			if not leaves.has(leaf):
				leaves.append(leaf)
			var start := clip.track_get_key_time(index, 0)
			var end := minf(start + OPEN_SPAN, clip.length)
			# Godot also imports the resting pose of other leaves into each action.
			var moves := false
			if type == Animation.TYPE_POSITION_3D:
				moves = not clip.position_track_interpolate(index, start).is_equal_approx(clip.position_track_interpolate(index, end))
			else:
				moves = not clip.rotation_track_interpolate(index, start).is_equal_approx(clip.rotation_track_interpolate(index, end))
			if not moves:
				continue
			_tracks.append({
				"node": leaf, "clip": clip, "track": index, "type": type,
				"start": start, "end": end,
			})
	assert(not _tracks.is_empty(), "Missing authored animation for " + prefix)
	if leaves.is_empty():
		return
	_apply(0.0)
	var doorway := AABB()
	var leaf_bounds: Array[AABB] = []
	var sweeps: Array[AABB] = []
	var inverse := global_transform.affine_inverse()
	for leaf in leaves:
		var bounds := _leaf_bounds(leaf)
		var local := inverse * leaf.global_transform * bounds
		doorway = doorway.merge(local) if doorway.has_volume() else local
		leaf_bounds.append(bounds)
		sweeps.append(local)
		_add_sweep_pose(inverse * leaf.global_transform, bounds)
	for step in range(1, SWEEP_STEPS + 1):
		_apply(float(step) / SWEEP_STEPS)
		for index in leaves.size():
			var moved := inverse * leaves[index].global_transform * leaf_bounds[index]
			sweeps[index] = sweeps[index].merge(moved)
			_add_sweep_pose(inverse * leaves[index].global_transform, leaf_bounds[index])
	_apply(0.0)
	var clearance := Area3D.new()
	clearance.name = "DoorPlacementClearance"
	clearance.collision_layer = PLACEMENT_LAYER
	clearance.collision_mask = 0
	clearance.monitoring = false
	add_child(clearance)
	for index in leaves.size():
		_add_box(clearance, sweeps[index].grow(0.04))
		_mount_leaf(leaves[index], leaf_bounds[index])
	_passage = Area3D.new()
	_passage.add_to_group(&"door_passage")
	_passage.collision_layer = 0
	_passage.collision_mask = CollisionLayers.CHARACTERS
	_passage.monitorable = false
	_passage.body_entered.connect(_entered)
	_passage.body_exited.connect(_exited)
	add_child(_passage)
	var passage_size := Vector3(doorway.size.x, doorway.size.y, AUTOMATIC_PASSAGE_DEPTH if automatic else 0.54)
	_sound_center = doorway.get_center()
	_add_box(_passage, AABB(doorway.get_center() - passage_size * 0.5, passage_size))


func _add_sweep_pose(leaf_pose: Transform3D, bounds: AABB) -> void:
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	_sweep_poses.append({"shape": shape, "pose": leaf_pose * Transform3D(Basis.IDENTITY, bounds.get_center())})


func _leaf_bounds(leaf: Node3D) -> AABB:
	var bounds := AABB()
	var inverse := leaf.global_transform.affine_inverse()
	for mesh: MeshInstance3D in leaf.find_children("*", "MeshInstance3D", true, false):
		# The static batcher must leave moving leaf geometry attached to the door.
		mesh.add_to_group(&"animated_door_leaf")
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(piece) if bounds.has_volume() else piece
	return bounds


func _mount_leaf(leaf: Node3D, bounds: AABB) -> void:
	var body := AnimatableBody3D.new()
	body.name = "DoorCollision"
	body.sync_to_physics = false
	leaf.add_child(body)
	var shape := _add_box(body, bounds)
	if _automatic:
		_leaf_shapes.append(shape)
	if not _automatic:
		var target := WorldInteractable.new()
		target.interactable_id = &"playtest_door"
		target.prompt_text = OPEN_PROMPT
		target.collision_layer = 0
		target.collision_mask = 0
		target.monitoring = false
		target.interaction_requested.connect(_toggle)
		body.add_child(target)
		_targets.append(target)
		_sync_prompts()


func _sync_prompts() -> void:
	var locked := access_locked and not locked_prompt.is_empty()
	var prompt := OPEN_PROMPT
	if locked:
		prompt = locked_prompt
	elif is_open and _is_player_in_passage():
		prompt = BLOCKED_PROMPT
	for target in _targets:
		target.prompt_text = prompt
		target.prompt_price = locked_price if locked else 0


func _add_box(parent: Node3D, bounds: AABB) -> CollisionShape3D:
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	hitbox.shape = shape
	hitbox.position = bounds.get_center()
	parent.add_child(hitbox)
	return hitbox


func _toggle(_id: StringName, _player: Node) -> void:
	if access_locked:
		access_requested.emit()
		return
	if is_open and _is_player_in_passage():
		return
	if _is_player_in_sweep():
		_refuse()
		return
	# The player now owns the door: staff never close it behind them.
	_staff_opened = false
	set_physics_process(false)
	_set_open(not is_open)


## Opens the door for an employee or a client walking through. They keep calling it while
## they stand at the door; once they stop, the door closes again after
## [constant STAFF_CLOSE_DELAY] unless the player stands in the passage or the sweep.
## A door the player opened is left open. Returns whether the leaves are open enough to pass.
func open_for_staff() -> bool:
	if access_locked:
		return false
	if not is_open:
		if _is_player_in_sweep():
			return false
		_staff_opened = true
		_set_open(true)
	if _staff_opened:
		_staff_hold = STAFF_CLOSE_DELAY
		set_physics_process(true)
	return _progress >= 0.9


func _physics_process(delta: float) -> void:
	_staff_hold -= delta
	if _staff_hold > 0.0 or _is_player_in_passage() or _is_player_in_sweep():
		return
	_staff_opened = false
	set_physics_process(false)
	_set_open(false)


## Hinged leaves move by tween and would sweep straight through the player's capsule.
## Only the player blocks them (as in the passage): clients and staff are scripted
## walkers that wait for the door, and one standing in the arc must not lock it.
func _is_player_in_sweep() -> bool:
	if _automatic or _sweep_poses.is_empty() or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = CollisionLayers.CHARACTERS
	for sweep: Dictionary in _sweep_poses:
		query.shape = sweep.shape
		query.transform = global_transform * (sweep.pose as Transform3D)
		for hit: Dictionary in space.intersect_shape(query, 8):
			var body := hit.collider as Node
			if body is CharacterBody3D and body.is_in_group(WorldInteractable.PLAYER_GROUP):
				return true
	return false


func _refuse() -> void:
	for target in _targets:
		target.prompt_text = SWEEP_PROMPT
	get_tree().create_timer(REFUSAL_PROMPT_SECONDS).timeout.connect(_sync_prompts)


## Only the player blocks a hinged door. Employees, clients and pedestrians walk through the
## passage as CharacterBody3D too, and they must never keep a door open (T-325, A20-010).
func _entered(body: Node3D) -> void:
	if body is not CharacterBody3D or not body.is_in_group(WorldInteractable.PLAYER_GROUP):
		return
	if not _players.has(body):
		_players.append(body)
	if _automatic:
		_set_open(true)
	_sync_prompts()


func _exited(body: Node3D) -> void:
	if body is not CharacterBody3D or not _players.has(body):
		return
	_players.erase(body)
	if _automatic and _players.is_empty():
		_set_open(false)
	_sync_prompts()


func _is_player_in_passage() -> bool:
	for index in range(_players.size() - 1, -1, -1):
		if is_instance_valid(_players[index]):
			return true
		_players.remove_at(index)
	return false


func _set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	if _motion != null:
		_motion.kill()
	var target := 1.0 if value else 0.0
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_method(_apply, _progress, target, (AUTOMATIC_OPEN_SECONDS if _automatic else HINGED_MOTION_SECONDS) * absf(target - _progress))
	motion_started.emit(value, to_global(_sound_center))
	_sync_prompts()


func _apply(progress: float) -> void:
	_progress = progress
	_sync_leaf_collision()
	for item in _tracks:
		var leaf: Node3D = item.node
		var clip: Animation = item.clip
		var time := lerpf(item.start, item.end, progress)
		if item.type == Animation.TYPE_POSITION_3D:
			leaf.position = clip.position_track_interpolate(item.track, time)
		else:
			leaf.quaternion = clip.rotation_track_interpolate(item.track, time)


## An automatic door only moves when the player is already in its trigger, so its leaves
## solid only while fully shut: the moment they move they must not catch a player who
## arrives faster than they open.
func _sync_leaf_collision() -> void:
	if not _automatic:
		return
	var blocks := _progress <= 0.0
	if blocks == _leaves_block:
		return
	_leaves_block = blocks
	for shape in _leaf_shapes:
		if is_instance_valid(shape):
			shape.set_deferred(&"disabled", not blocks)
