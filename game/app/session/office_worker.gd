extends Node3D

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FaceMoodWander := preload("res://game/world/characters/mannequins/face_mood_wander.gd")
const Attention := preload("res://game/world/characters/npc_attention.gd")
const PHONE := preload("res://game/world/environment/playtest_assets/phone_tier1.glb")
const WALK_SPEED := 2.0
const SIT := &"Sentarse"
# Vibecoding: swing the authored arm toward the keyboard. The elbow keeps its
# authored bend, so the sleeve and cuff do not tear.
const TYPING_HAND_FORWARD := 0.18

enum State { AWAY, ARRIVING, SITTING, SEATED, STANDING, LEAVING, WAITING, LINGERING }
const VANISH_DISTANCE := 9.0
## A seated worker farther than this from the camera, behind it or hidden (interior
## culling hides its room) keeps its last pose: no IK, no clip advance.
const POSE_DISTANCE := 20.0
## Seconds between checks of whether a seated worker is in view.
const WATCH_INTERVAL := 0.25
## Seconds between steering rays and door checks of a walking worker (5 per second).
const STEER_INTERVAL := 0.2
## Failed desk routes after the daily before the worker snaps back to its seat.
const MAX_ROUTE_RETRIES := 5
const REQUIRED_CLIPS: Array[StringName] = [SIT, &"Caminar", &"Reposo", &"CelularSentado", &"Pillado"]
const REQUIRED_BONES: Array[String] = [
	"pelvis", "head", "upper_arm.L", "upper_arm.R", "hand.L", "hand.R",
	"thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R",
]

var _state := State.AWAY
var _avatar: Node3D
var _animation: AnimationPlayer
var _pose_clip: StringName
var _rig: Skeleton3D
var _hand_rest_point: Dictionary = {}
var _upper_rest_pose: Dictionary = {}
var _chair: Node3D
var _world: Node3D
var _room: StringName
var _desk: Node3D
var _keyboard: MeshInstance3D
var _phone: Node3D
var _hips: Vector3
var _bones: Dictionary[String, int] = {}
## True while the player could see the seated worker; refreshed every WATCH_INTERVAL.
var _watched := true
var _watch_timer := 0.0
var _steer_timer := 0.0
var _steer_for := Vector3.INF
var _steer_point := Vector3.ZERO
var _door_blocked := false
## Typing geometry, valid while the desk and the keyboard keep this position and facing.
# What the cached typing geometry was computed from (desk and keyboard pose), kept in
# fields so the per-frame "did anything move" check allocates nothing.
var _geometry_desk_origin := Vector3.ZERO
var _geometry_desk_axis := Vector3.ZERO
var _geometry_keyboard_origin := Vector3.ZERO
var _geometry_keyboard_axis := Vector3.ZERO
var _geometry_has_keyboard := false
var _geometry_ready := false
var _desk_top_local_y := 0.0
var _keys_top_world_y := NAN
var _forward: Vector3
var _chair_root: Vector3
var _transition_origin: Vector3
var _path := PackedVector3Array()
var _waypoint := 0
var _on_shift := false
var _distracted := false
var _working := false
var _caught_time := 0.0
var _elapsed := 0.0
var _route_retry := 0.0
var _arrival_spacing := 0.0
var _daily_chair: Node3D
var _next_seat: Dictionary = {}
var _daily_return_pending := false
var _return_attempts := 0
## False when the avatar lacks its rig: the worker then never leaves AWAY.
var _rig_ok := true


func setup(world: Node3D, desk: Node3D, chair: Node3D, computer: Node3D, room: StringName,
		look: Dictionary, video: Texture2D) -> void:
	_world = world
	_desk = desk
	_chair = chair
	_room = room
	_keyboard = computer.find_child("Teclado*", true, false) as MeshInstance3D
	if _keyboard != null:
		_keyboard.add_to_group(&"static_mesh_batcher_opt_out")
	var employee := String(get_parent().get_meta(&"employee", "employee_0")).get_slice("_", 1).to_int()
	_arrival_spacing = float(posmod(employee, 11)) * 0.43
	_avatar = _build_avatar(look)
	var players := _avatar.find_children("*", "AnimationPlayer", true, false)
	var skeletons := _avatar.find_children("*", "Skeleton3D", true, false)
	_animation = players.front() as AnimationPlayer if not players.is_empty() else null
	_rig = skeletons.front() as Skeleton3D if not skeletons.is_empty() else null
	var problem := _rig_problem()
	_rig_ok = problem.is_empty()
	if _rig_ok:
		_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		# A warning, not an error: the session keeps running without this worker.
		push_warning("OfficeWorker %s: %s; the worker stays away." % [get_path(), problem])
	_set_seat(desk, chair)
	_phone = PHONE.instantiate()
	add_child(_phone)
	var screen := _phone.find_child("Pantalla*", true, false) as MeshInstance3D
	if screen != null:
		var bounds := screen.get_aabb()
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(bounds.size.x, bounds.size.y) * 0.93
		var material := StandardMaterial3D.new()
		material.albedo_texture = video
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		quad.material = material
		panel.mesh = quad
		screen.add_child(panel)
		panel.position = Vector3(bounds.get_center().x, bounds.get_center().y, bounds.end.z + 0.001)
	_phone.hide()
	hide()


func _build_avatar(look: Dictionary) -> Node3D:
	var avatar := Avatar.new()
	add_child(avatar)
	avatar.build(look)
	avatar.add_child(Attention.new())
	var moods := FaceMoodWander.new()
	moods.name = "Moods"
	avatar.add_child(moods)
	return avatar


## Index of [param bone], looked up once: find_bone is a name search.
func _bone_index(bone: String) -> int:
	if not _bones.has(bone):
		_bones[bone] = _rig.find_bone(bone)
	return _bones[bone]


## Fills the typing geometry the first time the worker sits (and again if the desk or the
## keyboard moves): scanning the desk meshes every frame was the cost (A02-006).
func _refresh_typing_geometry() -> void:
	var has_keyboard := is_instance_valid(_keyboard)
	if _geometry_ready and not _typing_geometry_moved(has_keyboard):
		return
	_geometry_ready = true
	_geometry_desk_origin = _desk.global_position
	_geometry_desk_axis = _desk.global_basis.z
	_geometry_has_keyboard = has_keyboard
	if has_keyboard:
		_geometry_keyboard_origin = _keyboard.global_position
		_geometry_keyboard_axis = _keyboard.global_basis.z
	_desk_top_local_y = _world._bounds(_desk).end.y
	_keys_top_world_y = NAN
	if is_instance_valid(_keyboard):
		var keys: AABB = _keyboard.global_transform * _keyboard.get_aabb()
		_keys_top_world_y = keys.end.y


func _refresh_watched(delta: float) -> void:
	_watch_timer -= delta
	if _watch_timer > 0.0:
		return
	_watch_timer = WATCH_INTERVAL
	_watched = _compute_watched()


func _compute_watched() -> bool:
	if not is_visible_in_tree():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true  # Nothing to judge by: keep the worker alive.
	var offset := global_position - camera.global_position
	if offset.length_squared() > POSE_DISTANCE * POSE_DISTANCE:
		return false
	return offset.length_squared() < 0.04 or (-camera.global_basis.z).dot(offset.normalized()) > 0.0


## True when the desk or the keyboard is not where the cached geometry was taken. It runs
## every frame per typing worker, so it compares fields and builds no array.
func _typing_geometry_moved(has_keyboard: bool) -> bool:
	if has_keyboard != _geometry_has_keyboard:
		return true
	if _desk.global_position != _geometry_desk_origin or _desk.global_basis.z != _geometry_desk_axis:
		return true
	return has_keyboard and (_keyboard.global_position != _geometry_keyboard_origin \
			or _keyboard.global_basis.z != _geometry_keyboard_axis)


## What the avatar is missing for the walk, sit and typing poses; empty when complete.
func _rig_problem() -> String:
	if _animation == null:
		return "the avatar has no AnimationPlayer"
	if _rig == null:
		return "the avatar has no Skeleton3D"
	for clip in REQUIRED_CLIPS:
		if not _animation.has_animation(clip):
			return "the avatar has no '%s' animation" % clip
	for bone in REQUIRED_BONES:
		if _rig.find_bone(bone) < 0:
			return "the avatar skeleton has no '%s' bone" % bone
	return ""


func _set_seat(desk: Node3D, chair: Node3D) -> void:
	_forward = (desk.global_position - chair.global_position).slide(Vector3.UP).normalized()
	if _forward.is_zero_approx():
		_forward = chair.global_basis.z.normalized()
	var swivel := chair.get_node_or_null(^"SeatSwivel") as Node3D
	if swivel != null:
		swivel.global_rotation.y = atan2(_forward.x, _forward.z)
	var cushion := chair.find_child("Asiento acolchado", true, false) as MeshInstance3D
	var top := chair.to_global(Vector3(0, 0.525, 0.03))
	if cushion != null:
		var bounds := cushion.get_aabb()
		top = cushion.to_global(Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z))
	# The pelvis joint is inside the hips; anchoring it on the cushion embeds the thighs.
	_hips = top + Vector3.UP * 0.10 + _forward * 0.025
	_chair_root = Vector3(_hips.x, chair.global_position.y, _hips.z)


func join_daily(table: Node3D, chair: Node3D) -> bool:
	return _on_shift and visible and _state not in [State.AWAY, State.WAITING] and _walk_to_seat(table, chair)


func is_seated_at_daily() -> bool:
	return is_instance_valid(_daily_chair) and _state == State.SEATED


func return_from_daily() -> void:
	if _state == State.AWAY:
		_daily_return_pending = false
		return
	_daily_return_pending = not _walk_to_seat(_desk, _chair)
	if not _daily_return_pending:
		_return_attempts = 0
		return
	_return_attempts += 1
	if _return_attempts >= MAX_ROUTE_RETRIES:
		push_warning("OfficeWorker %s: no route back to the desk after %d tries; snapping to the seat." \
			% [get_path(), _return_attempts])
		_snap_to_desk_seat()
		return
	_route_retry = 0.6


## A worker the office layout boxed in at the daily table sits back at its own desk.
func _snap_to_desk_seat() -> void:
	_daily_return_pending = false
	_return_attempts = 0
	_next_seat.clear()
	_daily_chair = null
	_set_seat(_desk, _chair)
	global_position = _chair_root
	global_rotation.y = atan2(_forward.x, _forward.z)
	_state = State.SEATED
	_phone.hide()
	_play(SIT, false)
	_animation.seek(_animation.get_animation(SIT).length - 0.01, true)
	_animation.pause()
	_capture_arm_poses()
	if not _on_shift:
		_begin_seat(false)


func _walk_to_seat(desk: Node3D, chair: Node3D) -> bool:
	var seated := _state in [State.SEATED, State.SITTING, State.STANDING]
	var starts: Array[Vector3] = [global_position]
	if seated:
		var side := _forward.cross(Vector3.UP) * 0.68
		starts = [_chair_root + side, _chair_root - side]
	var side := (desk.global_position - chair.global_position).slide(Vector3.UP).normalized().cross(Vector3.UP) * 0.68
	var office := StringName(String(_room).get_slice("_", 0))
	for start: Vector3 in starts:
		for goal: Vector3 in [chair.global_position + side, chair.global_position - side]:
			var path: PackedVector3Array = _world.meeting_walk(office, start, goal, RID())
			if path.is_empty():
				continue
			path.insert(0, start)
			_next_seat = {"desk": desk, "chair": chair, "path": path}
			if _state == State.SEATED:
				_begin_seat(false)
			elif not seated:
				_start_seat_walk()
			return true
	return false


func _start_seat_walk() -> void:
	var desk: Node3D = _next_seat["desk"]
	var chair: Node3D = _next_seat["chair"]
	_path = _next_seat["path"]
	_next_seat.clear()
	_daily_chair = chair if desk != _desk else null
	_set_seat(desk, chair)
	_waypoint = 0
	_reset_steering()
	_state = State.ARRIVING
	_phone.hide()
	_play(&"Caminar", true)


func update_shift(on_shift: bool, distracted: bool, working: bool) -> void:
	_distracted = distracted
	_working = working
	if on_shift == _on_shift:
		return
	_on_shift = on_shift
	if on_shift and _state in [State.AWAY, State.LINGERING]:
		_start_walk(true)
	elif not on_shift and _state == State.SEATED:
		_begin_seat(false)
	elif not on_shift and _state == State.WAITING:
		_stay_away()


## Leave the meeting. Stands up if seated, then walks out. A missing route still
## walks several metres away from the chair instead of idling on the furniture.
func dismiss() -> void:
	_on_shift = false
	if _state == State.SEATED or _state == State.SITTING:
		_begin_seat(false)
		return
	if _state == State.STANDING:
		return
	if _state in [State.AWAY, State.WAITING]:
		# Never arrived: walking out would show it at its chair first.
		_stay_away()
		return
	_start_walk(false)


func _stay_away() -> void:
	_state = State.AWAY
	_phone.hide()
	hide()


func catch_phone() -> void:
	if _state == State.SEATED and _pose_clip == &"CelularSentado":
		_distracted = false
		_caught_time = _animation.get_animation(&"Pillado").length
		_play(&"Pillado", false)
		var moods := _avatar.get_node_or_null(^"Moods")
		if moods != null:
			moods.call(&"react", "asustado", _caught_time + 1.5)


func is_showing_phone() -> bool:
	return visible and _phone.visible


func get_room() -> StringName:
	return _room


func _player_can_see(point: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var toward := point - camera.global_position
	if toward.length_squared() < 0.04:
		return true
	return (-camera.global_basis.z).dot(toward.normalized()) > 0.25


func _player_is_far(point: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	return camera.global_position.distance_to(point) > VANISH_DISTANCE


func _should_vanish() -> bool:
	return _player_is_far(global_position) and not _player_can_see(global_position)


func _process(delta: float) -> void:
	if _state == State.AWAY:
		return
	if _daily_return_pending:
		_route_retry -= delta
		if _route_retry <= 0:
			return_from_daily()
	_elapsed += delta
	if _state == State.SEATED:
		_refresh_watched(delta)
	if _state != State.SEATED or _watched:
		_animation.advance(delta)
	match _state:
		State.ARRIVING, State.LEAVING:
			_walk(delta)
		State.SITTING, State.STANDING:
			_seat_transition()
		State.SEATED:
			_update_seated(delta)
		State.WAITING:
			_route_retry -= delta
			if not _on_shift:
				_stay_away()
			elif _route_retry <= 0.0:
				_start_walk(true)
		State.LINGERING:
			if _should_vanish():
				_state = State.AWAY
				hide()


func _start_walk(arriving: bool) -> void:
	if not _rig_ok:
		_stay_away()
		return
	_state = State.ARRIVING if arriving else State.LEAVING
	if _room == &"house" and _world.has_method(&"house_visitor_route"):
		_path = _world.house_visitor_route(_chair_root, _forward)
	else:
		_path = _world.office_staff_route(_room, _chair_root, _forward)
	if _path.is_empty():
		if arriving:
			_state = State.WAITING
			_route_retry = 2.0
			_play(&"Reposo", true)
			return
		var away := -_forward
		if away.length_squared() < 0.01:
			away = Vector3.FORWARD
		away = away.normalized()
		_path = PackedVector3Array([global_position + away * 6.0])
	if arriving:
		if _path.size() >= 2:
			var last := _path[_path.size() - 1]
			var previous := _path[_path.size() - 2]
			_path.append(last + previous.direction_to(last) * _arrival_spacing)
		_path.reverse()
		var entrance := _path[0]
		if global_position.distance_to(entrance) > 1.5 and _player_can_see(entrance) \
				and not _player_is_far(entrance):
			_state = State.WAITING
			_route_retry = 0.4
			hide()
			return
		if global_position.distance_to(entrance) > 1.5:
			global_position = entrance
	_waypoint = 1 if arriving else 0
	_reset_steering()
	_phone.hide()
	show()
	_play(&"Caminar", true)


func _walk(delta: float) -> void:
	if _waypoint >= _path.size():
		if _state == State.ARRIVING:
			_begin_seat(true)
		elif _on_shift:
			_start_walk(true)
		else:
			if _should_vanish():
				_state = State.AWAY
				hide()
				return
			if _world.has_method(&"house_stroll_from"):
				var further: PackedVector3Array = _world.house_stroll_from(global_position)
				if not further.is_empty():
					_path = further
					_waypoint = 0
					_reset_steering()
					_play(&"Caminar", true)
					return
			_state = State.LINGERING
			_play(&"Reposo", true)
		return
	var point := _path[_waypoint]
	# The rays of steer_walk and the door lookup are the cost of a walking worker: redo
	# them 5 times per second, at once when the waypoint changes and on every frame while a
	# door blocks the way, so the worker neither waits on a stale "blocked" answer nor
	# walks on with a stale steering point once the door lets it pass.
	_steer_timer -= delta
	var refresh := _steer_timer <= 0.0 or _steer_for != point or _door_blocked
	if refresh:
		_steer_timer = STEER_INTERVAL
		_steer_for = point
		_steer_point = _world.steer_walk(global_position, point) if _world.has_method(&"steer_walk") else point
		_door_blocked = _world.staff_passage_doors(global_position, _room)
	point = _steer_point
	if point.distance_to(global_position) < 0.2:
		_waypoint += 1
		return
	if _door_blocked:
		return
	var direction := (point - global_position).slide(Vector3.UP)
	if direction.length_squared() > 0.005:
		global_rotation.y = lerp_angle(global_rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 9.0))
	global_position = global_position.move_toward(point, WALK_SPEED * delta)
	if global_position.distance_squared_to(point) < 0.0025:
		_waypoint += 1


## Forgets the cached steering of the previous path: the next [method _walk] looks again.
func _reset_steering() -> void:
	_steer_timer = 0.0
	_steer_for = Vector3.INF
	_door_blocked = false


func _begin_seat(sitting: bool) -> void:
	_state = State.SITTING if sitting else State.STANDING
	_transition_origin = global_position if sitting else _chair_root
	global_rotation.y = atan2(_forward.x, _forward.z)
	_phone.hide()
	_pose_clip = SIT
	_animation.play(SIT, 0.0, 1.0 if sitting else -1.0, not sitting)
	_animation.advance(0.0)


func _seat_transition() -> void:
	# Blend the natural rise and fall of the clip into the actual chair height.
	var length := _animation.get_animation(SIT).length
	var progress := _animation.current_animation_position / length if _animation.is_playing() else float(_state == State.SITTING)
	global_position = _transition_origin.lerp(_chair_root, smoothstep(0.0, 0.65, progress))
	_anchor_hips(smoothstep(0.30, 0.85, progress))
	if _animation.is_playing():
		return
	if _state == State.SITTING:
		_state = State.SEATED
		_watched = true
		_watch_timer = 0.0
		_play(SIT, false)
		_animation.seek(length - 0.01, true)
		_animation.pause()
		_capture_arm_poses()
		_refresh_typing_geometry()
		if not _on_shift or not _next_seat.is_empty():
			_begin_seat(false)
	elif not _next_seat.is_empty():
		_start_seat_walk()
	else:
		_start_walk(false)


func _update_seated(delta: float) -> void:
	var at_daily := is_instance_valid(_daily_chair)
	if not at_daily:
		_caught_time = maxf(0.0, _caught_time - delta)
	if at_daily:
		if _watched:
			_anchor_hips(1.0)
		return
	# Out of view only the pose sleeps (IK, hand and phone placement). The clip and the
	# phone flag still follow the state, because the session reads is_showing_phone() for
	# the startle and the office video.
	if _caught_time > 0.0:
		_update_phone(_animation.current_animation_position < 0.72)
	elif _distracted:
		if _pose_clip != &"CelularSentado":
			_play(&"CelularSentado", true)
		_update_phone(true)
	else:
		if _pose_clip != SIT:
			_play(SIT, false)
			_animation.seek(_animation.get_animation(SIT).length - 0.01, true)
			_animation.pause()
			_capture_arm_poses()
		_update_phone(false)
	if not _watched:
		return
	_anchor_hips(1.0)
	_place_feet()
	if _caught_time <= 0.0 and not _distracted and _working:
		_place_hands()


func _anchor_hips(weight: float) -> void:
	var hip := _bone_index("pelvis")
	var rest := _rig.get_bone_global_pose(hip).origin
	_avatar.position = Vector3.ZERO
	var actual := _rig.to_global(rest)
	_avatar.global_position += (_hips - actual) * weight


func _update_phone(enabled: bool) -> void:
	_phone.visible = enabled
	if not enabled or not _watched:
		return
	var hand := _rig.to_global(_rig.get_bone_global_pose(_bone_index("hand.R")).origin)
	var head := _rig.to_global(_rig.get_bone_global_pose(_bone_index("head")).origin)
	_phone.global_position = hand + _forward * 0.035
	_refresh_typing_geometry()
	_phone.global_position.y = minf(_phone.global_position.y, _desk.to_global(Vector3(0, _desk_top_local_y, 0)).y - 0.15)
	_phone.look_at(head, _forward, true)


func _capture_arm_poses() -> void:
	_hand_rest_point.clear()
	_upper_rest_pose.clear()
	for side: String in ["L", "R"]:
		var upper := _bone_index("upper_arm." + side)
		var hand := _bone_index("hand." + side)
		_hand_rest_point[side] = _rig.get_bone_global_pose(hand).origin
		_upper_rest_pose[side] = _rig.get_bone_pose(upper)


func _place_hands() -> void:
	if _hand_rest_point.is_empty():
		_capture_arm_poses()
	for side: String in ["L", "R"]:
		_swing_arm(side)


## Rotates the whole authored arm by one small swing toward the keyboard. The
## elbow and wrist keep their authored rotation, so the cuff stays attached.
func _swing_arm(side: String) -> void:
	if not _hand_rest_point.has(side) or not _upper_rest_pose.has(side):
		return
	var upper := _bone_index("upper_arm." + side)
	_rig.set_bone_pose(upper, _upper_rest_pose[side])
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var shoulder_world: Vector3 = _rig.to_global(shoulder)
	var rest_point: Vector3 = _hand_rest_point[side]
	var rest_world: Vector3 = _rig.to_global(rest_point)
	var arm_length := rest_point.distance_to(shoulder)
	if arm_length <= 0.0:
		return
	# Aim the wrist at the top of the keyboard, not at a fixed lift. This keeps
	# the hands exactly at the PC height even when the desk or laptop changes.
	_refresh_typing_geometry()
	var target_y := _desk.to_global(Vector3(0, _desk_top_local_y, 0)).y + 0.035
	if not is_nan(_keys_top_world_y):
		target_y = _keys_top_world_y + 0.015
	var bob := 0.005 * sin(_elapsed * (21.0 if side == "L" else 19.0))
	var vertical := clampf(target_y + bob - shoulder_world.y, -arm_length * 0.98, arm_length * 0.98)
	var dir_y := vertical / arm_length
	var horizontal := rest_world - shoulder_world
	horizontal.y = 0.0
	horizontal += _forward * TYPING_HAND_FORWARD
	if horizontal.is_zero_approx():
		horizontal = _forward
	var horizontal_scale := sqrt(maxf(0.0, 1.0 - dir_y * dir_y))
	var desired_world := shoulder_world + horizontal.normalized() * horizontal_scale * arm_length + Vector3.UP * vertical
	var target := _rig.to_local(desired_world)
	var current: Vector3 = rest_point - shoulder
	var desired := target - shoulder
	if current.is_zero_approx() or desired.is_zero_approx():
		return
	var swing := Quaternion(current.normalized(), desired.normalized())
	var pose := _rig.get_bone_global_pose(upper)
	pose.basis = Basis(swing) * pose.basis
	_rig.set_bone_global_pose(upper, pose)


func _place_feet() -> void:
	var center := _chair_root + _forward * 0.38
	var left := global_basis.x.normalized()
	for side: String in ["L", "R"]:
		var foot := _bone_index("foot." + side)
		var height := _rig.get_bone_global_rest(foot).origin.y
		var target := center + left * (0.15 if side == "L" else -0.15) + Vector3.UP * height
		_reach_limb("thigh." + side, "shin." + side, "foot." + side, target, Vector3.BACK)
		var pose := _rig.get_bone_global_pose(foot)
		pose.basis = _rig.get_bone_global_rest(foot).basis
		_rig.set_bone_global_pose(foot, pose)


func _reach_limb(first: String, second: String, end: String, target: Vector3,
		preferred_bend: Vector3, max_extension := 0.995) -> void:
	var upper := _bone_index(first)
	var lower := _bone_index(second)
	var hand := _bone_index(end)
	var shoulder := _rig.get_bone_global_pose(upper).origin
	var elbow := _rig.get_bone_global_pose(lower).origin
	var wrist := _rig.get_bone_global_pose(hand).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var desired := _rig.to_local(target) - shoulder
	if desired.is_zero_approx():
		return
	var direction := desired.normalized()
	# A fully locked limb reads as a stretched, creased sleeve. Keep a small
	# reserve so the elbow or knee still bends when the target is far away.
	var reach := (a + b) * max_extension
	var distance := clampf(desired.length(), absf(a - b) + 0.001, reach)
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var bend := preferred_bend.slide(direction)
	if bend.length_squared() < 0.0001:
		bend = direction.cross(Vector3.RIGHT)
		if bend.length_squared() < 0.0001:
			bend = direction.cross(Vector3.UP)
	bend = bend.normalized()
	var elbow_at := shoulder + direction * along + bend * sqrt(maxf(0.0, a * a - along * along))
	_rotate_bone_to(upper, elbow - shoulder, elbow_at - shoulder)
	_rotate_bone_to(lower, _rig.get_bone_global_pose(hand).origin - _rig.get_bone_global_pose(lower).origin,
		shoulder + direction * distance - elbow_at)


func _rotate_bone_to(index: int, before: Vector3, after: Vector3) -> void:
	var pose := _rig.get_bone_global_pose(index)
	pose.basis = Basis(Quaternion(before.normalized(), after.normalized())) * pose.basis
	_rig.set_bone_global_pose(index, pose)


func _play(clip: StringName, loop: bool) -> void:
	_pose_clip = clip
	_animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_animation.play(clip, 0.08)
	_animation.advance(0.0)
