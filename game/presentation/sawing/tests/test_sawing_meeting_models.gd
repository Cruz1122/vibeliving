extends SceneTree
## Headless tests for R3's models in the 3D meeting of "El Aserrador" (#180): they are
## injected (set_model_library), every missing id falls back to primitives, each room
## seats its cast on R3's furniture with the "Sentarse" pose, and the gestures and #173
## reactions move the real skeleton without anyone going through the table.
## Run: godot --headless --path . -s res://game/presentation/sawing/tests/test_sawing_meeting_models.gd

const BACKDROP_PATH := "res://game/presentation/sawing/sawing_meeting_backdrop.tscn"
const BACKDROP_SCRIPT := "res://game/presentation/sawing/scripts/sawing_meeting_backdrop.gd"
const PLAYGROUND_PATH := "res://game/presentation/sawing/sawing_playground.tscn"
const Playground = preload("res://game/presentation/sawing/scripts/sawing_playground.gd")
const Backdrop = preload("res://game/presentation/sawing/scripts/sawing_meeting_backdrop.gd")
const NAMES := ["Accionista A", "Accionista B"]
const HANDS: Array[StringName] = [&"hand.L", &"hand.R", &"forearm.L", &"forearm.R"]

var _failures: int = 0
var _models: Dictionary = {}


func _initialize() -> void:
	_models = Playground.load_stand_in_models()
	await _test_injection()
	await _test_fallback_without_models()
	await _test_room_cast(&"project_meeting", Backdrop.PROJECT_CAST)
	await _test_room_cast(&"daily", Backdrop.DAILY_CAST)
	await _test_props()
	await _test_speaker_gestures_with_bones()
	await _test_reactions_on_bones()
	await _test_no_broken_poses()
	await _test_reduce_motion_bones()
	await _test_deterministic()
	await _test_playground_injects()
	if _failures == 0:
		print("test_sawing_meeting_models: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_injection() -> void:
	_check(_models.size() == Backdrop.MODEL_IDS.size(), "the playground loads every stand-in model (%d/%d)" % [_models.size(), Backdrop.MODEL_IDS.size()])
	var src: String = FileAccess.get_file_as_string(BACKDROP_SCRIPT)
	_check(not src.contains("res://game/presentation/_models") and not src.contains("res://game/world"), "the backdrop never loads models by itself: they are injected")
	var backdrop: Control = await _spawn({})
	_check(backdrop.get_model_ids().is_empty(), "no models until they are injected")
	backdrop.set_model_library(_models)
	_check(backdrop.get_model_ids().size() == _models.size(), "set_model_library keeps every PackedScene")
	_check(backdrop.get_figure_skeleton(0) != null, "injecting rebuilds the room with the models")
	backdrop.set_model_library({&"exec_m1": "not a scene", &"office_chair": null})
	_check(backdrop.get_model_ids().is_empty() and backdrop.get_figure_skeleton(0) == null, "values that are not a PackedScene are ignored (primitives)")
	backdrop.get_parent().free()


func _test_fallback_without_models() -> void:
	var empty: Control = await _spawn({})
	var room: Node3D = empty.get_room()
	_check(room.find_child("BoardTable", true, false) is MeshInstance3D, "no models: the primitive boardroom table")
	var all_primitive: bool = true
	for i in empty.get_figure_count():
		all_primitive = all_primitive and empty.get_figure_skeleton(i) == null and empty.get_figure_model_id(i) == &""
	_check(all_primitive and empty.get_figure_count() == 5, "no models: five primitive figures as before")
	empty.get_parent().free()
	# A character missing from the library: that seat uses the primitive figure.
	var partial_lib: Dictionary = _models.duplicate()
	partial_lib.erase(&"exec_f1")
	var partial: Control = await _spawn(partial_lib)
	_check(partial.get_figure_skeleton(0) == null and partial.get_figure_skeleton(1) != null, "a missing character falls back to a primitive figure, the rest are models")
	partial.get_parent().free()
	# No table: the old primitive room, even with the characters.
	var no_table: Dictionary = _models.duplicate()
	no_table.erase(&"oval_conference_table")
	var old: Control = await _spawn(no_table)
	_check(old.get_room().find_child("BoardTable", true, false) is MeshInstance3D and old.get_figure_skeleton(0) == null, "without the table model the room keeps the primitive layout")
	old.get_parent().free()
	# No chair: the models still sit, on a primitive chair.
	var no_chair: Dictionary = _models.duplicate()
	no_chair.erase(&"office_chair")
	var chairless: Control = await _spawn(no_chair)
	_check(chairless.get_figure_skeleton(0) != null and chairless.get_figure_root(0).get_node_or_null("Chair") == null, "without the chair model the people sit on a primitive chair")
	chairless.get_parent().free()


func _test_room_cast(room_context: StringName, cast: Array[StringName]) -> void:
	var backdrop: Control = await _spawn(_models, room_context)
	var ids: Array[StringName] = []
	var seated: bool = true
	var chairs: bool = true
	for i in backdrop.get_figure_count():
		ids.append(backdrop.get_figure_model_id(i))
		var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
		var anim: AnimationPlayer = backdrop.get_figure_root(i).find_child("AnimationPlayer", true, false)
		seated = seated and skeleton != null and anim != null and anim.assigned_animation == "Sentarse" and not anim.is_playing() and anim.current_animation_position >= 0.6 and anim.current_animation_position <= 1.2
		chairs = chairs and backdrop.get_figure_root(i).get_node_or_null("Chair") != null
	_check(ids == cast, "%s: the cast is %s" % [room_context, str(ids)])
	_check(seated, "%s: everyone holds the seated frames (18-36) of Sentarse" % room_context)
	_check(chairs, "%s: everyone has an office_chair" % room_context)
	var names: PackedStringArray = backdrop.get_figure_names()
	_check(names[0] == NAMES[0] and names[1] == NAMES[1], "%s: the interlocutors take the first seats" % room_context)
	backdrop.get_parent().free()


func _test_props() -> void:
	var board: Control = await _spawn(_models)
	var room: Node3D = board.get_room()
	var monitor: Node3D = room.find_child("TableMonitor", true, false)
	var table: Node = room.find_child("BoardTable", true, false)
	_check(table != null and not table is MeshInstance3D and table.find_child("Tablero*", true, false) != null, "project: R3's oval conference table")
	_check(monitor != null and monitor.scale.is_equal_approx(Vector3.ONE * 0.1) and room.find_child("MonitorChart", true, false) != null, "project: a monitor at x0.1 with the chart on the table")
	var laptops: Array[Node] = room.find_children("Laptop*", "", true, false)
	var scaled: bool = not laptops.is_empty()
	for laptop in laptops:
		scaled = scaled and (laptop as Node3D).scale.is_equal_approx(Vector3.ONE * 0.1)
	_check(scaled, "project: laptops at x0.1 (%d)" % laptops.size())
	_check(room.find_child("ChartScreen", true, false) == null and room.find_child("WallMonitor", true, false) != null and room.find_child("WallChart", true, false) != null, "project: the primitive wall screen is gone, the chart is on R3's monitor on the TV stand")
	_check(room.find_child("Building", true, false) != null and room.find_child("TwoTierTvStand", true, false) != null, "project: inside R3's building, with R3's TV stand")
	_check_only_r3_meshes(room, "project")
	board.set_context(&"daily")
	room = board.get_room()
	_check(room.find_children("ComputerDesk*", "", true, false).size() == 2, "daily: two of R3's computer desks pushed together")
	laptops = room.find_children("Laptop*", "", true, false)
	scaled = laptops.size() == board.get_figure_count()
	for laptop in laptops:
		scaled = scaled and (laptop as Node3D).scale.is_equal_approx(Vector3.ONE * 0.1)
	_check(scaled, "daily: one laptop at x0.1 per employee")
	for id in ["SmallPlant", "TallPlant", "DeskLamp", "CoffeeTable"]:
		_check(room.find_child(id, true, false) != null, "daily: R3's %s" % id)
	_check(room.find_child("Whiteboard", true, false) == null, "daily: the primitive whiteboard is gone")
	for id in ["Building", "Pouf", "Snacks", "RobotWorkflowPoster", "SawyersPoster", "RestartEngineerPoster"]:
		_check(room.find_child(id, true, false) != null, "daily: R3's %s" % id)
	_check(room.find_child("SaltmanVsHuskPoster", true, false) == null, "daily: no poster that parodies real people")
	var house: Node = room.find_child("Building", true, false)
	_check(house != null and house.get_meta(&"r3_model", &"") == &"two_story_house", "daily: inside R3's two-story house (the Startup's building in the GDD)")
	_check_only_r3_meshes(room, "daily")
	board.get_parent().free()


func _test_speaker_gestures_with_bones() -> void:
	for room_context in [&"project_meeting", &"daily"]:
		var backdrop: Control = await _spawn(_models, room_context)
		backdrop.set_active_speaker(NAMES[1])
		backdrop.advance(1.0)
		var ranges: Array = []
		var head_start: Quaternion = _bone_rotation(backdrop, 1, &"head")
		var head_far: float = 0.0
		for i in backdrop.get_figure_count():
			ranges.append([INF, -INF])
		for step in 40:
			backdrop.advance(0.05)
			for i in backdrop.get_figure_count():
				var arm: float = _bone_angle(backdrop, i, &"upper_arm.R") + _bone_angle(backdrop, i, &"forearm.R")
				ranges[i] = [minf(ranges[i][0], arm), maxf(ranges[i][1], arm)]
			head_far = maxf(head_far, _quat_diff(head_start, _bone_rotation(backdrop, 1, &"head")))
		var speaker: float = ranges[1][1] - ranges[1][0]
		var others: float = 0.0
		for i in ranges.size():
			if i != 1:
				others = maxf(others, ranges[i][1] - ranges[i][0])
		_check(speaker > 0.3 and others < speaker * 0.35, "%s: the speaker's arm bones gesture (%.2f rad), the others barely (%.2f)" % [room_context, speaker, others])
		_check(head_far > 0.05, "%s: the speaker's head bone moves while talking (%.2f rad)" % [room_context, head_far])
		backdrop.get_parent().free()


func _test_reactions_on_bones() -> void:
	var silence: Control = await _reacting(&"awkward_silence")
	var a: Array = _bone_snapshot(silence)
	silence.advance(0.37)
	_check(_snapshot_diff(a, _bone_snapshot(silence)) < 0.004, "awkward silence: every bone stays still")
	silence.get_parent().free()

	var looks: Control = await _reacting(&"looks")
	var turned: int = 0
	for i in looks.get_figure_count():
		if absf(_head_yaw(looks, i)) > 0.25:
			turned += 1
	_check(turned == looks.get_figure_count(), "looks: every head bone turns toward a neighbour (%d)" % turned)
	looks.get_parent().free()

	var question: Control = await _reacting(&"question")
	var leaning: Array = []
	for i in question.get_figure_count():
		if _chest_tilt(question, i) > 0.25:
			leaning.append(i)
	_check(leaning == [1], "question: only the last speaker leans spine and chest forward (%s)" % str(leaning))
	question.get_parent().free()

	var indifferent: Control = await _reacting(&"indifferent")
	var i_a: Array = _bone_snapshot(indifferent)
	indifferent.advance(0.37)
	var calm: bool = true
	for i in indifferent.get_figure_count():
		calm = calm and _chest_tilt(indifferent, i) < 0.12
	_check(calm and _snapshot_diff(i_a, _bone_snapshot(indifferent)) > 0.004, "indifferent: they keep breathing, upright, as if nothing")
	indifferent.get_parent().free()

	var nod: Control = await _reacting(&"nod")
	var pitches: Array = []
	for step in 12:
		nod.advance(0.05)
		pitches.append(_head_pitch(nod, 2))
	_check(pitches.max() - pitches.min() > 0.12, "nod: the head bone nods (range %.2f)" % (pitches.max() - pitches.min()))
	nod.get_parent().free()


## Nobody goes through the table nor floats over the chair, in any pose.
func _test_no_broken_poses() -> void:
	for room_context in [&"project_meeting", &"daily"]:
		var backdrop: Control = await _spawn(_models, room_context)
		var faces: PackedVector3Array = _table_faces(backdrop)
		var top: float = backdrop.get_table_box().end.y
		var bottom: float = backdrop.get_table_box().position.y
		_check(faces.size() > 0 and top > 0.7 and top < 0.8, "%s: table top at %.2f m" % [room_context, top])
		var worst: Array = []
		var seat_ok: bool = true
		var feet_ok: bool = true
		var steps: Array = [[&"", ""], [&"", NAMES[0]], [&"", NAMES[1]], [&"question", "Tú"], [&"looks", "Tú"], [&"nod", "Tú"], [&"indifferent", "Tú"], [&"awkward_silence", "Tú"]]
		for step in steps:
			backdrop.set_active_speaker(step[1])
			if step[0] != &"":
				backdrop.play_reaction(step[0])
			for frame in 30:
				backdrop.advance(0.07)
				for i in backdrop.get_figure_count():
					for bone in HANDS:
						var p: Vector3 = _bone_point(backdrop, i, bone)
						if _over_table(faces, p) and p.y < top + 0.01 and p.y > bottom - 0.06:
							worst.append("%s %d %s %.2f" % [step[0], i, bone, p.y])
					var pelvis: float = _bone_point(backdrop, i, &"pelvis").y
					seat_ok = seat_ok and pelvis > Backdrop.CHAIR_SEAT_TOP and pelvis < Backdrop.CHAIR_SEAT_TOP + 0.12
					for foot in [&"foot.L", &"foot.R"]:
						var y: float = _bone_point(backdrop, i, foot).y
						feet_ok = feet_ok and y > 0.03 and y < 0.2
		_check(worst.is_empty(), "%s: no hand nor forearm goes through the table top %s" % [room_context, str(worst.slice(0, 3))])
		_check(seat_ok, "%s: every pelvis rests just over the chair cushion" % room_context)
		_check(feet_ok, "%s: the feet are on (or just over) the floor" % room_context)
		var knees_ok: bool = true
		for i in backdrop.get_figure_count():
			for shin in [&"shin.L", &"shin.R"]:
				var knee: Vector3 = _bone_point(backdrop, i, shin)
				knees_ok = knees_ok and (not _over_table(faces, knee) or knee.y < bottom - 0.05)
		_check(knees_ok, "%s: the knees fit under the table" % room_context)
		backdrop.get_parent().free()


func _test_reduce_motion_bones() -> void:
	var backdrop: Control = await _spawn(_models)
	backdrop.reduce_motion = true
	backdrop.set_active_speaker(NAMES[1])
	backdrop.advance(3.0)
	var a: Array = _bone_snapshot(backdrop)
	backdrop.advance(0.37)
	_check(_snapshot_diff(a, _bone_snapshot(backdrop)) < 0.004, "reduce_motion: no breathing nor gestures on the bones")
	backdrop.set_active_speaker("Tú")
	backdrop.play_reaction(&"question")
	var steps: Array = []
	for i in 15:
		backdrop.advance(0.1)
		steps.append(_chest_tilt(backdrop, 1))
	var biggest: float = 0.0
	for i in range(1, steps.size()):
		biggest = maxf(biggest, absf(steps[i] - steps[i - 1]))
	_check(steps.back() > 0.25 and biggest < 0.12, "reduce_motion: the question still leans, slowly (%.2f, step %.3f)" % [steps.back(), biggest])
	backdrop.get_parent().free()


func _test_deterministic() -> void:
	var runs: Array = []
	for run in 2:
		var backdrop: Control = await _spawn(_models, &"daily")
		for step in 20:
			backdrop.set_active_speaker(NAMES[step / 10])
			if step == 15:
				backdrop.play_reaction(&"looks")
			backdrop.advance(0.1)
		runs.append(_bone_snapshot(backdrop))
		backdrop.get_parent().free()
	_check(_snapshot_diff(runs[0], runs[1]) < 1e-5, "the same steps give the same bone poses (diff %f)" % _snapshot_diff(runs[0], runs[1]))


func _test_playground_injects() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(1)
	var backdrop: Control = playground.get_node("%MeetingBackdrop")
	_check(backdrop.get_model_ids().size() == Backdrop.MODEL_IDS.size() and backdrop.get_figure_skeleton(0) != null, "the playground injects the stand-in models")
	playground.free()


# --- helpers ---------------------------------------------------------------------

## Diego (2/12): with the full library the whole room is R3's models. The only meshes
## of this view are the chart bars drawn on a modelled screen's glass.
func _check_only_r3_meshes(room: Node3D, label: String) -> void:
	var stray: PackedStringArray = []
	var meshes: Array[Node] = room.find_children("*", "MeshInstance3D", true, false)
	for mesh in meshes:
		var node: Node = mesh
		var ok: bool = false
		while node != null and node != room:
			if node.has_meta(&"r3_model") or node.has_meta(&"screen_content"):
				ok = true
				break
			node = node.get_parent()
		if not ok:
			stray.append(String(room.get_path_to(mesh)))
	_check(not meshes.is_empty() and stray.is_empty(), "%s: every mesh is part of an R3 model (primitives: %s)" % [label, ", ".join(stray.slice(0, 6))])


func _spawn(models: Dictionary, room_context: StringName = &"project_meeting") -> Control:
	var host := Control.new()
	host.size = Vector2(1920, 1080)
	root.add_child(host)
	var backdrop: Control = (load(BACKDROP_PATH) as PackedScene).instantiate()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(backdrop)
	backdrop.set_process(false)
	await _frames(1)
	backdrop.set_model_library(models)
	backdrop.set_context(room_context)
	backdrop.set_interlocutors(PackedStringArray(NAMES))
	return backdrop


## Figure 1 spoke last, then [param reaction] plays.
func _reacting(reaction: StringName) -> Control:
	var backdrop: Control = await _spawn(_models)
	backdrop.set_active_speaker(NAMES[1])
	backdrop.advance(0.5)
	backdrop.set_active_speaker("Tú")
	backdrop.play_reaction(reaction)
	backdrop.advance(1.0)
	return backdrop


func _bone_point(backdrop: Control, i: int, bone: StringName) -> Vector3:
	var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))
	return backdrop.get_room().to_local(skeleton.global_transform * pose.origin)


func _bone_basis(backdrop: Control, i: int, bone: StringName) -> Basis:
	var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
	return (skeleton.global_basis * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis).orthonormalized()


func _bone_rotation(backdrop: Control, i: int, bone: StringName) -> Quaternion:
	var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
	return skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))


## Angle between two rotations, stable near zero (angle_to uses acos, which is
## only precise to ~1e-3 rad there).
func _quat_diff(a: Quaternion, b: Quaternion) -> float:
	var q: Quaternion = a.inverse() * b
	return 2.0 * asin(minf(1.0, Vector3(q.x, q.y, q.z).length()))


## Angle of bone [param bone]'s local rotation (radians), to measure motion.
func _bone_angle(backdrop: Control, i: int, bone: StringName) -> float:
	var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
	return skeleton.get_bone_pose_rotation(skeleton.find_bone(bone)).get_angle()


## How far the chest leans forward from upright, in the seat's frame.
func _chest_tilt(backdrop: Control, i: int) -> float:
	var seat: Basis = backdrop.get_figure_root(i).global_basis
	var up: Vector3 = seat.inverse() * _bone_basis(backdrop, i, &"chest").y
	return atan2(-up.z, up.y)   # the seat faces -Z


## Head yaw relative to the seat (+ left).
func _head_yaw(backdrop: Control, i: int) -> float:
	var seat: Basis = backdrop.get_figure_root(i).global_basis
	var fwd: Vector3 = seat.inverse() * _bone_basis(backdrop, i, &"head").z   # the model looks along +Z
	return atan2(-fwd.x, -fwd.z)


## Head pitch relative to the seat (+ down).
func _head_pitch(backdrop: Control, i: int) -> float:
	var seat: Basis = backdrop.get_figure_root(i).global_basis
	var fwd: Vector3 = seat.inverse() * _bone_basis(backdrop, i, &"head").z
	return -asin(clampf(fwd.y, -1.0, 1.0))


func _bone_snapshot(backdrop: Control) -> Array:
	var out: Array = []
	for i in backdrop.get_figure_count():
		var skeleton: Skeleton3D = backdrop.get_figure_skeleton(i)
		for b in skeleton.get_bone_count():
			out.append(skeleton.get_bone_pose_rotation(b))
	return out


func _snapshot_diff(a: Array, b: Array) -> float:
	var worst: float = 0.0
	for i in a.size():
		worst = maxf(worst, _quat_diff(a[i], b[i]))
	return worst


## Room-space triangles of the table tops (R3's "Tablero" meshes).
func _table_faces(backdrop: Control) -> PackedVector3Array:
	var out := PackedVector3Array()
	var room: Node3D = backdrop.get_room()
	var tables: Array[Node] = room.find_children("BoardTable", "", true, false) + room.find_children("DailyTable", "", true, false)
	for node in tables[0].find_children("Tablero*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		var xf: Transform3D = room.global_transform.affine_inverse() * mi.global_transform
		for v in mi.mesh.get_faces():
			out.append(xf * v)
	return out


## True when [param p] is above or below the table top (its xz inside a top triangle).
func _over_table(faces: PackedVector3Array, p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for i in range(0, faces.size(), 3):
		if Geometry2D.point_is_inside_triangle(q, Vector2(faces[i].x, faces[i].z), Vector2(faces[i + 1].x, faces[i + 1].z), Vector2(faces[i + 2].x, faces[i + 2].z)):
			return true
	return false


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
