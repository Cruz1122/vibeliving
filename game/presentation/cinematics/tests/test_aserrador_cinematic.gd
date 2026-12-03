extends SceneTree
## Headless tests for the tale cinematic, S04 "Que pase el aserrador" (#184).
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_aserrador_cinematic.gd

const SCENE_PATH := "res://game/presentation/cinematics/aserrador_cinematic.tscn"
const INTRO_PATH := "res://game/presentation/cinematics/intro_cinematic.tscn"
const PLAYGROUND_PATH := "res://game/presentation/cinematics/cinematics_playground.tscn"
const StubScript := preload("res://game/presentation/cinematics/scripts/aserrador_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
## 3D set of each subtitle of the tale.
const SETS_IN_ORDER: Array[StringName] = [&"bedroom_night", &"tale_road", &"tale_workshop", &"tale_workshop",
	&"tale_workshop", &"tale_yard", &"tale_yard", &"tale_yard", &"bedroom_morning", &"bedroom_morning"]
## Beats where the protagonist himself is on screen (his room); the others tell the tale.
const PROTAGONIST_BEATS: Array[int] = [0, 8, 9]
## R3's models every set must instance when they are injected.
const MODELS_PER_SET := {
	&"bedroom_night": ["protagonist", "computer_desk", "laptop", "desk_lamp", "floor_lamp"],
	&"tale_road": ["tale_newcomer"],
	&"tale_workshop": ["tale_newcomer", "tale_owner"],
	&"tale_yard": ["tale_newcomer", "tale_worker_1", "tale_worker_2"],
	&"bedroom_morning": ["protagonist", "computer_desk", "office_chair", "laptop", "desk_lamp"],
}
## Words painted in the 3D sets that may appear (generic or the game's own): any
## other painted text would be suspicious of quoting the tale.
const ALLOWED_PAINTED: PackedStringArray = ["TALLER", "Se busca\npersonal", "Ser mi\npropio jefe", "Crews",
	"Reunión con cliente", "9:00", "El Aserrador"]
const REAL_NAMES: PackedStringArray = [
	"nvidia", "openai", "altman", "chatgpt", "google", "gemini", "microsoft", "copilot", "meta", "amazon",
	"apple", "anthropic", "claude", "musk", "tesla", "cursor", "github",
]

var _failures: int = 0
var _models: Dictionary = {}


func _initialize() -> void:
	await process_frame
	_models = ModelLibraryStub.load_all()
	_test_idle_and_invalid()
	await _test_full_play_unlocks_once()
	await _test_plays_only_once()
	await _test_input_is_consumed()
	_test_durations_fit_script()
	await _test_story_beats_and_sets()
	await _test_no_quoted_text_nor_real_names()
	await _test_camera_moves_unless_reduce_motion()
	for host_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		await _test_layout(host_size)
	await _test_playground_plays_the_tale()
	_test_view_never_loads_models()
	_test_intro_is_unchanged()
	await _test_fallback_without_models()
	await _test_every_set_instances_its_models()
	await _test_interface_palette()
	await _test_feet_on_the_ground()
	if _failures == 0:
		print("test_aserrador_cinematic: all checks passed")
	quit(0 if _failures == 0 else 1)


## User's check (2/12): nobody stands or walks below the floor or the dirt
## road. With R3's models, every shot of every set is sampled ten times (the
## walk to the workshop goes from end to end) and the soles of every rigged
## person stay at most 2 cm under the floor-like surface below them.
func _test_feet_on_the_ground() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var stage: Node3D = tale.get_node("%StageWorld")
	for id: StringName in stage.TALE_SETS:
		stage.play_set(id, 0, 0.4)
		for shot in (stage._data[id]["shots"] as Array).size():
			stage.play_set(id, shot, 0.4)
			var worst := INF
			var who := ""
			for sample in 10:
				await create_timer(0.045).timeout
				for actor: Dictionary in stage.get_rigged_actors():
					var gap := _sole_gap(stage.get_active_set(), actor)
					if gap < worst:
						worst = gap
						who = actor["id"]
			_check(worst == INF or worst >= -0.02, "%s:%d: feet never below the ground (worst %s %.3f m)" % [id, shot, who, worst])
	tale.free()


## Lowest (sole - surface under it) of both feet of a rigged actor; INF if no surface.
static func _sole_gap(set_root: Node3D, actor: Dictionary) -> float:
	var skeleton: Skeleton3D = actor["skeleton"]
	var actor_root: Node = actor["root"]
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("foot.L")).origin.y
	var worst := INF
	for bone in ["foot.L", "foot.R"]:
		var sole := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin
		sole.y -= rest * skeleton.global_transform.basis.get_scale().y
		var ground := -INF
		for node in set_root.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh == null or not mesh.is_visible_in_tree() or actor_root.is_ancestor_of(mesh):
				continue
			var box := mesh.global_transform * mesh.mesh.get_aabb()
			if box.size.x < 0.8 or box.size.z < 0.8 or box.size.y > 0.6:
				continue  # only floor-like surfaces: floors, rugs, roads
			if sole.x < box.position.x or sole.x > box.end.x or sole.z < box.position.z or sole.z > box.end.z:
				continue
			if box.end.y <= sole.y + 0.45:
				ground = maxf(ground, box.end.y)
		if ground > -INF:
			worst = minf(worst, sole.y - ground)
	return worst


func _new_tale(parent: Node = root) -> Control:
	var tale: Control = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(tale)
	return tale


func _make_fast(tale: Control) -> void:
	tale.fit_to_script_duration = false
	tale.line_seconds = 0.04
	tale.fade_seconds = 0.01
	tale.final_fade_seconds = 0.02
	tale.min_seconds_before_advance = 0.0


func _stub_dict() -> Dictionary:
	return StubScript.new().to_dictionary()


func _test_idle_and_invalid() -> void:
	var tale := _new_tale()
	_check(not tale.is_playing() and not tale.visible, "a new tale cinematic is idle and hidden")
	_check(not tale.has_played(), "a new tale cinematic was not seen yet")
	_check(not tale.play_cinematic({}) and not tale.play_cinematic(null), "empty and null scripts are rejected")
	_check(not tale.has_played(), "a rejected script does not mark the tale as seen")
	tale.free()


func _test_full_play_unlocks_once() -> void:
	var tale := _new_tale()
	_make_fast(tale)
	var script := _stub_dict()
	var events: Array[String] = []
	var subtitles: Array[String] = []
	tale.cinematic_started.connect(func(id: StringName) -> void: events.append("started:" + id))
	tale.unlock_requested.connect(func(feature: StringName) -> void: events.append("unlock:" + feature))
	tale.cinematic_finished.connect(func(id: StringName) -> void: events.append("finished:" + id))
	tale.beat_changed.connect(func(_i: int) -> void: subtitles.append(tale.get_subtitle_text()))
	_check(tale.play_cinematic(script), "play_cinematic accepts the tale script as a Dictionary")
	_check(not events.has("unlock:aserrador"), "nothing is unlocked while the tale plays")
	await _wait_until(func() -> bool: return events.size() >= 3, 3.0)
	# Quality: when it ends, El Aserrador is unlocked (R1 / #154 records it).
	_check(events == ["started:aserrador_story", "unlock:aserrador", "finished:aserrador_story"],
		"started → unlock_requested(aserrador) → finished, once each (%s)" % ", ".join(events))
	# Quality: the sequence has subtitles.
	var lines: PackedStringArray = script["subtitles"]
	_check(subtitles.size() == lines.size(), "one beat per subtitle (%d)" % subtitles.size())
	for i in mini(subtitles.size(), lines.size()):
		_check(subtitles[i] == lines[i], "beat %d shows subtitle %d of the script" % [i, i])
	_check(tale.has_played(), "after the end the tale counts as seen")
	tale.free()


func _test_plays_only_once() -> void:
	# Quality: the cinematic plays only once.
	var tale := _new_tale()
	_make_fast(tale)
	_check(tale.play_once, "the tale scene is set to play once")
	var unlocks: Array[int] = [0]
	tale.unlock_requested.connect(func(_f: StringName) -> void: unlocks[0] += 1)
	tale.play_cinematic(StubScript.new())
	await _wait_until(func() -> bool: return not tale.is_playing(), 3.0)
	_check(not tale.play_cinematic(StubScript.new()), "a second play_cinematic after it was seen is refused")
	_check(not tale.is_playing() and unlocks[0] == 1, "the refused replay does not play nor unlock again")
	tale.free()
	var loaded := _new_tale()
	loaded.set_already_played(true)
	_check(not loaded.play_cinematic(StubScript.new()), "after loading a save where it was seen (set_already_played), it does not play")
	loaded.set_already_played(false)
	_check(loaded.play_cinematic(StubScript.new()), "set_already_played(false) allows it again (new game)")
	loaded.free()
	var intro: Control = (load(INTRO_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	_check(not intro.play_once and intro.unlocks_feature == &"", "the intro keeps its behavior: no unlock, no play-once flag")
	intro.free()


func _key(physical: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.keycode = physical
	ev.pressed = true
	return ev


func _test_input_is_consumed() -> void:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar keys: int = 0\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventKey and e.pressed:\n\t\tkeys += 1\n"
	script.reload()
	var world := Node.new()
	world.set_script(script)
	root.add_child(world)
	var tale := _new_tale()
	tale.fit_to_script_duration = false
	tale.min_seconds_before_advance = 0.0
	tale.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_W))
	root.push_input(_key(KEY_ESCAPE))
	_check(world.keys == 0, "movement and pause keys do not reach the world while the tale plays")
	root.push_input(_key(KEY_ENTER))
	_check(tale.get_beat_index() == 1, "Enter advances one subtitle")
	tale.final_fade_seconds = 0.0
	while tale.is_playing():
		tale.skip_beat()
	root.push_input(_key(KEY_W))
	_check(world.keys == 1, "after the tale, input reaches the world again")
	tale.free()
	world.free()


func _test_durations_fit_script() -> void:
	var tale := _new_tale()
	var script := _stub_dict()
	tale.play_cinematic(script)
	var total: float = tale.get_total_duration()
	_check(absf(total - float(script["estimated_duration_seconds"])) < 0.5, "the tale lasts estimated_duration_seconds (%.1f s)" % total)
	tale.free()


func _test_story_beats_and_sets() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	tale.fit_to_script_duration = false
	var stage: Node3D = tale.get_node("%StageWorld")
	var viewport := stage.get_viewport()
	_check(viewport is SubViewport and (viewport as SubViewport).own_world_3d, "the sets live in their own 3D world inside a SubViewport")
	tale.play_cinematic(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		var id: StringName = stage.get_set_id()
		_check(id == SETS_IN_ORDER[i] and tale.get_current_set() == id, "beat %d shows the 3D set %s (got %s)" % [i, SETS_IN_ORDER[i], id])
		var visible_sets := 0
		for child in stage.get_children():
			if child is Node3D and child.has_meta(&"set_id") and (child as Node3D).visible:
				visible_sets += 1
		_check(visible_sets == 1 and viewport.get_camera_3d().current, "beat %d: one visible set, filmed by a current camera" % i)
		var hero_shown := _visible_model(stage, "protagonist")
		_check(hero_shown == PROTAGONIST_BEATS.has(i), "beat %d: the protagonist is %s" % [i, "on screen" if PROTAGONIST_BEATS.has(i) else "out of the tale"])
		if not PROTAGONIST_BEATS.has(i):
			_check(_visible_model(stage, "tale_newcomer"), "beat %d: the man of the tale is on screen" % i)
		if i == 9:
			_check(stage.get_painted_texts().has("El Aserrador"), "the morning laptop announces El Aserrador and the client meeting")
		tale.skip_beat()
	_check(_count_visible_models(tale, "former_boss") == 0, "the former boss never appears in the tale")
	tale.free()


func _visible_model(stage: Node3D, id: String) -> bool:
	for node in stage.get_active_set().find_children("*", "Node3D", true, false):
		if node.has_meta(&"model_id") and node.get_meta(&"model_id") == id and (node as Node3D).is_visible_in_tree():
			return true
	return false


func _count_visible_models(node: Node, id: String) -> int:
	var count := 1 if node.has_meta(&"model_id") and node.get_meta(&"model_id") == id else 0
	for child in node.get_children():
		count += _count_visible_models(child, id)
	return count


func _test_no_quoted_text_nor_real_names() -> void:
	# Quality: no text quoted from the tale. The subtitles are the script's original
	# words (R5, PR #214); the view adds only generic words, never the tale's title.
	var tale := _new_tale()
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	var seen := ""
	var painted := PackedStringArray()
	for i in tale.get_beat_count():
		await process_frame
		seen += " " + _all_text(tale)
		for text: String in tale.get_node("%StageWorld").get_painted_texts():
			if not painted.has(text):
				painted.append(text)
		tale.skip_beat()
	var unexpected := PackedStringArray()
	for text in painted:
		if not ALLOWED_PAINTED.has(text):
			unexpected.append(text)
	_check(unexpected.is_empty(), "the sets paint only generic words (unexpected: %s)" % ", ".join(unexpected))
	var words := (seen + " " + " ".join(painted)).to_lower()
	_check(not words.contains("que pase el aserrador"), "the tale's title is not shown as a quotation")
	var found: PackedStringArray = []
	for name in REAL_NAMES:
		if RegEx.create_from_string("\\b" + name + "\\b").search(words) != null:
			found.append(name)
	_check(found.is_empty(), "no real person or company appears (found: %s)" % ", ".join(found))
	tale.free()


func _test_camera_moves_unless_reduce_motion() -> void:
	for reduce: bool in [false, true]:
		var tale := _new_tale()
		tale.fit_to_script_duration = false
		tale.set_reduce_motion(reduce)
		tale.play_cinematic(_stub_dict())
		var stage: Node3D = tale.get_node("%StageWorld")
		for skips in [0, 1, 1, 3, 3]:
			for k in skips:
				tale.skip_beat()
			await process_frame
			var camera := stage.get_viewport().get_camera_3d()
			var before := camera.global_transform
			await create_timer(0.3).timeout
			var moved := not before.is_equal_approx(camera.global_transform)
			if reduce:
				_check(not moved and is_equal_approx(stage.get_pulse_value(), 1.0), "reduce_motion: still camera in %s" % stage.get_set_id())
			else:
				_check(moved, "normal motion: the camera moves in %s" % stage.get_set_id())
		tale.free()


func _test_layout(host_size: Vector2) -> void:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	var tale := _new_tale(host)
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	var tag := "%dx%d" % [host_size.x, host_size.y]
	var host_rect := Rect2(Vector2.ZERO, host_size)
	for i in tale.get_beat_count():
		await process_frame
		await process_frame
		_check(host_rect.encloses(tale.get_node("%SubtitlePanel").get_global_rect()), "%s: subtitle %d inside the screen" % [tag, i])
		_check((tale.get_node("%Subtitle") as Label).get_line_count() <= 2, "%s: subtitle %d fits in two lines" % [tag, i])
		tale.skip_beat()
	_check(tale.get_node("%Stage").get_global_rect().size == host_size, "%s: the 3D stage fills the screen" % tag)
	_check(_min_font_size(tale) >= 24, "%s: no text under 24 px" % tag)
	host.free()


func _test_playground_plays_the_tale() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var tale: Control = playground.get_node("%AserradorCinematic")
	_make_fast(tale)
	var title: Control = playground.get_node("%TitleMock")
	playground.get_node("%TaleButton").pressed.emit()
	_check(tale.is_playing() and not title.visible, "the tale button plays the tale")
	await _wait_until(func() -> bool: return not tale.is_playing(), 3.0)
	await process_frame
	_check(title.visible and not tale.visible, "after the tale the playground hands control back")
	_check(playground.get_unlocked() == PackedStringArray(["aserrador"]), "the playground received the El Aserrador unlock")
	_check(playground.get_world_keys() == 0, "the mock world received no key during the tale")
	playground.get_node("%TaleButton").pressed.emit()
	_check(tale.is_playing(), "the playground can show the tale again (it resets the seen flag)")
	playground.free()


func _test_view_never_loads_models() -> void:
	for path in [SCENE_PATH, "res://game/presentation/cinematics/scripts/aserrador_stage.gd"]:
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("res://game/presentation/_models") and not text.contains("res://game/" + "world/")
			and not text.contains("res://game/" + "content/") and not text.contains("_stub.gd\")"),
			"%s loads no models nor scripts by itself (they are injected)" % path.get_file())
	var tale := _new_tale()
	var ids: PackedStringArray = tale.get_model_ids()
	for id in ["protagonist", "tale_newcomer", "tale_owner", "tale_worker_1", "tale_worker_2", "laptop"]:
		_check(ids.has(id), "get_model_ids() lists %s" % id)
	_check(not ids.has("former_boss"), "the tale does not know the former boss")
	tale.free()


func _test_intro_is_unchanged() -> void:
	var intro: Control = (load(INTRO_PATH) as PackedScene).instantiate()
	root.add_child(intro)
	_check(intro.get_model_ids().has("former_boss") and not intro.get_model_ids().has("tale_newcomer"), "the intro keeps its own cast")
	intro.free()


func _walk(tale: Control) -> Array[Dictionary]:
	var stage: Node3D = tale.get_node("%StageWorld")
	var out: Array[Dictionary] = []
	tale.fit_to_script_duration = false
	tale.play_cinematic(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		await process_frame
		out.append({"id": stage.get_set_id(), "models": stage.get_model_instances(), "rigged": stage.get_rigged_actors(),
			"particles": _count_particles(tale), "emitting": stage.is_emitting_particles(), "meshes": _count_meshes(stage.get_active_set())})
		tale.skip_beat()
	while tale.is_playing():
		tale.skip_beat()
	return out


func _test_fallback_without_models() -> void:
	var tale := _new_tale()
	tale.set_model_library({})
	var beats := await _walk(tale)
	for b: Dictionary in beats:
		_check((b["models"] as PackedStringArray).is_empty(), "no models injected: %s uses primitives only" % b["id"])
		_check(int(b["meshes"]) >= 40, "fallback %s is still a full scene (%d meshes)" % [b["id"], b["meshes"]])
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (primitives)" % b["id"])
	tale.free()


func _test_every_set_instances_its_models() -> void:
	var tale := _new_tale()
	tale.set_model_library(_models)
	var beats := await _walk(tale)
	for b: Dictionary in beats:
		var models: PackedStringArray = b["models"]
		var missing: PackedStringArray = []
		for id: String in MODELS_PER_SET[b["id"]]:
			if not models.has(id):
				missing.append(id)
		_check(missing.is_empty(), "%s instances R3's models (missing: %s)" % [b["id"], ", ".join(missing)])
		# Quality (user): no particles at all, CPU or GPU, 2D or 3D (the sawdust is static).
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (models)" % b["id"])
		for actor: Dictionary in b["rigged"]:
			var skeleton: Skeleton3D = actor["skeleton"]
			var clip: StringName = actor["clip"]
			var expected: Array = [&"Sentarse"] if actor["seated"] else [&"Reposo", &"Caminar"]
			_check(clip in expected, "%s in %s plays %s on Rig_Humano" % [actor["id"], b["id"], clip])
			if b["id"] == &"tale_road":
				_check(clip == &"Caminar", "the man walks to the workshop (Caminar)")
			if not (actor["root"] as Node3D).is_visible_in_tree():
				continue
			var lowest := INF
			for foot in ["foot.L", "foot.R"]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin
				lowest = minf(lowest, at.y - (actor["root"] as Node3D).global_position.y)
			_check(lowest > -0.05 and lowest < 0.2, "%s in %s has its feet on the floor (%.2f m)" % [actor["id"], b["id"], lowest])
	tale.free()


func _count_particles(node: Node) -> int:
	var count := 1 if node is CPUParticles3D or node is GPUParticles3D or node is CPUParticles2D or node is GPUParticles2D else 0
	for child in node.get_children():
		count += _count_particles(child)
	return count


func _count_meshes(node: Node) -> int:
	var count := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		count += _count_meshes(child)
	return count


## The interface over the cinematic (subtitles, advance hint) uses the short
## palette: brand panels with a thin border, no thick dark outline. The 3D sets
## keep their own colors.
func _test_interface_palette() -> void:
	var palette := preload("res://game/presentation/theme/scripts/palette.gd")
	var view := _new_tale()
	view.play_cinematic(_stub_dict())
	await process_frame
	for panel_name in ["%SubtitlePanel", "%AdvanceHint"]:
		var box := (view.get_node(panel_name) as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
		_check(box != null and box.bg_color.r == palette.PANEL.r and box.bg_color.g == palette.PANEL.g and box.bg_color.b == palette.PANEL.b,
			"%s uses the PANEL color" % panel_name)
		_check(box != null and box.border_color == palette.PANEL_BORDER and box.border_width_top >= 1 and box.border_width_top <= 2,
			"%s has a thin PANEL_BORDER edge" % panel_name)
	var subtitle: Label = view.get_node("%Subtitle")
	_check(subtitle.get_theme_constant(&"outline_size") == 0, "the subtitle has no dark outline")
	_check(subtitle.get_theme_color(&"font_color") == palette.TEXT, "the subtitle text is TEXT")
	var hint: Label = view.get_node("%AdvanceHint").get_child(0)
	_check(hint.get_theme_color(&"font_color") == palette.TEXT_MUTED, "the advance hint is TEXT_MUTED")
	view.free()


func _wait_until(condition: Callable, timeout_seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - start < int(timeout_seconds * 1000.0):
		await process_frame


func _all_text(node: Node) -> String:
	var out := ""
	if node is Label and (node as Label).is_visible_in_tree():
		out += (node as Label).text + "\n"
	for child in node.get_children():
		out += _all_text(child)
	return out


func _min_font_size(node: Node) -> int:
	var smallest := 9999
	if node is Label and (node as Label).is_visible_in_tree() and not (node as Label).text.is_empty():
		smallest = (node as Label).get_theme_font_size(&"font_size")
	for child in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  - ", label)
	else:
		_failures += 1
		printerr("  FAIL - ", label)
