extends SceneTree
## Headless tests for the 3D meeting backdrop of "El Aserrador" (#180): the low-poly
## stand-in for R3's room and R1's characters (#173) that the playground puts
## behind the minigame.
## Run: godot --headless --path . -s res://game/presentation/sawing/tests/test_sawing_meeting_backdrop.gd

const BACKDROP_PATH := "res://game/presentation/sawing/sawing_meeting_backdrop.tscn"
const GAME_PATH := "res://game/presentation/sawing/sawing_minigame.tscn"
const PLAYGROUND_PATH := "res://game/presentation/sawing/sawing_playground.tscn"
const NAMES := ["Accionista A", "Accionista B"]
const LINES: Array[Dictionary] = [
	{"speaker": "Accionista A", "text": "Todo se guarda en la", "word": "nube"},
	{"speaker": "Accionista B", "text": "Y luego hacemos un", "word": "deploy"},
	{"speaker": "Accionista A", "text": "Todo con nuestra", "word": "API"},
]

var _failures: int = 0


func _initialize() -> void:
	await _test_scene_is_3d_low_poly()
	await _test_two_variants()
	await _test_figures_follow_interlocutors()
	await _test_speaker_gestures_more()
	await _test_reactions_change_pose()
	await _test_reaction_ends()
	await _test_camera_drift()
	await _test_reduce_motion()
	await _test_speaker_matches_minigame()
	await _test_playground_backdrop()
	if _failures == 0:
		print("test_sawing_meeting_backdrop: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_scene_is_3d_low_poly() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(2)
	_check(backdrop is SubViewportContainer and backdrop.stretch, "one SubViewportContainer that stretches its viewport")
	var viewports: Array[Node] = backdrop.find_children("*", "SubViewport", true, false)
	_check(viewports.size() == 1, "a single SubViewport renders the room")
	var viewport: SubViewport = viewports[0]
	_check(viewport.own_world_3d and viewport.get_camera_3d() != null and viewport.get_camera_3d() == backdrop.get_camera(), "the room has its own 3D world and a current camera")
	_check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the backdrop never takes the mouse")
	_check(backdrop.get_global_rect().size.is_equal_approx(Vector2(1920, 1080)), "the backdrop fills its parent")
	var meshes: Array[Node] = backdrop.get_room().find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() > 120, "the room is built from many primitives, not a flat color (%d meshes)" % meshes.size())
	var lights: Array[Node] = backdrop.get_room().find_children("*", "OmniLight3D", true, false)
	_check(lights.size() >= 2 and lights.size() <= 6, "warm lights, few enough for the compatibility renderer (%d)" % lights.size())
	_check(backdrop.get_room().find_children("*", "WorldEnvironment", true, false).size() == 1, "fog and glow like the title room")
	# Particles are only for the title screen (team, 2/12): none in any room.
	for room_context in [&"project_meeting", &"daily"]:
		backdrop.set_context(room_context)
		backdrop.set_interlocutors(PackedStringArray(NAMES))
		_check(_particle_count(backdrop) == 0, "%s: no particles (no dust, no steam)" % room_context)
	host.free()
	for host_size in [Vector2(2520, 1080), Vector2(1920, 1200)]:
		var other: Control = _host(host_size)
		var wide: Control = _spawn(other)
		await _frames(2)
		var vp: SubViewport = wide.get_node("Viewport")
		_check(wide.get_global_rect().size.is_equal_approx(host_size) and (Vector2(vp.size) - host_size * wide.get_pixel_scale()).length() <= 2.0, "fills a %dx%d screen, drawn at the real size of the window" % [host_size.x, host_size.y])
		other.free()


func _test_two_variants() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(1)
	_check(backdrop.get_context() == &"project_meeting", "starts as a project meeting")
	var room: Node3D = backdrop.get_room()
	_check(room.find_child("BoardTable", true, false) != null and room.find_child("ChartScreen", true, false) != null, "project meeting: long table and a screen with a chart")
	_check(room.find_children("Tie", "", true, false).size() >= 4, "project meeting: suited shareholders (ties)")
	_check(room.find_child("Laptop*", true, false) == null and room.find_child("Whiteboard", true, false) == null, "project meeting has no laptops nor whiteboard")
	var project_count: int = backdrop.get_figure_count()
	var table_project: float = (room.find_child("BoardTable", true, false) as MeshInstance3D).get_aabb().size.z
	backdrop.set_context(&"daily")
	await _frames(1)
	room = backdrop.get_room()
	_check(backdrop.get_context() == &"daily", "switches to the daily")
	_check(room.find_child("BoardTable", true, false) == null and room.find_child("ChartScreen", true, false) == null, "the boardroom is gone")
	_check(room.find_child("DailyTable", true, false) != null and room.find_child("Whiteboard", true, false) != null, "daily: small table and a whiteboard")
	_check(room.find_children("Laptop*", "", true, false).size() >= backdrop.get_figure_count() and room.find_children("Mug*", "", true, false).size() >= 3, "daily: employees with laptops and mugs")
	_check(room.find_children("Tie", "", true, false).is_empty(), "daily: no suits")
	var table_daily: float = (room.find_child("DailyTable", true, false) as MeshInstance3D).get_aabb().size.z
	_check(table_daily < table_project * 0.5, "daily table is small, boardroom table is long (%.1f vs %.1f m)" % [table_daily, table_project])
	_check(project_count != backdrop.get_figure_count() or project_count >= 4, "both rooms are full of people")
	var env_daily: Environment = (room.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	backdrop.set_context(&"project_meeting")
	await _frames(1)
	var env_project: Environment = (backdrop.get_room().find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_check(env_daily.ambient_light_color != env_project.ambient_light_color, "each room has its own light")
	backdrop.set_context(&"unknown")
	_check(backdrop.get_context() == &"project_meeting", "an unknown context falls back to project_meeting")
	host.free()


func _test_figures_follow_interlocutors() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(1)
	backdrop.set_interlocutors(PackedStringArray(NAMES))
	var names: PackedStringArray = backdrop.get_figure_names()
	_check(names[0] == NAMES[0] and names[1] == NAMES[1], "the interlocutors take the best seats in order (%s)" % str(names))
	_check(backdrop.find_figure(NAMES[1]) == 1 and backdrop.find_figure("Nadie") == -1, "find_figure by name")
	_check(names.size() == backdrop.get_figure_count() and names.size() >= 4 and names[2] == "", "the empty seats get silent extras")
	backdrop.set_context(&"daily")
	_check(backdrop.get_figure_names()[0] == NAMES[0], "the names stay when the room changes")
	host.free()


func _test_speaker_gestures_more() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(1)
	backdrop.set_interlocutors(PackedStringArray(NAMES))
	backdrop.set_active_speaker(NAMES[1])
	_check(backdrop.get_speaking_figure() == NAMES[1], "the speaking figure is the active speaker")
	backdrop.advance(1.0)
	var ranges: Array = _arm_ranges(backdrop, 2.0)
	_check(ranges[1] > 0.3, "the speaker gestures with the arms (range %.2f rad)" % ranges[1])
	var others_max: float = 0.0
	for i in ranges.size():
		if i != 1:
			others_max = maxf(others_max, ranges[i])
	_check(others_max < ranges[1] * 0.35, "the others barely move their arms (%.2f vs %.2f)" % [others_max, ranges[1]])
	var listener: Dictionary = backdrop.get_figure_pose(0)
	_check(absf(listener["head_yaw"]) > 0.05, "listeners turn their heads toward the speaker")
	backdrop.set_active_speaker("")
	_check(backdrop.get_speaking_figure() == "", "nobody speaks when the speaker is empty")
	backdrop.set_active_speaker("Tú")
	_check(backdrop.get_speaking_figure() == "", "the player is the camera, not a figure")
	host.free()


func _test_reactions_change_pose() -> void:
	# Idle reference: the room breathes and the heads wander.
	var idle: Control = await _reacting(&"")
	var idle_a: Array = _poses(idle)
	idle.advance(0.37)
	var idle_b: Array = _poses(idle)
	_check(_max_diff(idle_a, idle_b) > 0.005, "idle figures keep moving (breath, heads)")
	idle.get_parent().free()

	var silence: Control = await _reacting(&"awkward_silence")
	var s_a: Array = _poses(silence)
	silence.advance(0.37)
	var s_b: Array = _poses(silence)
	_check(silence.get_reaction() == &"awkward_silence", "awkward_silence is playing")
	_check(_max_diff(s_a, s_b) < 0.004, "awkward silence: everyone freezes (diff %.4f)" % _max_diff(s_a, s_b))
	silence.get_parent().free()

	var looks: Control = await _reacting(&"looks")
	var turned: int = 0
	var signs: Dictionary = {}
	for pose in _poses(looks):
		if absf(pose["head_yaw"]) > 0.3:
			turned += 1
			signs[signf(pose["head_yaw"])] = true
	_check(turned == looks.get_figure_count() and signs.size() == 2, "looks: every head turns to a neighbour, both ways (%d turned)" % turned)
	looks.get_parent().free()

	var question: Control = await _reacting(&"question")
	var leaning: Array = []
	for i in question.get_figure_count():
		if question.get_figure_pose(i)["lean"] > 0.25:
			leaning.append(i)
	_check(leaning == [1], "question: only the last speaker leans forward (%s)" % str(leaning))
	question.get_parent().free()

	var indifferent: Control = await _reacting(&"indifferent")
	var i_a: Array = _poses(indifferent)
	indifferent.advance(0.37)
	var i_b: Array = _poses(indifferent)
	var calm: bool = true
	for pose in i_b:
		calm = calm and pose["lean"] < 0.15 and absf(pose["head_yaw"]) < 0.6
	_check(calm and _max_diff(i_a, i_b) > 0.005, "indifferent: they carry on as if nothing happened")
	indifferent.get_parent().free()

	var nod: Control = await _reacting(&"nod")
	var pitches: Array = []
	for i in 12:
		nod.advance(0.05)
		pitches.append(nod.get_figure_pose(2)["head_pitch"])
	_check(pitches.max() - pitches.min() > 0.15, "nod (hit): the heads nod (range %.2f)" % (pitches.max() - pitches.min()))
	nod.get_parent().free()


func _test_reaction_ends() -> void:
	var backdrop: Control = await _reacting(&"looks")
	backdrop.advance(backdrop.reaction_seconds)
	_check(backdrop.get_reaction() == &"", "a reaction lasts reaction_seconds and then the room goes back to idle")
	backdrop.play_reaction(&"bogus")
	_check(backdrop.get_reaction() == &"", "unknown reactions are ignored")
	backdrop.get_parent().free()


func _test_camera_drift() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(1)
	var camera: Camera3D = backdrop.get_camera()
	var start: Transform3D = camera.transform
	var far: float = 0.0
	for i in 40:
		backdrop.advance(0.5)
		far = maxf(far, camera.transform.origin.distance_to(start.origin))
	_check(far > 0.01 and far < 0.2, "the camera drifts softly while seated (%.3f m)" % far)
	host.free()


func _test_reduce_motion() -> void:
	var backdrop: Control = await _reacting(&"")
	backdrop.reduce_motion = true
	backdrop.set_active_speaker(NAMES[1])
	backdrop.advance(3.0)
	var camera: Camera3D = backdrop.get_camera()
	var cam_a: Transform3D = camera.transform
	var a: Array = _poses(backdrop)
	backdrop.advance(0.37)
	var b: Array = _poses(backdrop)
	_check(camera.transform.is_equal_approx(cam_a), "reduce_motion: the camera stays still")
	_check(_max_diff(a, b) < 0.004, "reduce_motion: no breathing nor gestures, even for the speaker (diff %.4f)" % _max_diff(a, b))
	_check(backdrop.get_speaking_figure() == NAMES[1] and absf(backdrop.get_figure_pose(1)["head_yaw"]) > 0.05, "reduce_motion: the speaker still faces the player")
	backdrop.play_reaction(&"question")
	var steps: Array = []
	for i in 15:
		backdrop.advance(0.1)
		steps.append(backdrop.get_figure_pose(1)["lean"])
	var biggest: float = 0.0
	for i in range(1, steps.size()):
		biggest = maxf(biggest, absf(steps[i] - steps[i - 1]))
	_check(steps.back() > 0.25 and biggest < 0.12, "reduce_motion: the question still leans, slowly (last %.2f, step %.3f)" % [steps.back(), biggest])
	backdrop.play_reaction(&"nod")
	var pitches: Array = []
	for i in 15:
		backdrop.advance(0.1)
		pitches.append(backdrop.get_figure_pose(2)["head_pitch"])
	_check(pitches.back() > 0.05 and absf(pitches[14] - pitches[13]) < 0.01, "reduce_motion: a nod is a still bow")
	backdrop.reduce_motion = false
	backdrop.get_parent().free()


## The speaking figure is the one the interlocutor chips highlight.
func _test_speaker_matches_minigame() -> void:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	var game: Control = (load(GAME_PATH) as PackedScene).instantiate()
	game.intro_seconds = 0.5
	game.speak_seconds = 0.5
	game.feedback_seconds = 1.0
	game.reaction_delay_seconds = 0.5
	host.add_child(game)
	game.set_process(false)
	await _frames(1)
	game.start_meeting(&"b1", &"project_meeting", LINES, 3, 4.0)
	var names: PackedStringArray = game.get_interlocutors()
	names.remove_at(names.size() - 1)   # the player is the camera
	backdrop.set_interlocutors(names)
	var ok: bool = true
	var seen: Dictionary = {}
	for step in 40:
		game.advance(0.1)
		if step == 12:
			for ch in "nube":
				game.type_letter(ch)
		backdrop.set_active_speaker(game.get_active_speaker())
		var active: String = game.get_active_speaker()
		var expected: String = active if names.has(active) else ""
		ok = ok and backdrop.get_speaking_figure() == expected
		if expected != "":
			seen[expected] = true
	_check(ok and seen.size() == 2, "the figure that gestures is always the highlighted interlocutor (%s)" % str(seen.keys()))
	host.free()


func _test_playground_backdrop() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await _frames(2)
	var game: Control = playground.get_node("%SawingMinigame")
	var backdrop: Control = playground.get_node_or_null("%MeetingBackdrop")
	_check(backdrop != null and backdrop.scene_file_path == BACKDROP_PATH, "the playground has the 3D meeting backdrop")
	if backdrop == null:
		playground.free()
		return
	_check(backdrop.get_index() < game.get_index() and not game.is_ancestor_of(backdrop), "the backdrop is drawn behind the minigame, not inside it")
	var saw_src: String = FileAccess.get_file_as_string("res://game/presentation/sawing/sawing_minigame.tscn") + FileAccess.get_file_as_string("res://game/presentation/sawing/scripts/sawing_minigame.gd")
	_check(not saw_src.to_lower().contains("backdrop"), "the minigame does not depend on the backdrop")
	var kind: OptionButton = playground.get_node("Controls/List/MeetingType")
	_check(backdrop.get_context() == &"project_meeting" and backdrop.get_figure_names()[0] != "", "project meeting preset shows the boardroom with the speakers")
	kind.select(2)
	kind.item_selected.emit(2)
	_check(backdrop.get_context() == &"daily", "the daily preset switches the room")
	playground.get_node("%Start").pressed.emit()
	game.set_process(false)
	game.advance(game.intro_seconds)
	game.advance(0.1)
	playground.sync_backdrop()
	_check(game.get_active_speaker() != "" and backdrop.get_speaking_figure() == game.get_active_speaker(), "the playground keeps the speaking figure in sync (%s)" % game.get_active_speaker())
	game.advance(game.speak_seconds)
	game.advance(game.get_word_seconds())   # time runs out: a miss
	_check(backdrop.get_reaction() == &"awkward_silence", "each reaction from the #173 stub plays on the figures")
	game.advance(game.feedback_seconds)
	game.advance(game.speak_seconds)
	var target: String = game._lines[game.get_line_index()]["target"]
	for ch in target:
		game.type_letter(ch)
	_check(backdrop.get_reaction() == &"nod", "a hit makes them nod")
	playground.get_node("%Cancel").pressed.emit()
	kind.select(0)
	kind.item_selected.emit(0)
	_check(backdrop.get_context() == &"project_meeting", "back to the boardroom")
	playground.free()


# --- helpers ---------------------------------------------------------------------

## A backdrop with two named figures; figure 1 spoke last, then [param reaction].
func _reacting(reaction: StringName) -> Control:
	var host: Control = _host(Vector2(1920, 1080))
	var backdrop: Control = _spawn(host)
	await _frames(1)
	backdrop.set_interlocutors(PackedStringArray(NAMES))
	backdrop.set_active_speaker(NAMES[1])
	backdrop.advance(0.5)
	backdrop.set_active_speaker("Tú")
	if reaction != &"":
		backdrop.play_reaction(reaction)
	backdrop.advance(1.0)
	return backdrop


func _particle_count(backdrop: Control) -> int:
	var room: Node = backdrop.get_room()
	return room.find_children("*", "CPUParticles3D", true, false).size() + room.find_children("*", "GPUParticles3D", true, false).size()


func _poses(backdrop: Control) -> Array:
	var out: Array = []
	for i in backdrop.get_figure_count():
		out.append(backdrop.get_figure_pose(i))
	return out


func _max_diff(a: Array, b: Array) -> float:
	var worst: float = 0.0
	for i in a.size():
		for key in a[i]:
			worst = maxf(worst, absf(float(a[i][key]) - float(b[i][key])))
	return worst


func _arm_ranges(backdrop: Control, seconds: float) -> Array:
	var lows: Array = []
	var highs: Array = []
	for i in backdrop.get_figure_count():
		lows.append(INF)
		highs.append(-INF)
	var t: float = 0.0
	while t < seconds:
		backdrop.advance(0.05)
		t += 0.05
		for i in backdrop.get_figure_count():
			var arm: float = backdrop.get_figure_pose(i)["arm_r"]
			lows[i] = minf(lows[i], arm)
			highs[i] = maxf(highs[i], arm)
	var out: Array = []
	for i in lows.size():
		out.append(highs[i] - lows[i])
	return out


func _host(host_size: Vector2) -> Control:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	return host


func _spawn(parent: Node) -> Control:
	var backdrop: Control = (load(BACKDROP_PATH) as PackedScene).instantiate()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(backdrop)
	backdrop.set_process(false)   # tests drive the animation with advance()
	return backdrop


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
