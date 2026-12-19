extends SceneTree
## Headless tests for the intro cinematic, S01 "la renuncia" (#183).
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_intro_cinematic.gd

const SCENE_PATH := "res://game/presentation/cinematics/intro_cinematic.tscn"
const ENDING_PATH := "res://game/presentation/cinematics/ending_sequence.tscn"
const PLAYGROUND_PATH := "res://game/presentation/cinematics/cinematics_playground.tscn"
const StubScript := preload("res://game/presentation/cinematics/scripts/intro_script_stub.gd")
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const CinematicTestSupport := preload("res://game/presentation/cinematics/tests/cinematic_test_support.gd")
## 3D set of each subtitle of the intro.
const SETS_IN_ORDER: Array[StringName] = [&"burosoft_desk", &"burosoft_floor", &"burosoft_floor", &"burosoft_desk",
	&"burosoft_floor", &"burosoft_floor", &"burosoft_desk", &"boss_office", &"burosoft_street", &"home_start"]
## Beats where the former boss is on screen (his two lines, the overtime and the resignation).
const BOSS_BEATS: Array[int] = [1, 2, 5, 7]
## R3's models every set must instance when they are injected.
const MODELS_PER_SET := {
	&"burosoft_desk": ["protagonist", "computer_desk", "office_chair", "monitor", "employee_f1"],
	&"burosoft_floor": ["protagonist", "former_boss", "employee_m1", "employee_m2", "employee_f1", "employee_f2",
		"computer_desk", "office_chair", "monitor"],
	&"boss_office": ["protagonist", "former_boss", "computer_desk", "office_chair", "monitor"],
	&"burosoft_street": ["protagonist"],
	&"home_start": ["protagonist", "computer_desk", "office_chair", "laptop", "single_bed", "token_guard_poster"],
}
## People expected in each intro set (hidden and reported in get_absent_ids() without mannequins).
const PEOPLE_PER_SET := {
	&"burosoft_desk": ["protagonist", "employee_f1"],
	&"burosoft_floor": ["protagonist", "former_boss", "employee_m1", "employee_m2", "employee_f1", "employee_f2"],
	&"boss_office": ["protagonist", "former_boss"],
	&"burosoft_street": ["protagonist"],
	&"home_start": ["protagonist"],
}
## Real people and companies that must never appear on screen.
const REAL_NAMES: PackedStringArray = [
	"nvidia", "jensen", "huang", "openai", "altman", "chatgpt", "google", "alphabet", "gemini",
	"microsoft", "copilot", "meta", "zuckerberg", "amazon", "bezos", "apple", "anthropic",
	"claude", "musk", "tesla", "xai", "cursor", "github", "intel", "amd", "ibm", "oracle",
]

var _failures: int = 0
var _models: Dictionary = {}
## Which half runs: &"flow" (playback, input, layout) here, &"stage" (sets, rigs, props)
## in test_intro_cinematic_stage.gd. Split so neither file nears the runner's 20 s timeout.
var _part: StringName = &"flow"


func _initialize() -> void:
	await process_frame
	_models = ModelLibraryStub.load_all()
	if _part == &"stage":
		await _run_stage_part()
	else:
		await _run_flow_part()
	if _failures == 0:
		print("test_intro_cinematic (%s): all checks passed" % _part)
	quit(0 if _failures == 0 else 1)


func _run_flow_part() -> void:
	_test_idle_and_invalid()
	await _test_full_play_from_dictionary()
	await _test_object_script_skip_and_replay()
	await _test_input_is_consumed()
	await _test_advance_rules()
	await _test_hold_skips_the_rest_of_the_intro()
	await _test_click_escape_and_hint()
	await _test_focus_loss_pauses()
	await _test_focus_return_guards()
	await _test_reading_pace()
	_test_durations_fit_script()
	await _test_story_beats_and_sets()
	await _test_no_real_names()
	await _test_camera_moves_unless_reduce_motion()
	for host_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		await _test_layout(host_size)
	await _test_playground_plays_the_intro()
	_test_view_never_loads_models()
	_test_former_boss_only_in_the_intro()


func _run_stage_part() -> void:
	await _test_fallback_without_models()
	await _test_fallback_props_in_place()
	await _test_every_set_instances_its_models()
	await _test_interface_palette()
	await _test_feet_on_the_ground()
	await _test_people_on_rigs()
	await _test_everyone_wears_shoes()
	await _test_resignation_badge_on_the_desk()
	await _test_boss_hands_clear_of_the_monitor()
	await _test_walk_out_with_the_box()
	await _test_props_in_place()
	_test_sewn_pieces_and_feelings()


## User's check (17/12): the badge's cord and the boss's tie are sewn onto the clothes, the
## boss folds his arms flat, and everybody's face follows the story.
func _test_sewn_pieces_and_feelings() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"burosoft_floor", 0, 6.0)
	var d: Dictionary = stage._data[&"burosoft_floor"]
	for piece: Array in [["hero", "Lanyard"], ["boss", "Tie"], ["boss", "TieKnot"]]:
		var actor: Dictionary = d[piece[0]]
		var sewn := (actor["skeleton"] as Node).find_child(piece[1], true, false) as MeshInstance3D
		_check(sewn != null and sewn.skin != null and sewn.get_node_or_null(sewn.skeleton) == actor["skeleton"], "%s bends with the clothes" % piece[1])
		if sewn == null:
			continue
		var surface: TriangleMesh = stage._rest_surface(actor)
		var to_rest: Transform3D = stage._relative_xf(actor["skeleton"], actor["model"]).affine_inverse() * stage._relative_xf(sewn, actor["model"])
		var farthest := 0.0
		for vertex in sewn.mesh.get_faces():
			var at := to_rest * vertex
			var nearest := INF
			for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT]:
				var hit := surface.intersect_ray(at - way * 0.02, way)
				if not hit.is_empty():
					nearest = minf(nearest, at.distance_to(hit["position"]))
			farthest = maxf(farthest, nearest)
		_check(farthest < 0.03, "%s lies on the clothes (%.3f m off)" % [piece[1], farthest])
	_at(stage, 1.0)
	var skeleton: Skeleton3D = d["boss"]["skeleton"]
	for side: String in ["L", "R"]:
		var elbow := skeleton.get_bone_global_pose(skeleton.find_bone("forearm." + side)).origin
		var wrist := skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
		_check(absf(wrist.y - elbow.y) < 0.35 * absf(wrist.x - elbow.x), "the boss's %s forearm lies flat across his chest" % side)
	for key: String in stage.FEELINGS:
		for who: String in stage.FEELINGS[key]:
			for entry: Array in stage.FEELINGS[key][who]:
				_check(not stage._feeling_face(d["boss"]["model"], entry[1]).is_empty(), "%s: %s has the face '%s'" % [key, who, entry[1]])
	# The boss's folders land clear of the mug, at the same cubicle as the other scenes.
	var floor_set: Node3D = stage.get_active_set()
	_check(floor_set.find_child("Diploma", true, false) != null, "his desk on the floor is the cubicle with the diploma")
	var mug := floor_set.find_child("Mug", true, false) as Node3D
	_check(mug != null, "his mug is on the desk")
	for folder: Node3D in d["folders"]:
		_check(mug == null or Vector2(mug.position.x - folder.position.x, mug.position.z - folder.position.z).length() > 0.28, "the folders do not land on the mug")
	_check(floor_set.find_child("BadgeClip", true, false) != null, "a clip holds the cord to the badge")
	stage.play_set(&"burosoft_floor", 1, 6.0)
	_at(stage, 1.0)
	var smiling: Dictionary = d["boss"]["model"].get_face()
	_at(stage, 3.0)
	_check(d["boss"]["model"].get_face() != smiling, "the boss's face changes as he gives the order")
	intro.free()


## User's check (2/12): nobody stands or walks below the floor, road or
## sidewalk. With R3's models, every shot of every set is sampled ten times
## (the walk out of BuroSoft goes from end to end) and the soles of every rigged
## person stay at most 2 cm under the floor-like surface below them.
func _test_feet_on_the_ground() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	for id: StringName in stage.INTRO_SETS:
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
	intro.free()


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
				continue  # only floor-like surfaces: floors, rugs, sidewalks, roads
			if sole.x < box.position.x or sole.x > box.end.x or sole.z < box.position.z or sole.z > box.end.z:
				continue
			if box.end.y <= sole.y + 0.45:
				ground = maxf(ground, box.end.y)
		if ground > -INF:
			worst = minf(worst, sole.y - ground)
	return worst


## With R3's models every person of the intro is one of R3's rigged modular
## characters; the protagonist wears the default look (hoodie, jeans, curly hair,
## glasses) unless set_protagonist_look() changes it.
func _test_people_on_rigs() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	for id: StringName in stage.INTRO_SETS:
		stage.play_set(id, 0, 4.0)
		await process_frame
		for actor: Dictionary in stage._data[id]["actors"]:
			_check(actor.get("rig", false), "%s in %s is one of R3's rigs" % [actor.get("model_id", "?"), id])
	stage.play_set(&"burosoft_desk", 0, 4.0)
	var hero: Dictionary = stage._data[&"burosoft_desk"]["hero"]
	var shown := PackedStringArray()
	for node in (hero["model"] as Node).find_children("*", "MeshInstance3D", true, false):
		var n := String(node.name)
		var outfit_part := RegEx.create_from_string("^(top|bottom|hair|glasses|shoes)_[0-9]+$").search(n) != null
		if (node as MeshInstance3D).visible and outfit_part:
			shown.append(n)
	shown.sort()
	_check(shown == PackedStringArray(["bottom_1", "glasses_1", "hair_1", "shoes_1", "top_4"]),
		"the protagonist wears the default look (%s)" % ", ".join(shown))
	var face := (hero["skeleton"] as Skeleton3D).get_node_or_null("Face") as BoneAttachment3D
	_check(face != null and face.bone_name == "head" and face.find_children("Face*", "MeshInstance3D", true, false).size() == 5,
		"the protagonist wears the default face on the head bone")
	intro.free()
	var other := _new_intro()
	other.set_model_library(_models)
	other.set_protagonist_look({"sex": "female", "top": 2, "bottom": 9, "hair": 1, "glasses": 0, "skin": 2})
	var other_stage: Node3D = other.get_node("%StageWorld")
	other_stage.play_set(&"burosoft_desk", 0, 4.0)
	var her: Dictionary = other_stage._data[&"burosoft_desk"]["hero"]
	var top_2 := (her["model"] as Node).find_children("top_2", "MeshInstance3D", true, false)
	_check(her.get("rig", false) and not top_2.is_empty() and (top_2[0] as MeshInstance3D).visible
		and other_stage.get_protagonist_outfit()["sex"] == "female", "set_protagonist_look() dresses the protagonist's rig")
	_check(not other_stage.get_protagonist_outfit().has("top_color"),
		"the player's look reaches the cinematic as chosen, without the old default top_color")
	other.play_cinematic(_gendered_script())
	_check(other.get_subtitle_text().contains("graduada") and other.get_subtitle_text().contains("veinteañera"),
		"a woman protagonist reads the feminine subtitles")
	other.free()
	var him := _new_intro()
	him.set_model_library(_models)
	him.set_protagonist_look({"sex": "male"})
	him.play_cinematic(_gendered_script())
	_check(him.get_subtitle_text().contains("graduado"), "a man protagonist reads the original subtitles")
	him.free()


## A script with both wordings, as intro_script.tres carries them.
func _gendered_script() -> Dictionary:
	var lines := PackedStringArray()
	for i in SETS_IN_ORDER.size():
		lines.append("Recién graduado, línea %d." % i)
	var female := PackedStringArray()
	for line in lines:
		female.append(line.replace("graduado", "graduada"))
	female[0] = "Recién graduada y veinteañera."
	return {"id": &"intro_resignation", "subtitles": lines, "subtitles_female": female, "estimated_duration_seconds": 60}


## Samples set `id` (shot 0, `seconds` long) at time `t`.
func _at(stage: Node3D, t: float) -> void:
	stage._t = t
	stage._update(0.0)


## User's check (6/12): nobody of the intro walks barefoot, in any set.
func _test_everyone_wears_shoes() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	for id: StringName in stage.INTRO_SETS:
		stage.play_set(id, 0, 4.0)
		await process_frame
		for actor: Dictionary in stage._data[id]["actors"]:
			if actor.get("rig", false):
				_check_shod(actor, "%s in %s" % [actor.get("model_id", "?"), id])
	intro.free()
## Everybody on a rig wears visible shoes (shoes_N shown, the bare skin feet
## hidden) and the sneakers' off-white canvas is tinted, so it never reads as
## bare feet under the warm lights (user's check 6/12: barefoot protagonist).
func _check_shod(actor: Dictionary, label: String) -> void:
	var shod := false
	for node in (actor["model"] as Node).find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var name := String(mesh.name)
		if name == "skin_shoes":
			_check(not mesh.visible, "%s: no bare skin feet" % label)
		elif name.begins_with("shoes_") and mesh.visible:
			shod = true
			for s in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(s) as BaseMaterial3D
				if mat != null and mat.resource_name.begins_with("Lona"):
					_check(mat.albedo_color.get_luminance() < 0.9, "%s: the sneakers' canvas is tinted" % label)
	_check(shod, "%s wears visible shoes" % label)


## User's check (6/12, a + b): the protagonist walks to the boss's desk, his palm
## reaches its top and leaves the badge there, he turns and walks out.
func _test_resignation_badge_on_the_desk() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"boss_office", 0, 5.0)
	var d: Dictionary = stage._data[&"boss_office"]
	var hero: Dictionary = d["hero"]
	var root: Node3D = hero["root"]
	_at(stage, 0.2)
	var start := root.position
	_check(hero["clip"] == stage.ANIM_WALK, "he walks in with Caminar")
	_at(stage, stage.RESIGN_ARRIVE)
	_check(root.position.distance_to(stage.RESIGN_AT) < 0.05 and start.distance_to(stage.RESIGN_AT) > 1.0, "he walks up to the desk")
	_at(stage, stage.RESIGN_REACH.y)
	var palm: Vector3 = stage._palm(hero, "R")
	var top: float = d["desk_top"]
	_check(absf(palm.y - top) < 0.08, "his palm reaches the desk top (%.2f m off)" % (palm.y - top))
	_check((d["hand_badge"] as Node3D).is_visible_in_tree() and not (d["desk_badge"] as Node3D).visible, "the badge is in his hand before he lets go")
	_at(stage, stage.RESIGN_RELEASE + 0.1)
	var badge: Node3D = d["desk_badge"]
	_check(badge.visible and not (d["hand_badge"] as Node3D).is_visible_in_tree(), "the badge stays on the desk")
	var held := 0
	for mount in (hero["skeleton"] as Node).find_children("*", "BoneAttachment3D", true, false):
		if String((mount as BoneAttachment3D).bone_name).begins_with("hand."):
			for node in mount.find_children("*", "MeshInstance3D", true, false):
				held += 1 if (node as MeshInstance3D).is_visible_in_tree() else 0
	_check(held == 0, "his hands are empty once the badge is on the desk (%d meshes)" % held)
	# Off-centre, the desk's front leg lined up with his hanging hand in the shot.
	_check(absf(stage.RESIGN_AT.x - stage.OFFICE_DESK.x) < 0.1, "he stops at the middle of the desk, clear of its legs")
	_check(Vector2(badge.position.x - palm.x, badge.position.z - palm.z).length() < 0.16 and absf(badge.position.y - top) < 0.02,
		"the badge lies on the desk top where his fingers left it")
	_at(stage, stage.RESIGN_TURN.y + 0.8)
	var way: Vector3 = root.position - stage.RESIGN_AT
	_check(hero["clip"] == stage.ANIM_WALK and way.z > 0.3, "he turns and walks out (%.2f m)" % way.length())
	_check(absf(wrapf(rad_to_deg(atan2(way.x, way.z)) - root.rotation_degrees.y, -180.0, 180.0)) < 15.0, "he faces the way out")
	intro.free()


## User's check (6/12, a): the boss's hands never go through his monitor.
func _test_boss_hands_clear_of_the_monitor() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"boss_office", 0, 5.0)
	var d: Dictionary = stage._data[&"boss_office"]
	var boss: Dictionary = d["boss"]
	var monitor: AABB = (d["monitor_box"] as AABB).grow(0.02)
	var skeleton: Skeleton3D = boss["skeleton"]
	var hits := PackedStringArray()
	for i in 50:
		_at(stage, i * 0.1)
		for bone in ["hand.L", "hand.R", "forearm.L", "forearm.R"]:
			var at: Vector3 = stage.get_active_set().to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
			if monitor.has_point(at):
				hits.append("%s@%.1f" % [bone, i * 0.1])
		for side in ["L", "R"]:
			if monitor.has_point(stage._palm(boss, side)):
				hits.append("palm.%s@%.1f" % [side, i * 0.1])
	_check(hits.is_empty(), "the boss's hands stay out of the monitor (%s)" % ", ".join(hits))
	intro.free()


## User's check (6/12, c): he walks along the sidewalk with Caminar, feet on it,
## the box held on both forearms.
func _test_walk_out_with_the_box() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"burosoft_street", 0, 5.0)
	var hero: Dictionary = stage._data[&"burosoft_street"]["hero"]
	var root: Node3D = hero["root"]
	var skeleton: Skeleton3D = hero["skeleton"]
	var box := (root as Node).find_children("CarryBox", "MeshInstance3D", true, false)
	_check(box.size() == 1, "he carries the box")
	var xs: Array[float] = []
	for t: float in [0.5, 2.5, 4.5]:
		_at(stage, t)
		xs.append(root.position.x)
		_check(hero["clip"] == stage.ANIM_WALK, "he walks with Caminar (%.1f s)" % t)
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("foot.L")).origin.y
		var lowest := INF
		for foot in ["foot.L", "foot.R"]:
			lowest = minf(lowest, (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(foot))).origin.y - rest)
		_check(absf(lowest - stage.SIDEWALK_TOP) < 0.05, "his feet are on the sidewalk (%.2f m)" % (lowest - stage.SIDEWALK_TOP))
		if box.size() == 1:
			var cube: MeshInstance3D = box[0]
			var bounds := cube.global_transform * cube.mesh.get_aabb()
			for side in ["L", "R"]:
				var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand." + side)).origin
				var arm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("forearm." + side)).origin
				var under := absf(hand.y - bounds.position.y) < 0.12 and absf(((hand + arm) * 0.5).y - bounds.position.y) < 0.15
				_check(under, "the box rests on his %s forearm (%.2f m)" % [side, hand.y - bounds.position.y])
	_check(xs[2] - xs[0] > 3.0 and xs[1] > xs[0], "he really walks along the sidewalk (%.1f m)" % (xs[2] - xs[0]))
	intro.free()


## Props: three folders on the desk; at home the laptop stands on the desk top and the
## poster hangs on the wall, sized like the house furniture.
func _test_props_in_place() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"burosoft_floor", 0, 4.0)
	_check((stage._data[&"burosoft_floor"]["folders"] as Array).size() == 3, "three folders for the overtime")
	stage.play_set(&"home_start", 0, 4.0)
	var laptop: Node3D = stage._node_with_model(stage.get_active_set(), "laptop")
	var top: float = stage._data[&"home_start"].get("desk_top", 0.76)
	_check(laptop != null, "the home laptop is R3's model")
	if laptop != null:
		var bounds: AABB = stage._box_in_set(laptop)
		_check(absf(bounds.position.y - top) < 0.03 and absf(bounds.size.x - 0.36) < 0.02,
			"the laptop stands on the desk at the house's 36 cm (%.3f m up, %.3f m wide)" % [bounds.position.y - top, bounds.size.x])
	var poster: Node3D = stage._node_with_model(stage.get_active_set(), "token_guard_poster")
	_check(poster != null, "the token poster of the house hangs in the room")
	if poster != null:
		var box: AABB = stage._box_in_set(poster)
		_check(absf(box.size.x - 0.6) < 0.02 and box.position.y > 0.9 and box.end.z > -3.025,
			"the poster is 60 cm wide, up on the wall and in front of it")
	intro.free()


func _new_intro(parent: Node = root, with_mannequins: bool = true) -> Control:
	var intro: Control = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(intro)
	if with_mannequins:
		CinematicTestSupport.inject_mannequins(intro)
	return intro


func _make_fast(intro: Control) -> void:
	intro.fit_to_script_duration = false
	intro.line_seconds = 0.04
	intro.fade_seconds = 0.01
	intro.final_fade_seconds = 0.02
	intro.min_seconds_before_advance = 0.0


func _stub_dict() -> Dictionary:
	return StubScript.new().to_dictionary()


func _test_idle_and_invalid() -> void:
	var intro := _new_intro()
	_check(not intro.is_playing() and not intro.visible, "a new intro is idle and hidden")
	_check(intro.get_current_set() == &"", "no 3D set while idle")
	_check(not intro.play_cinematic({}), "an empty script is rejected")
	_check(not intro.play_cinematic(null), "a null script is rejected")
	_check(not intro.play_cinematic({"subtitles": PackedStringArray(["  "])}), "a script with blank subtitles is rejected")
	_check(not intro.is_playing() and not intro.visible, "a rejected script leaves the view idle and hidden")
	intro.free()


func _test_full_play_from_dictionary() -> void:
	var intro := _new_intro()
	_make_fast(intro)
	var script := _stub_dict()
	var started: Array[StringName] = []
	var finished: Array[StringName] = []
	var beats: Array[Dictionary] = []
	intro.cinematic_started.connect(func(id: StringName) -> void: started.append(id))
	intro.cinematic_finished.connect(func(id: StringName) -> void: finished.append(id))
	intro.beat_changed.connect(func(index: int) -> void:
		beats.append({"index": index, "subtitle": intro.get_subtitle_text(), "set": intro.get_current_set()}))
	_check(intro.play_cinematic(script), "play_cinematic accepts the script as a Dictionary")
	_check(intro.is_playing() and intro.visible, "the intro is visible and playing")
	_check(started == [&"intro_resignation"], "cinematic_started is emitted once with the script id")
	_check(not intro.play_cinematic(script), "a second play_cinematic while playing is refused")
	await _wait_until(func() -> bool: return not finished.is_empty(), 20.0)
	_check(finished == [&"intro_resignation"], "cinematic_finished is emitted once at the end, with the id")
	_check(not intro.is_playing(), "the intro is not playing after the end")
	var lines: PackedStringArray = script["subtitles"]
	_check(beats.size() == lines.size(), "one beat per subtitle (%d)" % beats.size())
	# Quality: the sequence has subtitles, every line of the script in order.
	for i in mini(beats.size(), lines.size()):
		_check(beats[i]["subtitle"] == lines[i], "beat %d shows subtitle %d of the script" % [i, i])
	_check(beats.all(func(b: Dictionary) -> bool: return not String(b["subtitle"]).strip_edges().is_empty()), "every beat shows a subtitle")
	# Quality: it ends at home, where R1 gives control.
	_check(not beats.is_empty() and beats.back()["set"] == &"home_start", "the last shot is the protagonist at home")
	intro.free()


func _test_object_script_skip_and_replay() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.final_fade_seconds = 0.0
	var finished: Array[int] = [0]
	intro.cinematic_finished.connect(func(_id: StringName) -> void: finished[0] += 1)
	_check(intro.play_cinematic(StubScript.new()), "play_cinematic accepts the script as an Object (CinematicScriptData fields)")
	await process_frame
	var count: int = intro.get_beat_count()
	for i in count:
		intro.skip_beat()
	_check(finished[0] == 1 and not intro.is_playing(), "skipping every beat finishes the intro once")
	_check(intro.play_cinematic(StubScript.new()), "the intro can be played again after it finished")
	intro.free()


func _probe() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar keys: int = 0\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventKey and e.pressed:\n\t\tkeys += 1\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	return node


func _key(physical: Key, pressed: bool = true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.keycode = physical
	ev.pressed = pressed
	return ev


func _test_input_is_consumed() -> void:
	var world := _probe()
	root.add_child(world)
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.min_seconds_before_advance = 0.0
	intro.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_W))
	root.push_input(_key(KEY_ESCAPE))
	_check(world.keys == 0, "movement and pause keys do not reach the world while the intro plays")
	# Esc advances like Enter since T-331 (A13-010): count from where it left the story.
	var before: int = intro.get_beat_index()
	root.push_input(_key(KEY_ENTER))
	_check(intro.get_beat_index() == before + 1, "Enter advances one subtitle")
	root.push_input(_key(KEY_SPACE))
	_check(intro.get_beat_index() == before + 2, "Space advances one subtitle")
	var echo := _key(KEY_ENTER)
	echo.echo = true
	root.push_input(echo)
	_check(intro.get_beat_index() == before + 2, "a held key (echo) does not advance")
	intro.final_fade_seconds = 0.0
	while intro.is_playing():
		intro.skip_beat()
	root.push_input(_key(KEY_W))
	_check(world.keys == 1, "after the intro, input reaches the world again")
	intro.free()
	world.free()


func _test_advance_rules() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.min_seconds_before_advance = 30.0
	intro.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_ENTER))
	_check(intro.get_beat_index() == 0, "Enter right after a beat starts does not skip it")
	intro.min_seconds_before_advance = 0.0
	intro.allow_advance = false
	root.push_input(_key(KEY_ENTER))
	_check(intro.get_beat_index() == 0, "with allow_advance off Enter does nothing")
	_check(not intro.get_node("%AdvanceHint").visible, "the advance hint hides when advancing is off")
	intro.allow_advance = true
	_check(intro.get_node("%AdvanceHint").visible, "the advance hint shows when advancing is on")
	intro.free()


func _test_hold_skips_the_rest_of_the_intro() -> void:
	var intro := _new_intro()
	_check(is_equal_approx(intro.hold_skip_seconds, 1.0), "holding the key for about 1 second skips the intro")
	intro.fit_to_script_duration = false
	intro.min_seconds_before_advance = 0.0
	intro.hold_skip_seconds = 1.0
	var finished: Array[StringName] = []
	intro.cinematic_finished.connect(func(id: StringName) -> void: finished.append(id))
	intro.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_SPACE))
	_check(intro.get_beat_index() == 1, "a tap still advances one subtitle")
	await create_timer(0.4).timeout
	var filled: float = intro.get_hold_fill_ratio()
	_check(filled > 0.25 and filled < 0.7, "the hint fills with a lighter bar while the key is held (%.2f)" % filled)
	var hint_size: Vector2 = (intro.get_node("%AdvanceHint") as Control).size
	var fill_size: Vector2 = (intro.get_node("%HoldFill") as Control).size
	_check(absf(fill_size.y - hint_size.y) <= 2.0, "the fill covers the whole hint, not an inset bar (%.1f of %.1f)" % [fill_size.y, hint_size.y])
	var fill: Panel = intro.get_node("%HoldFill")
	var fill_box := fill.get_theme_stylebox(&"panel") as StyleBoxFlat
	var panel := (intro.get_node("%AdvanceHint") as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
	_check(fill_box.bg_color.r > panel.bg_color.r and fill_box.bg_color.g > panel.bg_color.g, "the fill is lighter than the hint")
	_check(fill_box.get_corner_radius(CORNER_TOP_LEFT) > 0, "the fill keeps the hint's rounded corners")
	var covered: Label = intro.get_node("%LabelDark")
	_check(is_equal_approx(covered.get_theme_color(&"font_color").r, panel.bg_color.r), "covered letters use the hint background gray")
	_check((intro.get_node("%DarkClip") as Control).size.x > 0.0, "the gray letters advance with the fill")
	root.push_input(_key(KEY_SPACE, false))
	await process_frame
	_check(is_zero_approx(intro.get_hold_fill_ratio()), "releasing clears the hint fill")
	_check(intro.is_playing() and intro.get_beat_index() == 1, "releasing before the hold keeps that subtitle")

	intro.hold_skip_seconds = 0.05
	root.push_input(_key(KEY_ENTER))
	_check(intro.get_beat_index() == 2, "the hold still starts by advancing one subtitle")
	await create_timer(0.12).timeout
	_check(not intro.is_playing(), "holding Enter skips the rest of the intro")
	_check(finished == [&"intro_resignation"], "holding finishes the intro once")
	root.push_input(_key(KEY_ENTER, false))

	finished.clear()
	var other := _stub_dict()
	other["id"] = &"aserrador_story"
	_check(intro.play_cinematic(other), "another story can play after the intro")
	root.push_input(_key(KEY_SPACE))
	_check(intro.get_beat_index() == 1, "a tap still advances one subtitle of the tale")
	await create_timer(0.12).timeout
	_check(not intro.is_playing(), "holding Space skips the rest of the tale")
	_check(finished == [&"aserrador_story"], "holding finishes the tale once")
	root.push_input(_key(KEY_SPACE, false))
	intro.free()


## T-331 (A13-010): a left click and Esc advance like Enter and Space, and the hint names
## the keys the actions really have.
func _test_click_escape_and_hint() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.line_seconds = 30.0
	intro.min_seconds_before_advance = 0.0
	intro.play_cinematic(_stub_dict())
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	_check(intro.get_beat_index() == 1, "a left click advances one subtitle")
	var released := click.duplicate() as InputEventMouseButton
	released.pressed = false
	root.push_input(released)
	root.push_input(_key(KEY_ESCAPE))
	_check(intro.get_beat_index() == 2, "Esc advances one subtitle")
	root.push_input(_key(KEY_ESCAPE, false))
	var right := click.duplicate() as InputEventMouseButton
	right.button_index = MOUSE_BUTTON_RIGHT
	root.push_input(right)
	_check(intro.get_beat_index() == 2, "a right click does nothing")
	var label: Label = intro.get_node("%AdvanceHint/LabelMargin/Label")
	for word: String in ["Clic", "Enter", "Espacio", "Esc"]:
		_check(label.text.contains(word), "the hint names %s (%s)" % [word, label.text])
	_check((intro.get_node("%LabelDark") as Label).text == label.text, "the covered copy of the hint says the same")
	intro.free()


## T-331 (A13-009): the story waits while the window has no focus.
func _test_focus_loss_pauses() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.line_seconds = 30.0
	intro.play_cinematic(_stub_dict())
	await process_frame
	await process_frame
	intro.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var frozen: float = intro._beat_elapsed
	_check(not intro.can_process(), "losing the focus pauses the story")
	for _i in 4:
		await process_frame
	_check(is_equal_approx(intro._beat_elapsed, frozen), "the subtitle timer does not run without focus")
	intro.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(intro.can_process(), "getting the focus back resumes the story")
	await process_frame
	await process_frame
	_check(intro._beat_elapsed > frozen, "the subtitle timer runs again")
	intro.free()


## Review fix (T-331): a key held when the focus left is released with it, and the click that
## brings the window back is not an advance.
func _test_focus_return_guards() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.min_seconds_before_advance = 0.0
	intro.hold_skip_seconds = 0.2
	intro.line_seconds = 30.0
	intro.play_cinematic(_stub_dict())
	await process_frame
	root.push_input(_key(KEY_ENTER))
	var beat: int = intro.get_beat_index()
	_check(intro._hold.is_down(), "the advance key starts a hold")
	intro.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not intro._hold.is_down(), "losing the focus releases the hold")
	root.push_input(_key(KEY_ENTER, false))
	intro.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for _i in 30:
		await process_frame
	_check(intro.is_playing() and intro.get_beat_index() == beat, "the hold does not complete after the refocus with no key held")
	_check(is_zero_approx(intro.get_hold_fill_ratio()), "the hold fill stays empty after the refocus")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	_check(intro.get_beat_index() == beat, "the click that refocuses the window does not advance")
	var released := click.duplicate() as InputEventMouseButton
	released.pressed = false
	root.push_input(released)
	await create_timer(0.4).timeout
	root.push_input(click)
	_check(intro.get_beat_index() == beat + 1, "a click after the guard advances again")
	root.push_input(released)
	intro.free()


## T-331 (A13-011): with the fit on, each subtitle lasts at least max(3 s, characters / 14)
## and none is read faster than 17 characters per second.
func _test_reading_pace() -> void:
	var intro := _new_intro()
	intro.play_cinematic(_stub_dict())
	for i in intro.get_beat_count():
		var text := String(intro._beats[i]["text"])
		var seconds: float = intro._beats[i]["seconds"]
		_check(seconds >= maxf(3.0, text.length() / 14.0) - 0.001, "intro subtitle %d lasts long enough (%.1f s for %d characters)" % [i, seconds, text.length()])
		_check(text.length() / seconds <= 17.0, "intro subtitle %d is not above 17 characters per second (%.1f)" % [i, text.length() / seconds])
	intro.free()


func _test_durations_fit_script() -> void:
	var intro := _new_intro()
	var script := _stub_dict()
	intro.play_cinematic(script)
	var total: float = intro.get_total_duration()
	# T-331: the reading floor (max(3 s, characters / 14) per subtitle) may stretch a line, never shorten the whole.
	_check(total >= float(script["estimated_duration_seconds"]) - 0.5 and total < float(script["estimated_duration_seconds"]) * 1.35, "the intro lasts estimated_duration_seconds, plus the reading floor of its long lines (%.1f s)" % total)
	_check(total < 90.0, "the intro is short: under 90 s")
	intro.free()


func _test_story_beats_and_sets() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	intro.fit_to_script_duration = false
	var stage: Node3D = intro.get_node("%StageWorld")
	var viewport := stage.get_viewport()
	_check(viewport is SubViewport and (viewport as SubViewport).own_world_3d, "the sets live in their own 3D world inside a SubViewport")
	intro.play_cinematic(_stub_dict())
	var looks: Array[Dictionary] = []
	for i in SETS_IN_ORDER.size():
		await process_frame
		var id: StringName = stage.get_set_id()
		_check(id == SETS_IN_ORDER[i] and intro.get_current_set() == id, "beat %d shows the 3D set %s (got %s)" % [i, SETS_IN_ORDER[i], id])
		var active: Node3D = stage.get_active_set()
		var visible_sets := 0
		for child in stage.get_children():
			if child is Node3D and child.has_meta(&"set_id") and (child as Node3D).visible:
				visible_sets += 1
		_check(visible_sets == 1, "beat %d: only the active set is visible" % i)
		_check(viewport.get_camera_3d() != null and viewport.get_camera_3d().current, "beat %d is filmed by a current Camera3D" % i)
		var look: Dictionary = stage.get_protagonist_look()
		_check(not look.is_empty() and look.get("model", false), "beat %d: the protagonist (protagonist.glb) is on screen" % i)
		looks.append(look)
		var boss := _boss_shown(stage)
		_check(boss == BOSS_BEATS.has(i), "beat %d: the former boss is %s" % [i, "on screen" if BOSS_BEATS.has(i) else "not on screen"])
		var texts: PackedStringArray = stage.get_painted_texts()
		if i == 0:
			# Quality: the three identity facts (NAR-015): the line names them and the diploma shows the degree.
			var line: String = intro.get_subtitle_text()
			_check(line.contains("Ingeniería de Sistemas") and line.contains("veinteañero") and line.contains("experiencia laboral"),
				"the first subtitle presents the three facts: Systems Engineering graduate, twenties, work experience")
			# Camilo (2/12) asked for a brand-new graduate; user 6/12: no work experience, BuroSoft is his first job.
			_check(line.contains("Recién graduado") and line.contains("sin experiencia laboral"),
				"the first subtitle says he just graduated and has no work experience")
			_check(texts.has("Ingeniería de Sistemas") and texts.has("Promoción 2026"), "the desk shows this year's Systems Engineering diploma")
		if i == 1:
			_check(texts.has("¡AQUÍ SOMOS FAMILIA!") and texts.has("BuroSoft"), "the floor shows the fictional BuroSoft and its 'familia' banner")
		if i == SETS_IN_ORDER.size() - 1:
			# Quality: it ends in the house with -80 lucas, signed (never only by color).
			_check(texts.has("−80 lucas"), "the house shows the balance −80 lucas with its sign")
		intro.skip_beat()
	for look in looks:
		_check(look.get("hoodie") == looks[0].get("hoodie") and look.get("skin") == looks[0].get("skin") and not look.get("apron", true),
			"the protagonist keeps his hoodie, no D2 apron, in every shot")
	intro.free()


## True if the former boss is a visible actor of the set on screen.
func _boss_shown(stage: Node3D) -> bool:
	for node in stage.get_active_set().find_children("*", "Node3D", true, false):
		if node.has_meta(&"model_id") and node.get_meta(&"model_id") == "former_boss":
			return (node as Node3D).is_visible_in_tree()
	return false


func _test_no_real_names() -> void:
	var intro := _new_intro()
	intro.fit_to_script_duration = false
	intro.play_cinematic(_stub_dict())
	var seen := ""
	for i in intro.get_beat_count():
		await process_frame
		seen += " " + _all_text(intro) + " " + " ".join(intro.get_node("%StageWorld").get_painted_texts())
		intro.skip_beat()
	var words := seen.to_lower()
	var found: PackedStringArray = []
	for name in REAL_NAMES:
		if RegEx.create_from_string("\\b" + name + "\\b").search(words) != null:
			found.append(name)
	_check(found.is_empty(), "no real person or company appears on screen (found: %s)" % ", ".join(found))
	_check(words.contains("burosoft") and words.contains("ingeniería de sistemas"), "the painted texts were captured")
	intro.free()


func _test_camera_moves_unless_reduce_motion() -> void:
	for reduce: bool in [false, true]:
		var intro := _new_intro()
		intro.fit_to_script_duration = false
		intro.set_reduce_motion(reduce)
		intro.play_cinematic(_stub_dict())
		var stage: Node3D = intro.get_node("%StageWorld")
		var tag := "reduce_motion" if reduce else "normal motion"
		for skips in [0, 1, 6, 1]:
			for k in skips:
				intro.skip_beat()
			await process_frame
			var camera := stage.get_viewport().get_camera_3d()
			var before := camera.global_transform
			await create_timer(0.3).timeout
			var moved := not before.is_equal_approx(camera.global_transform)
			var id: StringName = stage.get_set_id()
			if reduce:
				_check(not moved and is_equal_approx(stage.get_pulse_value(), 1.0), "%s: still camera, no flicker in %s" % [tag, id])
			else:
				_check(moved, "%s: the camera moves in %s" % [tag, id])
		intro.free()


func _test_layout(host_size: Vector2) -> void:
	var host := Control.new()
	host.size = host_size
	root.add_child(host)
	var intro := _new_intro(host)
	intro.fit_to_script_duration = false
	intro.play_cinematic(_stub_dict())
	var tag := "%dx%d" % [host_size.x, host_size.y]
	var host_rect := Rect2(Vector2.ZERO, host_size)
	for i in intro.get_beat_count():
		await process_frame
		await process_frame
		var subtitle: Control = intro.get_node("%SubtitlePanel")
		_check(host_rect.encloses(subtitle.get_global_rect()), "%s: subtitle %d inside the screen" % [tag, i])
		_check((intro.get_node("%Subtitle") as Label).get_line_count() <= 2, "%s: subtitle %d fits in two lines" % [tag, i])
		intro.skip_beat()
	_check(intro.get_global_rect().size == host_size, "%s: the intro fills its container" % tag)
	_check(intro.get_node("%Stage").get_global_rect().size == host_size, "%s: the 3D stage fills the screen" % tag)
	_check(host_rect.encloses(intro.get_node("%AdvanceHint").get_global_rect()), "%s: the advance hint inside the screen" % tag)
	_check(_min_font_size(intro) >= 24, "%s: no text under 24 px" % tag)
	host.free()


func _test_playground_plays_the_intro() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var intro: Control = playground.get_node("%IntroCinematic")
	_make_fast(intro)
	var title: Control = playground.get_node("%TitleMock")
	_check(title.visible and not intro.visible, "the playground starts on the mock title menu")
	playground.get_node("%IntroButton").pressed.emit()
	_check(intro.is_playing() and not title.visible, "the intro button plays the intro")
	root.push_input(_key(KEY_W))
	await _wait_until(func() -> bool: return not intro.is_playing(), 20.0)
	await process_frame
	_check(title.visible and not intro.visible, "after the intro the playground hands control back")
	_check(playground.get_world_keys() == 0, "the mock world received no key during the intro")
	playground.free()


func _test_view_never_loads_models() -> void:
	for path in [SCENE_PATH, "res://game/presentation/cinematics/scripts/story_cinematic.gd",
			"res://game/presentation/cinematics/scripts/intro_stage.gd"]:
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("res://game/presentation/_models") and not text.contains("res://game/" + "world/")
			and not text.contains("res://game/" + "content/") and not text.contains("_stub.gd\")"),
			"%s loads no models nor scripts by itself (they are injected)" % path.get_file())
	var intro := _new_intro()
	var ids: PackedStringArray = intro.get_model_ids()
	for id in MODELS_PER_SET[&"burosoft_floor"] + MODELS_PER_SET[&"home_start"]:
		_check(ids.has(id), "get_model_ids() lists %s" % id)
	intro.free()


func _test_former_boss_only_in_the_intro() -> void:
	# Quality (NAR-016): the former boss appears only in this scene (the tale test only checks he is absent).
	var ending: Control = (load(ENDING_PATH) as PackedScene).instantiate()
	root.add_child(ending)
	_check(not ending.get_model_ids().has("former_boss"), "the ending does not know the former boss")
	ending.free()
	var count := 0
	for path in _scripts_under("res://game/presentation/"):
		if FileAccess.get_file_as_string(path).contains("former_boss"):
			count += 1
			_check(path.get_file() in ["intro_stage.gd", "model_library_stub.gd", "test_intro_cinematic.gd", "test_aserrador_cinematic.gd"],
				"only the intro uses the former boss (%s)" % path.get_file())
	_check(count >= 1, "the intro stage casts the former boss")


func _scripts_under(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts_under(dir.path_join(sub)))
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd") or file.ends_with(".tscn"):
			out.append(dir.path_join(file))
	return out


## Walks the whole intro and returns, per beat, what the stage shows.
func _walk(intro: Control) -> Array[Dictionary]:
	var stage: Node3D = intro.get_node("%StageWorld")
	var out: Array[Dictionary] = []
	intro.fit_to_script_duration = false
	intro.play_cinematic(_stub_dict())
	for i in SETS_IN_ORDER.size():
		await process_frame
		await process_frame
		var active: Node3D = stage.get_active_set()
		out.append({"id": stage.get_set_id(), "models": stage.get_model_instances(), "rigged": stage.get_rigged_actors(),
			"absent": stage.get_absent_ids(), "view_absent": intro.get_absent_ids(),
			"absent_hidden": CinematicTestSupport.absent_roots_are_hidden(stage),
			"particles": _count_particles(intro), "emitting": stage.is_emitting_particles(), "meshes": _count_meshes(active)})
		intro.skip_beat()
	while intro.is_playing():
		intro.skip_beat()
	return out


func _test_fallback_without_models() -> void:
	var intro := _new_intro(root, false)
	intro.set_model_library({})
	var beats := await _walk(intro)
	for b: Dictionary in beats:
		_check((b["models"] as PackedStringArray).is_empty(), "no models injected: %s has no model instances" % b["id"])
		var absent: PackedStringArray = b["absent"]
		var expected_people: Array = PEOPLE_PER_SET[b["id"]]
		var missing_from_absent: PackedStringArray = []
		for id: String in expected_people:
			if not absent.has(id):
				missing_from_absent.append(id)
		_check(missing_from_absent.is_empty() and absent.size() == expected_people.size(),
			"no mannequins: %s records absent people in get_absent_ids() (got %s, missing: %s)" % [b["id"], str(absent), ", ".join(missing_from_absent)])
		_check(b["view_absent"] == absent, "intro view get_absent_ids() matches stage on %s" % b["id"])
		_check(bool(b["absent_hidden"]), "no mannequins: %s hides every absent actor root" % b["id"])
		_check(int(b["meshes"]) >= 40, "fallback %s is still a full scene (%d meshes)" % [b["id"], b["meshes"]])
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (primitives)" % b["id"])
	intro.free()


## Primitive props of the sets: the three new folders lie on (not inside) the
## desk top and the home desk lamp stands on a base. People are only mannequins.
func _test_fallback_props_in_place() -> void:
	var intro := _new_intro(root, false)
	intro.set_model_library({})
	var stage: Node3D = intro.get_node("%StageWorld")
	stage.play_set(&"burosoft_floor", 3, 6.0)
	await create_timer(4.0).timeout
	var folders: Array = stage._data[&"burosoft_floor"]["folders"]
	_check(folders.size() == 3, "three client folders")
	for folder: Node3D in folders:
		var bottom := folder.global_position.y - 0.011
		_check(folder.visible and bottom >= 0.795 - 0.002, "a folder rests on the desk top (bottom %.3f m)" % bottom)
	stage.play_set(&"burosoft_street", 0, 6.0)
	await create_timer(0.5).timeout
	var hero: Dictionary = stage._data[&"burosoft_street"]["hero"]
	# People are never drawn with primitives: without a mannequin nobody shows.
	_check(hero.get("absent", false) and not (hero["root"] as Node3D).visible,
		"without models the protagonist is not replaced by a primitive figure")
	_check(stage.get_absent_ids() == PackedStringArray(["protagonist"]) and intro.get_absent_ids() == PackedStringArray(["protagonist"]),
		"without mannequins burosoft_street reports protagonist in get_absent_ids()")
	stage.play_set(&"home_start", 0, 6.0)
	await create_timer(0.2).timeout
	var note := false
	for label: Label3D in stage.get_active_set().find_children("*", "Label3D", true, false):
		note = note or label.text.contains("propio jefe")
	_check(note, "the 'Ser mi propio jefe' note stays on the home wall")
	_check(stage.get_active_set().find_children("*", "MeshInstance3D", true, false).size() >= 12,
		"without models the starter room still has its desk, bed and poster from primitives")
	intro.free()


func _test_every_set_instances_its_models() -> void:
	var intro := _new_intro()
	intro.set_model_library(_models)
	var beats := await _walk(intro)
	for b: Dictionary in beats:
		var models: PackedStringArray = b["models"]
		var missing: PackedStringArray = []
		for id: String in MODELS_PER_SET[b["id"]]:
			if not models.has(id):
				missing.append(id)
		_check(missing.is_empty(), "%s instances R3's models (missing: %s)" % [b["id"], ", ".join(missing)])
		_check((b["absent"] as PackedStringArray).is_empty(), "%s has no absent people when mannequins are injected" % b["id"])
		# Quality (user): no particles at all, CPU or GPU, 2D or 3D.
		_check(int(b["particles"]) == 0 and not b["emitting"], "no particles in %s (models)" % b["id"])
		for actor: Dictionary in b["rigged"]:
			var skeleton: Skeleton3D = actor["skeleton"]
			var clip: StringName = actor["clip"]
			var expected: Array = [&"Sentarse"] if actor["seated"] else [&"Reposo", &"Caminar"]
			_check(clip in expected, "%s in %s plays %s on Rig_Humano" % [actor["id"], b["id"], clip])
			if b["id"] == &"burosoft_street":
				_check(clip == &"Caminar", "the protagonist walks out of BuroSoft (Caminar)")
			var lowest := INF
			for foot in ["foot.L", "foot.R"]:
				var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin
				lowest = minf(lowest, at.y - (actor["root"] as Node3D).global_position.y)
			_check(lowest > -0.05 and lowest < 0.2, "%s in %s has its feet on the floor (%.2f m)" % [actor["id"], b["id"], lowest])
	intro.free()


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
	var view := _new_intro()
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
	var hint: Label = view.get_node("%AdvanceHint/LabelMargin/Label")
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
