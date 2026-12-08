extends SceneTree
## Headless tests for «Crea tu personaje».
## Run: godot --headless --path . -s res://game/presentation/character_creator/tests/test_character_creator.gd

const SCENE_PATH := "res://game/presentation/character_creator/character_creator.tscn"
const PLAYGROUND_PATH := "res://game/presentation/character_creator/character_creator_playground.tscn"
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_without_models()
	await _test_choices_change_the_preview()
	await _test_signals()
	await _test_focus()
	await _test_playground()
	if _failures == 0:
		print("test_character_creator: all checks passed")
	quit(0 if _failures == 0 else 1)


func _make() -> Control:
	var creator := (load(SCENE_PATH) as PackedScene).instantiate() as Control
	root.add_child(creator)
	return creator


## Names of the visible meshes of `selector` (hair, top, ...) in the preview.
func _visible(creator: Control, selector: String) -> PackedStringArray:
	var out := PackedStringArray()
	for node in creator.get_preview().find_children(selector + "_*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).visible and String(node.name).split("_").size() == 2:
			out.append(String(node.name))
	return out


func _test_without_models() -> void:
	var creator := _make()
	await process_frame
	_check(creator.theme == load(THEME_PATH), "the creator uses the shared theme")
	var ids: PackedStringArray = creator.get_model_ids()
	_check(ids.has("rig_male") and ids.has("rig_female") and ids.has("computer_desk") and ids.has("laptop"),
		"it asks for the two rigs and the room's furniture")
	var room: Node3D = creator.get_node("%Room")
	_check(room.get_child_count() > 20 and room.find_children("*", "OmniLight3D", true, false).size() >= 2,
		"the preview stands in the room (primitive furniture and warm lamps) without models")
	_check(creator.get_node_or_null("Margin/Row/PreviewBox/PreviewViewport/FloorRing") == null, "no abstract disc any more")
	_check((creator.get_node("%Outfit") as Label).text.to_lower().contains("buzo"), "the male outfit line names the hoodie")
	_check(creator.get_preview() != null and creator.get_preview().name == "BlockFigure", "without models the preview is a block figure")
	_check(creator.get_look() == RigOutfit.default_look("male"), "the default look is the intro's protagonist")
	_check(creator.get_hair_options() == PackedInt32Array([1, 2, 3, 4]), "male hair options 1-4")
	creator.select_sex("female")
	_check(creator.get_hair_options() == PackedInt32Array([1, 2]), "female hair options 1-2")
	var outfit := (creator.get_node("%Outfit") as Label).text.to_lower()
	_check(not outfit.contains("buzo") and outfit.contains("blusa"), "the female outfit line names the blouse, not a hoodie")
	creator.select_sex("robot")
	_check(creator.get_look()["sex"] == "female", "an unknown sex is ignored")
	creator.free()


func _test_choices_change_the_preview() -> void:
	var creator := _make()
	creator.set_model_library(ModelLibraryStub.load_all(PackedStringArray(["rig_male", "rig_female", "protagonist"])))
	await process_frame
	var preview: Node3D = creator.get_preview()
	_check(preview.get_meta(&"rig_sex", "") == "male", "the male rig is shown first")
	_check(_visible(creator, "hair") == PackedStringArray(["hair_4"]), "male default hair: curly hair_4 only")
	_check(_visible(creator, "top") == PackedStringArray(["top_4"]) and _visible(creator, "bottom") == PackedStringArray(["bottom_1"]),
		"male default clothes: hoodie top_4 and jeans bottom_1")
	_check(_visible(creator, "glasses") == PackedStringArray(["glasses_1"]) and _visible(creator, "shoes") == PackedStringArray(["shoes_1"]),
		"glasses_1 and sneakers shoes_1")
	_check_face(preview, "male")
	var players := preview.find_children("*", "AnimationPlayer", true, false)
	_check(not players.is_empty() and (players[0] as AnimationPlayer).current_animation == "Reposo", "the preview plays Reposo")
	creator.select_hair(2)
	_check(_visible(creator, "hair") == PackedStringArray(["hair_2"]) and creator.get_look()["hair"] == 2, "choosing hair 2 shows hair_2 only")
	_check(creator.get_preview() == preview, "a hair change re-dresses the same instance")
	creator.step_hair(1)
	_check(creator.get_look()["hair"] == 3 and _visible(creator, "hair") == PackedStringArray(["hair_3"]), "the next arrow goes to hair 3")
	creator.step_hair(1)
	creator.step_hair(1)
	_check(creator.get_look()["hair"] == 1, "the arrows wrap around")
	creator.step_hair(-1)
	_check(creator.get_look()["hair"] == 4 and creator.get_hair_name() == "Rizado", "back to Rizado")
	creator.select_hair(9)
	_check(creator.get_look()["hair"] == 4, "a hair the rig lacks is ignored")
	var turn_before: float = (creator.get_node("%Pivot") as Node3D).rotation.y
	await process_frame
	await process_frame
	_check(not is_equal_approx((creator.get_node("%Pivot") as Node3D).rotation.y, turn_before), "the preview turns slowly")
	creator.select_sex("female")
	await process_frame
	var female: Node3D = creator.get_preview()
	_check(female != preview and female.get_meta(&"rig_sex", "") == "female", "choosing Mujer swaps to the female rig")
	_check(_visible(creator, "hair") == PackedStringArray(["hair_2"]), "female default hair: hair_2")
	_check_face(female, "female")
	_check(_visible(creator, "top") == PackedStringArray(["top_2"]) and _visible(creator, "bottom") == PackedStringArray(["bottom_1"]),
		"female default clothes: long-sleeved top_2 and jeans bottom_1")
	_check(creator.get_hair_options() == PackedInt32Array([1, 2]), "the female rig offers hair 1-2")
	creator.select_hair(1)
	_check(_visible(creator, "hair") == PackedStringArray(["hair_1"]), "choosing hair 1 shows hair_1 only")
	var look: Dictionary = creator.get_look()
	var expected := RigOutfit.default_look("female")
	expected["hair"] = 1
	_check(look == expected, "the look dictionary is the female default with hair 1")
	_check(look.get("face") == {"brows": "neutral", "eyes": "punto", "mouth": "sonrisa"}, "the look carries the default face")
	for key: String in ["sex", "top", "bottom", "hair", "glasses", "shoes", "skin", "face"]:
		_check(look.has(key), "the look has '%s'" % key)
	_check(look["skin"] == RigOutfit.DEFAULT_SKIN, "the skin tone stays the default")
	creator.set_look({"sex": "male", "hair": 2, "top": 7})
	_check(creator.get_look()["hair"] == 2 and creator.get_look()["top"] == 4, "set_look keeps sex and hair, clothes stay default")
	creator.set_reduce_motion(true)
	var still: float = (creator.get_node("%Pivot") as Node3D).rotation.y
	await process_frame
	await process_frame
	_check(is_equal_approx((creator.get_node("%Pivot") as Node3D).rotation.y, still), "reduce motion stops the turn")
	creator.free()


func _test_signals() -> void:
	var creator := _make()
	await process_frame
	var confirmed: Array[Dictionary] = []
	var backs: Array[int] = []
	creator.look_confirmed.connect(func(look: Dictionary) -> void: confirmed.append(look))
	creator.back_requested.connect(func() -> void: backs.append(1))
	(creator.get_node("%FemaleButton") as Button).pressed.emit()
	(creator.get_node("%HairPrev") as Button).pressed.emit()
	(creator.get_node("%StartButton") as Button).pressed.emit()
	_check(confirmed.size() == 1 and confirmed[0]["sex"] == "female" and confirmed[0]["hair"] == 1, "Empezar emits look_confirmed with the choice")
	(creator.get_node("%BackButton") as Button).pressed.emit()
	_check(backs.size() == 1, "Atrás emits back_requested")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel)
	await process_frame
	_check(backs.size() == 2, "ui_cancel emits back_requested")
	creator.free()


func _test_focus() -> void:
	var creator := _make()
	await process_frame
	await process_frame
	var chain: Array[Control] = creator.get_focus_chain()
	var names := PackedStringArray()
	for c in chain:
		names.append(String(c.name))
	_check(names == PackedStringArray(["MaleButton", "FemaleButton", "HairPrev", "HairNext", "BackButton", "StartButton"]),
		"focus order: Hombre, Mujer, <, >, Atrás, Empezar")
	_check(creator.get_viewport().gui_get_focus_owner() == chain[0], "Hombre has the focus when the screen opens")
	for i in chain.size():
		var c := chain[i]
		_check(c.focus_mode == Control.FOCUS_ALL, "%s takes keyboard/gamepad focus" % c.name)
		_check(c.get_node(c.focus_next) == chain[(i + 1) % chain.size()], "%s -> next in order" % c.name)
		var ring := c.get_theme_stylebox(&"focus") as StyleBoxFlat
		_check(ring != null and not ring.draw_center and ring.border_width_top == 2 and ring.border_color.is_equal_approx(Palette.FOCUS) and ring.corner_detail == 1,
			"%s keeps the single 2 px ring, cut like its glass button" % c.name)
	_check(chain[0].get_node(chain[0].focus_neighbor_right) == chain[1], "right from Hombre is Mujer")
	_check(chain[0].get_node(chain[0].focus_neighbor_bottom) == chain[2], "down from Hombre is the hair row")
	_check(chain[2].get_node(chain[2].focus_neighbor_bottom) == chain[4], "down from the hair row is Atrás")
	_check(chain[5].get_node(chain[5].focus_neighbor_left) == chain[4], "left from Empezar is Atrás")
	# Keyboard: ui_right then ui_accept chooses Mujer.
	for action: StringName in [&"ui_right", &"ui_accept"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		root.push_input(event)
		await process_frame
		var release := InputEventAction.new()
		release.action = action
		release.pressed = false
		root.push_input(release)
		await process_frame
	_check(creator.get_viewport().gui_get_focus_owner() == chain[1] and creator.get_look()["sex"] == "female",
		"keyboard: right + accept picks Mujer")
	creator.free()


func _test_playground() -> void:
	var playground := (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var creator: Control = playground.find_child("CharacterCreator", true, false)
	_check(creator != null and creator.get_preview() != null and creator.get_preview().has_meta(&"rig_sex"),
		"the playground injects the stand-in rigs")
	playground.free()


## The default face on a dressed rig: five ink pieces under a BoneAttachment3D on
## the head bone, in front of the face (beside / above / below the nose tip).
func _check_face(rig: Node3D, sex: String) -> void:
	var skeleton: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
	var face := skeleton.get_node_or_null("Face") as BoneAttachment3D
	_check(face != null and face.bone_name == "head", "%s: the face hangs from the head bone" % sex)
	if face == null:
		return
	_check(RigOutfit.face_of(rig) == RigOutfit.DEFAULT_FACE, "%s: it wears the default face" % sex)
	var pieces := {}
	for node in face.find_children("Face*", "MeshInstance3D", true, false):
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("head")) * (node.get_parent() as Node3D).transform * (node as Node3D).transform
		pieces[String(node.name)] = rest * (node as MeshInstance3D).mesh.get_aabb().get_center()
	_check(pieces.size() == 5, "%s: eyes, brows and mouth (%d pieces)" % [sex, pieces.size()])
	if pieces.size() != 5:
		return
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("head")).origin
	var eye_l: Vector3 = pieces["FaceEyeL"]
	var eye_r: Vector3 = pieces["FaceEyeR"]
	_check(eye_l.x > 0.04 and eye_r.x < -0.04 and is_equal_approx(eye_l.y, eye_r.y), "%s: two eyes either side of the nose" % sex)
	_check((pieces["FaceBrowL"] as Vector3).y > eye_l.y and (pieces["FaceMouth"] as Vector3).y < eye_l.y - 0.05,
		"%s: brows above the eyes, mouth below" % sex)
	for n: String in pieces:
		var at: Vector3 = pieces[n]
		_check(at.z > 0.06 and at.z < 0.16 and at.y > head.y, "%s: %s sits on the front of the face (z %.3f)" % [sex, n, at.z])


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
		print("FAIL: ", message)
