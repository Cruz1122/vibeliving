extends SceneTree
## Headless tests for «Crea tu personaje» (2-phase HUD-glass UI).
## Run: godot --headless --path . -s res://game/presentation/character_creator/tests/test_character_creator.gd

const SCENE_PATH := "res://game/presentation/character_creator/character_creator.tscn"
const PLAYGROUND_PATH := "res://game/presentation/character_creator/character_creator_playground.tscn"
const ModelLibraryStub := preload("res://game/presentation/cinematics/scripts/model_library_stub.gd")
const RigOutfit := preload("res://game/presentation/cinematics/scripts/rig_outfit.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_layout_glass_language_and_without_models()
	await _test_two_phases_and_camera_focus()
	await _test_choices_change_the_preview()
	await _test_name_and_hair_color()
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


func _test_layout_glass_language_and_without_models() -> void:
	var creator := _make()
	await process_frame
	_check(creator.theme == load(THEME_PATH), "the creator uses the shared theme")
	var ids: PackedStringArray = creator.get_model_ids()
	_check(ids.has("rig_male") and ids.has("rig_female") and ids.has("computer_desk") and ids.has("laptop"),
		"it asks for the two rigs and the room's furniture")
	var room: Node3D = creator.get_node("%Room")
	_check(room.get_child_count() > 20 and room.find_children("*", "OmniLight3D", true, false).size() >= 2,
		"the preview stands in the room (primitive furniture and warm lamps) without models")
	_check(creator.get_node_or_null("Side") == null, "no side panel exists")
	_check(creator.get_node_or_null("%Dock") == null, "no heavy bottom panel box exists")
	_check(creator.get_node_or_null("%Outfit") == null, "no outfit info section exists")
	_check(creator.get_node_or_null("%StepDots") == null and creator.get_node_or_null("%HairDots") == null,
		"green dot indicators are removed from both stage and hair pill")
	for lbl in creator.find_children("*", "Label", true, false):
		var t := (lbl as Label).text.to_lower()
		_check(not t.contains("nueva partida") and not t.contains("buzo") and not t.contains("esta ropa"),
			"removed clutter copy does not appear: '%s'" % (lbl as Label).text)

	# Every floating button follows the HUD balance / quick-access glass polygon visual language.
	for btn_name: String in ["%BackButton", "%StartButton", "%MaleButton", "%FemaleButton", "%ColorPrev", "%ColorCurrent", "%ColorNext"]:
		var btn := creator.get_node(btn_name) as Button
		_check(btn.text.is_empty(), "%s has no text label" % btn_name)
		_check(btn.has_method(&"get_shape") and btn.get_shape() is QuickShape,
			"%s uses HudQuickShape glass polygon" % btn_name)
		_check(btn.has_method(&"get_focus_ring") and btn.get_focus_ring() != null,
			"%s draws a shape-following focus ring" % btn_name)
	for icon_btn_name: String in ["%BackButton", "%StartButton", "%MaleButton", "%FemaleButton", "%HairPrev", "%HairNext"]:
		var btn := creator.get_node(icon_btn_name) as Button
		_check(btn.text.is_empty() and btn.icon != null, "%s is icon-only (no text label)" % icon_btn_name)
	var male := creator.get_node("%MaleButton") as Button
	var female := creator.get_node("%FemaleButton") as Button
	_check(male.get_shape().kind == QuickShape.Kind.CIRCLE and female.get_shape().kind == QuickShape.Kind.HEXAGON,
		"selected sex morphs to circle while unselected stays hexagon")
	var color_row := creator.get_node("%HairColorRow") as HBoxContainer
	var color_prev := creator.get_node("%ColorPrev") as Button
	var color_cur := creator.get_node("%ColorCurrent") as Button
	var color_next := creator.get_node("%ColorNext") as Button
	_check(color_row.get_child_count() == 3, "only 3 rotating hair colors are displayed at a time")
	_check(color_prev.get_shape().kind == QuickShape.Kind.HEXAGON
		and color_cur.get_shape().kind == QuickShape.Kind.CIRCLE
		and color_next.get_shape().kind == QuickShape.Kind.HEXAGON,
		"center color is a glowing circle flanked by two hexagon neighbors")

	_check(creator.get_preview() != null and creator.get_preview().name == "BlockFigure", "without models the preview is a block figure")
	_check(creator.get_look() == RigOutfit.default_look("male"), "the default look is the intro's protagonist")
	_check(creator.get_hair_options() == PackedInt32Array([1, 2, 3, 4]), "male hair options 1-4")
	creator.select_sex("female")
	_check(creator.get_hair_options() == PackedInt32Array([1, 2]), "female hair options 1-2")
	creator.select_sex("robot")
	_check(creator.get_look()["sex"] == "female", "an unknown sex is ignored")
	creator.free()


func _test_two_phases_and_camera_focus() -> void:
	var creator := _make()
	await process_frame
	await process_frame
	var cam := creator.get_node("%PreviewViewport/Camera") as Camera3D
	var start_btn := creator.get_node("%StartButton") as Button
	var back_btn := creator.get_node("%BackButton") as Button

	# Phase 1: Identity (name + sex visible, hair hidden, full-body camera).
	_check(creator.get_step() == 0, "starts on Phase 1 (identity)")
	_check((creator.get_node("%NameWrap") as Control).visible and (creator.get_node("%SexRow") as Control).visible,
		"Phase 1 shows name and sex")
	_check(not (creator.get_node("%HairStyleWrap") as Control).visible and not (creator.get_node("%HairColorRow") as Control).visible,
		"Phase 1 hides hair controls")
	_check(is_equal_approx(creator.get_camera_zoom(), 0.0), "Phase 1 uses full-body camera")
	var body_cam_pos := cam.position
	var home_icon := back_btn.icon
	var next_icon := start_btn.icon
	_check(back_btn.tooltip_text == "Menú" and home_icon != null, "Phase 1 left button shows house menu icon")
	var name_rect := (creator.get_node("%NameInput") as Control).get_global_rect()
	var sex_rect := (creator.get_node("%SexRow") as Control).get_global_rect()
	var back_rect := back_btn.get_global_rect()
	var start_rect := start_btn.get_global_rect()

	# Phase 2: Hair (hair pill + 3-color wheel visible, identity hidden, camera zoomed onto head/hair).
	creator.set_step(1, false)
	await process_frame
	await process_frame
	_check(creator.get_step() == 1, "switches to Phase 2 (hair)")
	_check(not (creator.get_node("%NameWrap") as Control).visible and not (creator.get_node("%SexRow") as Control).visible,
		"Phase 2 hides name and sex")
	_check((creator.get_node("%HairStyleWrap") as Control).visible and (creator.get_node("%HairColorRow") as Control).visible,
		"Phase 2 shows hair style pill and 3-color carousel")
	_check(is_equal_approx(creator.get_camera_zoom(), 1.0), "Phase 2 zooms camera to hair close-up")
	_check(cam.position.z < body_cam_pos.z - 2.0 and cam.position.y > body_cam_pos.y,
		"Phase 2 camera moves closer and higher to focus directly on hair")
	_check(back_btn.icon != home_icon and back_btn.icon != null and back_btn.tooltip_text == "Volver",
		"BackButton swaps from house menu icon to back arrow on Phase 2")
	_check(start_btn.icon != next_icon and start_btn.icon != null,
		"StartButton swaps from next arrow icon to play icon on Phase 2")

	# Exact proportion parity between Phase 1 and Phase 2 (zero layout shift).
	var hair_pill_rect := (creator.get_node("%HairPill") as Control).get_global_rect()
	var color_row_rect := (creator.get_node("%HairColorRow") as Control).get_global_rect()
	_check(hair_pill_rect.is_equal_approx(name_rect),
		"HairPill keeps exact same rect as NameInput (%s vs %s)" % [hair_pill_rect, name_rect])
	_check(color_row_rect.is_equal_approx(sex_rect),
		"HairColorRow keeps exact same rect as SexRow (%s vs %s)" % [color_row_rect, sex_rect])
	_check(back_btn.get_global_rect().is_equal_approx(back_rect) and start_btn.get_global_rect().is_equal_approx(start_rect),
		"BackButton and StartButton stay at exact same positions across phases")

	# Returning to Phase 1 restores full-body camera, identity controls, and house menu icon.
	creator.set_step(0, false)
	await process_frame
	_check(creator.get_step() == 0 and is_equal_approx(creator.get_camera_zoom(), 0.0) and back_btn.icon == home_icon,
		"returning to Phase 1 restores full-body camera and house menu icon")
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


func _test_name_and_hair_color() -> void:
	var creator := _make()
	creator.set_model_library(ModelLibraryStub.load_all(PackedStringArray(["rig_male", "rig_female"])))
	await process_frame
	var options: Array[Dictionary] = creator.get_hair_color_options()
	var n := options.size()
	_check(n >= 6, "several hair color swatches are offered")
	_check(creator.get_hair_color_index() == 0 and not creator.get_look().has("hair_color"),
		"default hair color is Original (no hair_color override)")
	_check(creator.get_visible_hair_color_indices() == PackedInt32Array([n - 1, 0, 1]),
		"3-color wheel starts centered on 0 flanked by last and 1")

	# Rotating the 3-color wheel advances and wraps cleanly in both directions.
	creator.step_hair_color(1)
	_check(creator.get_hair_color_index() == 1 and creator.get_visible_hair_color_indices() == PackedInt32Array([0, 1, 2]),
		"step_hair_color(+1) rotates wheel forward")
	(creator.get_node("%ColorPrev") as Button).pressed.emit()
	_check(creator.get_hair_color_index() == 0 and creator.get_visible_hair_color_indices() == PackedInt32Array([n - 1, 0, 1]),
		"ColorPrev rotates wheel backward")
	(creator.get_node("%ColorPrev") as Button).pressed.emit()
	_check(creator.get_hair_color_index() == n - 1 and creator.get_visible_hair_color_indices() == PackedInt32Array([n - 2, n - 1, 0]),
		"ColorPrev wraps around from 0 to last color")
	(creator.get_node("%ColorNext") as Button).pressed.emit()
	_check(creator.get_hair_color_index() == 0, "ColorNext wraps around from last color back to 0")

	# Picking a hair color dyes the visible hair mesh on the 3D rig.
	creator.select_hair_color(3)
	var expected_color: Color = options[3]["color"]
	_check(creator.get_hair_color_index() == 3 and (creator.get_look()["hair_color"] as Color).is_equal_approx(expected_color),
		"select_hair_color updates look['hair_color']")
	var hair_mesh := creator.get_preview().find_child("hair_4", true, false) as MeshInstance3D
	var mat := hair_mesh.material_override as StandardMaterial3D
	_check(mat != null and mat.albedo_color.is_equal_approx(expected_color),
		"selected hair color paints the 3D hair mesh")

	# Name trimming and preservation across sex change.
	creator.set_character_name("  Mateo  ")
	_check(creator.get_character_name() == "Mateo" and creator.get_look()["name"] == "Mateo",
		"set_character_name trims whitespace and stores look['name']")
	_check((creator.get_node("%NameInput") as LineEdit).text == "Mateo", "NameInput syncs with set_character_name")

	creator.select_sex("female")
	_check(creator.get_character_name() == "Mateo" and creator.get_hair_color_index() == 3
		and (creator.get_look()["hair_color"] as Color).is_equal_approx(expected_color),
		"switching sex preserves chosen name and hair color")

	# Returning to Original clears hair_color override.
	creator.select_hair_color(0)
	_check(not creator.get_look().has("hair_color"), "swatch 0 restores original hair material")
	var female_hair := creator.get_preview().find_child("hair_2", true, false) as MeshInstance3D
	_check(female_hair.material_override == null, "original swatch clears hair material_override")

	# set_look restores name and hair_color.
	var purple: Color = options[6]["color"]
	creator.set_look({"sex": "female", "hair": 1, "hair_color": purple, "name": "Sofía"})
	_check(creator.get_character_name() == "Sofía" and creator.get_hair_color_index() == 6
		and (creator.get_look()["hair_color"] as Color).is_equal_approx(purple),
		"set_look restores name and hair_color")
	creator.free()


func _test_signals() -> void:
	var creator := _make()
	creator.set_reduce_motion(true)
	await process_frame
	var confirmed: Array[Dictionary] = []
	var backs: Array[int] = []
	creator.look_confirmed.connect(func(look: Dictionary) -> void: confirmed.append(look))
	creator.back_requested.connect(func() -> void: backs.append(1))

	# Phase 1: enter name, choose Female, press StartButton -> advances to Phase 2 without confirming yet.
	(creator.get_node("%NameInput") as LineEdit).text = "Ana"
	(creator.get_node("%NameInput") as LineEdit).text_changed.emit("Ana")
	(creator.get_node("%FemaleButton") as Button).pressed.emit()
	(creator.get_node("%StartButton") as Button).pressed.emit()
	_check(creator.get_step() == 1 and confirmed.is_empty(),
		"StartButton on Phase 1 advances to Phase 2 instead of confirming")

	# Phase 2: pick hair and rotate color wheel, press StartButton -> emits look_confirmed.
	(creator.get_node("%HairPrev") as Button).pressed.emit()
	(creator.get_node("%ColorNext") as Button).pressed.emit()
	(creator.get_node("%StartButton") as Button).pressed.emit()
	_check(confirmed.size() == 1 and confirmed[0]["sex"] == "female" and confirmed[0]["hair"] == 1
		and confirmed[0].get("name") == "Ana" and confirmed[0].has("hair_color"),
		"StartButton on Phase 2 emits look_confirmed with sex, hair, hair_color and name")

	# BackButton from Phase 2 returns to Phase 1 (does not leave the screen).
	(creator.get_node("%BackButton") as Button).pressed.emit()
	_check(creator.get_step() == 0 and backs.is_empty(),
		"BackButton on Phase 2 returns to Phase 1")

	# BackButton from Phase 1 emits back_requested.
	(creator.get_node("%BackButton") as Button).pressed.emit()
	_check(backs.size() == 1, "BackButton on Phase 1 emits back_requested")

	# ui_cancel while NameInput has focus exits the input instead of leaving.
	(creator.get_node("%NameInput") as LineEdit).grab_focus()
	await process_frame
	await _tap_action(&"ui_cancel")
	_check(backs.size() == 1 and not (creator.get_node("%NameInput") as LineEdit).has_focus(),
		"ui_cancel inside NameInput releases focus without leaving")

	# ui_cancel on Phase 2 goes back to Phase 1; ui_cancel on Phase 1 emits back_requested.
	creator.set_step(1, false)
	await process_frame
	await _tap_action(&"ui_cancel")
	_check(creator.get_step() == 0 and backs.size() == 1, "ui_cancel on Phase 2 returns to Phase 1")

	await _tap_action(&"ui_cancel")
	_check(backs.size() == 2, "ui_cancel on Phase 1 emits back_requested")
	creator.free()


func _tap_action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	root.push_input(press)
	await process_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	root.push_input(release)
	await process_frame


func _test_focus() -> void:
	var creator := _make()
	await process_frame
	await process_frame
	var chain: Array[Control] = creator.get_focus_chain()
	var name_input := creator.get_node("%NameInput") as LineEdit
	var male := creator.get_node("%MaleButton") as Button
	var female := creator.get_node("%FemaleButton") as Button
	var back_btn := creator.get_node("%BackButton") as Button
	var start_btn := creator.get_node("%StartButton") as Button
	_check(chain == [name_input, male, female, back_btn, start_btn],
		"Phase 1 focus chain: NameInput, Male, Female, Back, Start")
	_check(creator.get_viewport().gui_get_focus_owner() == male, "Hombre has the focus when Phase 1 opens")
	for i in chain.size():
		var c := chain[i]
		_check(c.focus_mode == Control.FOCUS_ALL, "%s takes keyboard/gamepad focus" % c.name)
		_check(c.get_node(c.focus_next) == chain[(i + 1) % chain.size()], "%s -> next in order" % c.name)
		if c is LineEdit:
			var ring := c.get_theme_stylebox(&"focus") as StyleBoxFlat
			_check(ring != null and not ring.draw_center and ring.border_width_top == 2 and ring.border_color.is_equal_approx(Palette.FOCUS),
				"NameInput keeps the single 2 px FOCUS ring")
		else:
			_check(c.get_theme_stylebox(&"focus") is StyleBoxEmpty and c.get_focus_ring() != null,
				"%s delegates focus ring to its polygon ShapeRing" % c.name)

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
	_check(creator.get_viewport().gui_get_focus_owner() == female and creator.get_look()["sex"] == "female",
		"keyboard: right + accept picks Mujer")

	# Phase 2 focus chain focuses ColorCurrent and covers pill arrows, 3 rotating colors, Back and Start.
	creator.set_step(1, false)
	await process_frame
	await process_frame
	var hair_prev := creator.get_node("%HairPrev") as Button
	var hair_next := creator.get_node("%HairNext") as Button
	var color_prev := creator.get_node("%ColorPrev") as Button
	var color_cur := creator.get_node("%ColorCurrent") as Button
	var color_next := creator.get_node("%ColorNext") as Button
	var chain2: Array[Control] = creator.get_focus_chain()
	_check(chain2 == [hair_prev, hair_next, color_prev, color_cur, color_next, back_btn, start_btn],
		"Phase 2 focus chain: HairPrev, HairNext, ColorPrev, ColorCurrent, ColorNext, Back, Start")
	_check(creator.get_viewport().gui_get_focus_owner() == color_cur,
		"ColorCurrent has the focus when Phase 2 opens")
	for c: Control in chain2:
		if c == hair_prev or c == hair_next:
			var ring := c.get_theme_stylebox(&"focus") as StyleBoxFlat
			_check(ring != null and not ring.draw_center and ring.border_width_top == 2 and ring.border_color.is_equal_approx(Palette.FOCUS),
				"%s uses the 2 px FOCUS ring inside HairPill" % c.name)
		else:
			_check(c.get_theme_stylebox(&"focus") is StyleBoxEmpty and c.get_focus_ring() != null,
				"%s delegates focus ring to its polygon ShapeRing" % c.name)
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
