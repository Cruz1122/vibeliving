extends SceneTree
## Every named NPC and each sidewalk pedestrian has a line bank and player answers.
##
##   godot --headless --path . -s res://tests/integration/test_npc_dialogue.gd

const Library := preload("res://game/presentation/dialogue/npc_dialogue_library.gd")
const TalkPanel := preload("res://game/presentation/dialogue/npc_talk_panel.gd")
const DIALOGUE: NpcDialogueCatalogData = preload("res://game/content/characters/dialogue/npc_dialogue_catalog.tres")
const CATALOG: CharactersCatalogData = preload("res://game/content/characters/characters_catalog.tres")

const PEDESTRIANS: Array[StringName] = [&"pedestrian_1", &"pedestrian_2", &"pedestrian_3", &"pedestrian_4"]
const FORBIDDEN: PackedStringArray = ["nvidia", "google", "tiktok", "whatsapp", "slack", "chatgpt"]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var expected: Array[StringName] = []
	for client in CATALOG.clients:
		expected.append(client.id)
	for vendor in CATALOG.vendors:
		expected.append(vendor.id)
	for recipe in CATALOG.employee_recipes:
		expected.append(recipe.archetype_id)
	var seen: Dictionary = {}
	var spoken: Dictionary = {}
	for bank in DIALOGUE.banks:
		var id := bank.character_id
		_assert(not seen.has(id), "%s has one dialogue bank" % id)
		seen[id] = bank
		_assert(bank.display_name.strip_edges() != "", "%s has a display name" % id)
		_assert(bank.npc_lines.size() == 6, "%s has six opening lines" % id)
		_assert(bank.player_options.size() >= 4, "%s has at least four player answers" % id)
		for line in bank.npc_lines:
			_assert(line.strip_edges() != "", "%s opening is not empty" % id)
			_assert(line.length() <= 115, "%s opening fits the dialogue box" % id)
			_assert(not line.contains("Chateo"), "%s uses Mensajes, not Chateo" % id)
			_assert(not line.contains("Salude"), "%s keeps Rosaura in tuteo" % id)
			_assert(not spoken.has(line), "%s opening is not duplicated in %s" % [id, spoken.get(line, "")])
			spoken[line] = id
			_reject_forbidden(id, line)
		for option in bank.player_options:
			_assert(option.text.strip_edges() != "", "%s choice has player text" % id)
			_assert(option.text.length() <= 55, "%s choice fits the option row" % id)
			_assert(option.npc_reply.strip_edges() != "", "%s choice has an NPC reply" % id)
			_assert(option.npc_reply.length() <= 120, "%s reply fits the dialogue box" % id)
			_assert(not option.npc_reply.contains("Chateo"), "%s uses Mensajes, not Chateo" % id)
			_assert(not option.npc_reply.contains("Salude"), "%s keeps Rosaura in tuteo" % id)
			_assert(not spoken.has(option.npc_reply), "%s reply is not duplicated in %s" % [id, spoken.get(option.npc_reply, "")])
			spoken[option.npc_reply] = id
			_reject_forbidden(id, option.text)
			_reject_forbidden(id, option.npc_reply)
			for follow_up in option.follow_up_options:
				_assert(follow_up.text.strip_edges() != "", "%s follow-up has player text" % id)
				_assert(follow_up.text.length() <= 55, "%s follow-up fits the option row" % id)
				_assert(follow_up.npc_reply.strip_edges() != "", "%s follow-up has an NPC reply" % id)
				_assert(follow_up.npc_reply.length() <= 120, "%s follow-up reply fits the dialogue box" % id)
				_reject_forbidden(id, follow_up.text)
				_reject_forbidden(id, follow_up.npc_reply)
	for id in expected:
		_assert(seen.has(id), "%s is in the dialogue catalog" % id)
	for id in PEDESTRIANS:
		_assert(seen.has(id), "%s has a dialogue bank" % id)
	_assert(seen.size() == expected.size() + PEDESTRIANS.size(), "the catalog covers the named NPCs and the pedestrians")
	var camila := DIALOGUE.bank_for(&"client_camila_tellez")
	_assert(Library.opening(camila, 0) == camila.npc_lines[0], "the first visit uses the first line")
	_assert(Library.opening(camila, 1) == camila.npc_lines[1], "the next visit uses the next line")
	_assert(Library.opening(camila, camila.npc_lines.size()) == camila.npc_lines[0], "the bank wraps")
	_assert(Library.reply(camila, 1) == camila.player_options[1].npc_reply, "a choice returns that NPC reply")
	_assert(Library.reply(camila, 9) == "", "a missing choice has no reply")
	var vendor_d2 := DIALOGUE.bank_for(&"vendor_d2")
	_assert(vendor_d2.player_options[0].follow_up_options.size() == 2,
		"the Papas answer opens two relevant follow-ups")
	_assert(vendor_d2.player_options[0].follow_up_options[0].follow_up_options.size() == 2,
		"the question about the checkout opens its own follow-ups")
	_assert(not vendor_d2.player_options[0].npc_reply.begins_with("Listo"),
		"the vendor does not imply the Papas were purchased")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := TalkPanel.new() as NpcTalkPanel
	layer.add_child(panel)
	await process_frame
	var shirt := Color(0.15, 0.35, 0.72)
	panel.open_bank(camila, 1, shirt)
	await process_frame
	_assert(panel.size.x > 100.0 and panel.size.y > 100.0, "the talk panel fills the canvas")
	var line := panel.find_child("Line", true, false) as Label
	_assert(line != null and _plain(line.text) == camila.npc_lines[1], "the panel shows the visit line")
	_assert(line.get_theme_color(&"font_color") == Color.WHITE, "the line is white")
	_assert(line.get_theme_font_size(&"font_size") >= 24 and line.get_theme_font_size(&"font_size") <= 28, "the dialogue line is a touch smaller")
	_assert(line.horizontal_alignment == HORIZONTAL_ALIGNMENT_FILL, "the dialogue line is justified")
	_assert(line.justification_flags != TextServer.JUSTIFICATION_NONE, "the dialogue line stretches to the answer width")
	_assert(line.get_theme_constant(&"outline_size") >= 6, "the line glyphs have a thick outline")
	_assert(line.get_theme_color(&"font_outline_color") == Color.BLACK, "the dialogue outline is black")
	var speaker := panel.find_child("Speaker", true, false) as Label
	_assert(speaker != null and speaker.text == camila.display_name, "the NPC name is shown")
	_assert(speaker.get_theme_font_size(&"font_size") >= 22 and speaker.get_theme_font_size(&"font_size") <= 26, "the NPC name is a touch smaller")
	_assert(speaker.get_theme_color(&"font_color") == TalkPanel.readable_name(shirt), "the name uses the shirt color")
	_assert(speaker.get_theme_constant(&"outline_size") >= 6, "the name outline is thick")
	_assert(speaker.get_rect().end.y <= line.get_rect().position.y + 2.0, "the name sits above the message")
	var line_box := line.get_parent() as Control
	var line_rect := line.get_global_rect()
	_assert(speaker.get_global_rect().position.y > panel.size.y * 0.45, "the name stays below the NPC's face")
	var buttons := panel.find_children("*", "Button", true, false)
	_assert(buttons.size() == mini(TalkPanel.MAX_CHOICES, camila.player_options.size()), "the panel lists at most three player choices")
	var options := panel.find_child("Options", true, false) as VBoxContainer
	_assert(options != null and options.anchor_bottom == 1.0, "the choices are anchored to the bottom")
	_assert(absf(options.offset_bottom + TalkPanel.ABOVE_KEYBINDS) < 1.0, "the choices sit just above the keybinds")
	var first_top := (buttons[0] as Button).get_global_rect().position.y
	_assert(line_rect.end.y <= first_top and first_top - line_rect.end.y < 40.0, "the line sits just above the choices")
	var last := buttons[buttons.size() - 1] as Button
	var bottom_gap := panel.size.y - last.get_global_rect().end.y
	_assert(bottom_gap > TalkPanel.ABOVE_KEYBINDS - 20.0 and bottom_gap < TalkPanel.ABOVE_KEYBINDS + 24.0, "the last choice rests just above the keybind bar")
	var shape := (buttons[0] as Button).find_child("Shape", true, false)
	const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
	_assert(shape != null and shape.get_script() == QuickShape, "an option uses the home glass figure")
	_assert(shape.elongate and shape.reduce_motion and is_zero_approx(shape.spin_angle), "the option octagon does not spin")
	_assert(shape.scale.is_equal_approx(Vector2.ONE) and shape.size.x > shape.size.y * 1.6, "the stretch is the figure itself, not a scaled node")
	var shared_width := (buttons[0] as Button).size.x
	var shared_left := (buttons[0] as Button).position.x
	for option in buttons:
		var answer := option as Button
		_assert(absf(answer.size.x - shared_width) < 1.0 and absf(shared_width - TalkPanel.COLUMN_WIDTH) < 2.0, "every answer has the bar's width")
		_assert(absf(answer.position.x - shared_left) < 1.0, "the answers share a left edge")
	var answer_text := (buttons[0] as Button).find_child("Body", true, false)
	if answer_text == null:
		for child in (buttons[0] as Button).find_children("*", "Label", true, false):
			answer_text = child
			break
	_assert(answer_text != null and (answer_text as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT, "the answer text is left aligned")
	_assert(line_box.find_child("Halo", true, false) == null, "the message has no background")
	_assert(absf(line_box.size.x - shared_width) < 2.0, "the message column matches the answers and the bar")
	_assert((buttons[0] as Button).find_child("Motion", true, false) != null, "an answer lifts on hover")
	_assert(not (buttons[0] as Button).has_focus(), "no answer starts selected")
	_assert((buttons[0] as Button).find_child("Key_1", true, false) == null, "answers show no key binding")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_1
	key.physical_keycode = KEY_1
	panel._unhandled_input(key)
	_assert(_plain(line.text) == TalkPanel.visit_options(camila, 1)[0].npc_reply, "the panel shows the NPC reply")
	await process_frame
	var followup_buttons := panel.find_children("*", "Button", true, false)
	_assert(followup_buttons.size() == 1, "a completed Camila branch offers only Cerrar")
	panel.open_bank(vendor_d2, 0)
	await process_frame
	panel._choose(0)
	await process_frame
	_assert(_plain(line.text) == vendor_d2.player_options[0].npc_reply,
		"the Papas branch explains where to take the product instead of claiming a sale")
	followup_buttons = panel.find_children("*", "Button", true, false)
	_assert(followup_buttons.size() == 3, "the Papas branch opens its two new answers and Cerrar")
	for button in followup_buttons:
		_assert(panel.get_global_rect().encloses((button as Control).get_global_rect()),
			"follow-up choice and Cerrar stay inside the panel")
	if followup_buttons.size() > 1:
		(followup_buttons[0] as Button).pressed.emit()
		await process_frame
		_assert(_plain(line.text) == vendor_d2.player_options[0].follow_up_options[0].npc_reply,
			"the player can ask how the purchase works")
		var nested_buttons := panel.find_children("*", "Button", true, false)
		_assert(nested_buttons.size() == 3, "the checkout answer offers a second set of follow-ups")
		if nested_buttons.size() > 1:
			(nested_buttons[0] as Button).pressed.emit()
			await process_frame
			_assert(_plain(line.text)
					== vendor_d2.player_options[0].follow_up_options[0].follow_up_options[0].npc_reply,
				"the player can ask how to pay after finding the checkout")
			_assert(panel.find_children("*", "Button", true, false).size() == 1,
				"an exhausted branch offers Cerrar instead of repeating old choices")
	var closed := false
	for button in panel.find_children("*", "Button", true, false):
		for child in (button as Button).find_children("*", "Label", true, false):
			if (child as Label).text == "Cerrar":
				closed = true
	_assert(closed, "choosing an answer leaves a way to close")
	_assert(line_box.get_rect().end.y <= panel.size.y, "the line stays inside the window")
	panel.dismiss()
	_assert(not panel.visible, "closing the talk hides the panel")
	await _exercise_banks(panel)
	if _failures.is_empty():
		print("OK: every named NPC has a line bank and player answers.")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: ", failure)
	quit(1)


## Opens every bank in the real panel, visits every opening and exercises every
## reply. The panel must keep the text and every option inside the viewport.
func _exercise_banks(panel: NpcTalkPanel) -> void:
	for bank in DIALOGUE.banks:
		var id := bank.character_id
		for visit in bank.npc_lines.size():
			panel.open_bank(bank, visit)
			await process_frame
			var line := panel.find_child("Line", true, false) as Label
			var line_box := line.get_parent() as Control
			var options := panel.find_child("Options", true, false) as VBoxContainer
			_assert(line != null and _plain(line.text) == bank.npc_lines[visit], "%s visit %d shows its opening" % [id, visit])
			_assert(line_box.get_rect().end.y <= panel.size.y, "%s visit %d keeps the line inside" % [id, visit])
			_assert(line_box.get_rect().end.y <= options.get_rect().position.y + 1.0, "%s visit %d does not overlap the choices" % [id, visit])
			var buttons := panel.find_children("*", "Button", true, false)
			_assert(buttons.size() == mini(TalkPanel.MAX_CHOICES, bank.player_options.size()), "%s visit %d lists at most three choices" % [id, visit])
			for button in buttons:
				_assert(panel.get_global_rect().encloses((button as Control).get_global_rect()), "%s visit %d keeps every choice inside" % [id, visit])
		var seen: Dictionary[NpcPlayerOptionData, bool] = {}
		for visit in ceili(float(bank.player_options.size()) / TalkPanel.MAX_CHOICES):
			var offered := TalkPanel.visit_options(bank, visit)
			for index in offered.size():
				panel.open_bank(bank, visit)
				await process_frame
				panel._choose(index)
				await process_frame
				var line := panel.find_child("Line", true, false) as Label
				_assert(_plain(line.text) == offered[index].npc_reply, "%s visit %d choice %d shows its reply" % [id, visit, index])
				seen[offered[index]] = true
		_assert(seen.size() == bank.player_options.size(), "%s offers every answer over its visits" % id)
		panel.dismiss()


func _reject_forbidden(id: StringName, line: String) -> void:
	var lowered := line.to_lower()
	for word in FORBIDDEN:
		_assert(not lowered.contains(word), "%s avoids a real brand (%s)" % [id, word])


func _plain(text: String) -> String:
	return text.replace("\n", " ")


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
