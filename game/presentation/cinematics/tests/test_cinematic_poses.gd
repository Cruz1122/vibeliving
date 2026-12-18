extends SceneTree
## Headless tests of what the people of the three cinematics do with their hands and bodies:
## they touch what they seem to touch and go through nothing. Both protagonists.
## Run: godot --headless --path . -s res://game/presentation/cinematics/tests/test_cinematic_poses.gd

const INTRO := "res://game/presentation/cinematics/intro_cinematic.tscn"
const TALE := "res://game/presentation/cinematics/aserrador_cinematic.tscn"
const ENDING := "res://game/presentation/cinematics/ending_sequence.tscn"
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const CinematicTestSupport := preload("res://game/presentation/cinematics/tests/cinematic_test_support.gd")
const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const SIDES: PackedStringArray = ["L", "R"]

var _failures: int = 0
var _models: Dictionary = {}


func _initialize() -> void:
	await process_frame
	_models = ModelLibraryStub.load_all()
	for sex: String in ["male", "female"]:
		_test_intro(sex)
		_test_ending(sex)
	_test_tale()
	if _failures == 0:
		print("test_cinematic_poses: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_intro(sex: String) -> void:
	var view := _open(INTRO, sex)
	var stage: Node3D = view.get_node("%StageWorld")
	_at(stage, &"burosoft_floor", 0, 1.0)
	var d: Dictionary = stage._data[&"burosoft_floor"]
	for person: Dictionary in (d["people"] as Array) + [d["hero"]]:
		_check_on_keys(stage, person, "burosoft_floor (%s)" % sex)
	_at(stage, &"burosoft_floor", 1, 1.0)
	for t: float in [0.5, 1.5, 2.5, 3.5]:
		_at(stage, &"burosoft_floor", 1, t)
		var gap: float = stage._palm(d["boss"], "L").distance_to(stage._palm(d["boss"], "R"))
		_check(gap > 0.15, "the boss's hands do not go through each other as he talks (%.2f m)" % gap)
	# The folders go from his hands to the desk.
	_at(stage, &"burosoft_floor", 3, 0.5)
	var held: Node3D = d["folders"][1]
	for side in SIDES:
		var gap: float = stage._palm(d["boss"], side).distance_to(held.position)
		_check(held.visible and gap < 0.25, "the boss holds the folders with his hand %s (%.2f m)" % [side, gap])
	_at(stage, &"burosoft_floor", 3, 4.0)
	for folder: Node3D in d["folders"]:
		_check(folder.transform.is_equal_approx(folder.get_meta(&"rest")), "every folder ends up on the desk")
	_at(stage, &"burosoft_desk", 2, 3.5)
	var hero: Dictionary = stage._data[&"burosoft_desk"]["hero"]
	var camera := stage.get_viewport().get_camera_3d()
	_check(_angle_to(hero, camera.global_position) < 60.0, "%s: the face of the decision is towards the lens" % sex)
	_check_on_keys(stage, stage._data[&"burosoft_desk"]["actors"].filter(func(a: Dictionary) -> bool: return not a["hero"])[0], "burosoft_desk")
	_at(stage, &"home_start", 0, 0.5)
	hero = stage._data[&"home_start"]["hero"]
	_check_on_keys(stage, hero, "home_start (%s)" % sex)
	for side in SIDES:
		_check(_elbow(hero, side) < 165.0, "home_start: the %s arm is bent over the laptop (%s, %.0f°)" % [side, sex, _elbow(hero, side)])
	view.free()


func _test_ending(sex: String) -> void:
	var view := _open(ENDING, sex)
	var stage: Node3D = view.get_node("%StageWorld")
	var anchor: Dictionary = {}
	for shot in 3:
		_at(stage, &"news_studio", shot, 1.0)
		anchor = stage._data[&"news_studio"]["anchor"]
		_check((anchor["root"] as Node3D).visible == (shot != 1), "news shot %d: the anchor shows only when he fits in it" % shot)
	var gap: float = stage._palm(anchor, "L").distance_to(stage._palm(anchor, "R"))
	_check(gap > 0.15, "the anchor's hands do not go through each other (%.2f m)" % gap)
	for t: float in [0.1, 1.5, 2.8, 3.6]:
		_at(stage, &"office_no_code", 0, t)
		var hero := _hero(stage, &"office_no_code")
		var top: float = stage._data[&"office_no_code"]["keys"].y
		for side in SIDES:
			var wrist := _bone(hero, "hand." + side)
			_check(wrist.y > top and wrist.y < top + 0.1, "no_code t=%.1f (%s): hand %s stays on the desk top (%.3f m over it)" % [t, sex, side, wrist.y - top])
	_at(stage, &"d2_storefront", 0, 1.0)
	var sweeper := _hero(stage, &"d2_storefront")
	var low: Vector3 = stage._into.to_local(stage._carried(sweeper, "chest", stage._broom_at(-0.65)))
	var high: Vector3 = stage._into.to_local(stage._carried(sweeper, "chest", stage._broom_at(0.65)))
	for side in SIDES:
		var palm: Vector3 = stage._palm(sweeper, side)
		var off := palm.distance_to(Geometry3D.get_closest_point_to_segment(palm, low, high))
		_check(off < 0.06, "hand %s holds the broom (%s, %.3f m off)" % [side, sex, off])
	_at(stage, &"d2_register", 0, 1.0)
	var d: Dictionary = stage._data[&"d2_register"]
	var carried: Node3D = d["carried"]
	_check(carried.visible and carried.position.distance_to(stage._palm(d["hero"], "R")) < 0.1, "the product is in the cashier's hand (%s)" % sex)
	_check(_bone(d["hero"], "hand.R").y > 0.95, "the cashier's hand passes over the counter")
	var customer: Dictionary = (d["actors"] as Array).filter(func(a: Dictionary) -> bool: return a["model_id"] == "customer_f")[0]
	_check(_bone(customer, "hand.R").y > _bone(customer, "hand.L").y + 0.1, "the clip raises the customer's right hand")
	var phone := (customer["skeleton"] as Node).find_children("*", "BoneAttachment3D", false, false).filter(
		func(m: Node) -> bool: return (m as BoneAttachment3D).bone_name == "hand.R")
	_check(not phone.is_empty(), "her phone is in that hand")
	view.free()


func _test_tale() -> void:
	var view := _open(TALE, "")
	var stage: Node3D = view.get_node("%StageWorld")
	_at(stage, &"cauca_hacienda", 1, 1.0)
	var simon: Dictionary = stage._data[&"cauca_hacienda"]["simon"]
	_check(_palm_gap(stage, simon, "R", "chest", Vector3(0.02, 1.2, 0.14)) < 0.1, "Simón boasts with his hand on his chest")
	_at(stage, &"war_camp", 0, 1.0)
	for key: String in ["simon", "indio"]:
		var rifle := (stage._data[&"war_camp"][key]["skeleton"] as Node).find_child("Rifle", true, false)
		_check(rifle != null and (rifle.get_parent().get_parent() as BoneAttachment3D).bone_name == "chest", "%s carries his rifle on his back" % key)
	# The river: the ferryman in sight, hands by the mouth, hands on the ropes.
	_at(stage, &"rio_nus", 0, 1.0)
	var d: Dictionary = stage._data[&"rio_nus"]
	var eye := stage.get_viewport().get_camera_3d().global_position
	var far_head := _bone(d["keeper"], "head") + Vector3(0, 0.1, 0)
	for key: String in ["simon", "indio"]:
		var head := _bone(d[key], "head") + Vector3(0, 0.1, 0)
		var off := head.distance_to(Geometry3D.get_closest_point_to_segment(head, eye, far_head))
		_check(off > 0.3, "%s does not hide the ferryman (%.2f m from the line of sight)" % [key, off])
	for side in SIDES:
		_check(_palm_gap(stage, d["keeper"], side, "head", stage.MOUTH) < 0.2, "the ferryman shouts with hand %s by his mouth" % side)
	for t: float in [0.6, 1.3, 2.0]:
		_at(stage, &"rio_nus", 2, t)
		for side in SIDES:
			var palm: Vector3 = stage._palm(d["keeper"], side)
			_check(Vector2(palm.x, palm.y).distance_to(stage.ROPE) < 0.05 and palm.z > stage.ROPE_END, "the ferryman's hand %s is on the rope" % side)
			_check(absf(stage._palm(d["simon"], side).x) > 0.35, "Simón holds the rope of the box with hand %s" % side)
	# Supper and song.
	_at(stage, &"conde_noche", 0, 1.0)
	d = stage._data[&"conde_noche"]
	_check(not (d["tip"] as Node3D).is_visible_in_tree(), "no cigar in his mouth as he eats")
	var plate: Node3D = d["plate"]
	var nearest := INF
	var mouth := INF
	for k in 12:
		_at(stage, &"conde_noche", 0, 0.1 + k * 0.13)
		_check(stage._palm(d["singer"], "L").distance_to(plate.position) < 0.16, "the left hand holds the plate")
		nearest = minf(nearest, stage._palm(d["singer"], "R").distance_to(plate.position))
		mouth = minf(mouth, _palm_gap(stage, d["singer"], "R", "head", stage.MOUTH))
	_check(nearest < 0.14 and mouth < 0.08, "he eats from the plate to the mouth (%.2f m, %.2f m)" % [nearest, mouth])
	_at(stage, &"conde_noche", 0, 3.0)
	_check((d["tip"] as Node3D).is_visible_in_tree() and plate.position == d["plate_table"], "the cigar and the song come after the supper")
	_check(_palm_gap(stage, d["singer"], "L", "chest", stage.TIPLE_NECK) < 0.06, "the left hand is on the neck of the tiple")
	_check(_palm_gap(stage, d["singer"], "R", "chest", stage.TIPLE_STRINGS) < 0.08, "the right hand is on its strings")
	for key: String in ["count", "lady", "boy", "girl"]:
		for side in SIDES:
			var scale: float = (d[key]["root"] as Node3D).scale.y
			var lap: Vector3 = stage._carried(d[key], "thigh." + side, stage.LAP_WRIST * Vector3(1.0 if side == "L" else -1.0, 1, 1))
			_check(_bone(d[key], "hand." + side).distance_to(lap) < 0.04 * scale, "%s rests hand %s on the thigh" % [key, side])
	# The machete bites the bark and does not go through the trunk.
	var deepest := INF
	for k in 24:
		_at(stage, &"monte_comino", 0, k * 0.1)
		d = stage._data[&"monte_comino"]
		# From the bone: what hangs from it only follows on the next frame.
		var machete := (d["marker"]["skeleton"] as Node).find_child("Machete", true, false) as Node3D
		var point: Vector3 = stage._carried(d["marker"], "hand.R", machete.transform * (machete.get_node(^"Point") as Node3D).position)
		if point.y < 1.9:
			deepest = minf(deepest, Vector2(point.x + 0.6, point.z + 1.4).length())
	_check(deepest > 0.22 and deepest < 0.4, "the machete reaches the bark, 0.32 m from the trunk's axis (%.2f m)" % deepest)
	_at(stage, &"monte_comino", 0, 3.6)
	var stone: Node3D = d["wash_stone"]
	for side in SIDES:
		var wrist := stone.to_local(_bone(d["washer"], "hand." + side))
		_check(absf(wrist.x) < 0.25 and absf(wrist.z) < 0.2 and wrist.y - stage.WASH_STONE.x < 0.12 and wrist.y > stage.WASH_STONE.x, "he washes on the stone with hand %s (%s from it)" % [side, wrist])
		_check(absf(_bone(d["washer"], "shin." + side).y - 0.17) < 0.06, "he kneels on the rock")
	# The saw pit.
	_at(stage, &"aserradero", 0, 1.0)
	d = stage._data[&"aserradero"]
	_check(_palm_gap(stage, d["simon"], "R", "thigh.R", Vector3(-0.11, 0.7, 0.1)) < 0.1, "Simón's hand reaches the leg he scratches")
	_at(stage, &"aserradero", 1, stage.FALL.y + 1.0)
	for key: String in ["simon", "sawyer"]:
		for bone: String in ["head", "hand.L", "hand.R", "forearm.L", "forearm.R"]:
			var at := _bone(d[key], bone)
			_check(at.y > 0.03 and at.y < 0.45, "%s lies on the ground, %s neither in it nor in the air (%.2f m)" % [key, bone, at.y])
		_check(not (d[key]["hat"] as Node3D).visible, "%s lost his hat" % key)
	for part: Node3D in d["planks"]:
		var box := (part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()
		_check(not part.visible or not box.grow(0.12).has_point(_bone(d["sawyer"], "head")), "the partner's head is clear of the planks")
	_at(stage, &"aserradero", 2, 2.0)
	_check((d["simon"]["hat"] as Node3D).visible, "they have their hats back for the deal")
	var deal: float = stage._palm(d["simon"], "R").distance_to(stage._palm(d["sawyer"], "R"))
	_check(deal < 0.2, "their hands meet over the two reales (%.2f m)" % deal)
	_at(stage, &"indio_solo", 0, 1.0)
	var indio: Dictionary = stage._data[&"indio_solo"]["indio"]
	for side in SIDES:
		_check(stage._palm(indio, side).distance_to(stage._into.to_local(_bone(indio, "head"))) > 0.3, "the Indian's hand %s is not in his face" % side)
	view.free()


func _open(path: String, sex: String) -> Control:
	var view: Control = (load(path) as PackedScene).instantiate()
	root.add_child(view)
	CinematicTestSupport.inject_mannequins(view)
	var stage: Node3D = view.get_node("%StageWorld")
	if not sex.is_empty():
		stage.set_protagonist_look(RigOutfit.default_look(sex))
	view.set_model_library(_models)
	return view


## Second `t` of a shot. Twice: a mode set by the set's animation poses on the next update.
func _at(stage: Node3D, id: StringName, shot: int, t: float) -> void:
	if stage.get_set_id() != id or stage._shot != shot:
		stage.play_set(id, shot, 4.6)
	stage._t = t
	stage._update(0.0)
	stage._update(0.0)


func _hero(stage: Node3D, id: StringName) -> Dictionary:
	return (stage._data[id]["actors"] as Array).filter(func(a: Dictionary) -> bool: return a["hero"])[0]


## Origin of a bone in the world.
func _bone(actor: Dictionary, bone: String) -> Vector3:
	var skeleton: Skeleton3D = actor["skeleton"]
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _palm_gap(stage: Node3D, actor: Dictionary, side: String, bone: String, at: Vector3) -> float:
	return stage._palm(actor, side).distance_to(stage._into.to_local(stage._carried(actor, bone, at)))


## Degrees between the upper arm and the forearm (180: a straight arm).
func _elbow(actor: Dictionary, side: String) -> float:
	var elbow := _bone(actor, "forearm." + side)
	return rad_to_deg((_bone(actor, "upper_arm." + side) - elbow).angle_to(_bone(actor, "hand." + side) - elbow))


## Degrees between where the head looks and `target`, seen from above.
func _angle_to(actor: Dictionary, target: Vector3) -> float:
	var skeleton: Skeleton3D = actor["skeleton"]
	var i := skeleton.find_bone("head")
	var gaze := skeleton.global_basis * (skeleton.get_bone_global_pose(i).basis * skeleton.get_bone_global_rest(i).basis.inverse() * Vector3.BACK)
	var way := target - _bone(actor, "head")
	return rad_to_deg(absf(Vector2(gaze.x, gaze.z).angle_to(Vector2(way.x, way.z))))


func _check_on_keys(stage: Node3D, actor: Dictionary, where: String) -> void:
	var keys: Vector3 = stage._keys_of(actor)
	for side in SIDES:
		var wrist := _bone(actor, "hand." + side)
		var off := Vector2(wrist.x - keys.x, wrist.z - keys.z).length()
		_check(off < 0.2 and wrist.y > keys.y and wrist.y < keys.y + 0.1,
			"%s: %s types on the keys with hand %s (%.2f m off, %.2f m over)" % [where, actor["model_id"], side, off, wrist.y - keys.y])


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		print("  FAIL - ", message)
