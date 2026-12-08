extends SceneTree
## Headless test of the public API of tutorial_help.tscn (#142, TUT-001, TUT-012),
## against docs/contracts/presentation_tutorial.md.
## Run: godot --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_help.gd

const HelpScene: PackedScene = preload("res://game/presentation/tutorial/tutorial_help.tscn")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const TextsStub = preload("res://game/presentation/tutorial/stubs/tutorial_texts_stub.gd")
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]
const STEP_1: StringName = &"step_01_movement_phone"
const STEP_3: StringName = &"step_03_contract_laptop"
const TIP_PAUSE: StringName = &"tip_pause_and_close"
## Words that would reveal the ending (TUT-012, TUT-010).
const ENDING_WORDS: PackedStringArray = ["final", "desenlace", "14 días", "catorce", "admiria", "epílogo", "d2", "despid", "quiebra"]

var _failures: int = 0
var _log: Array[String] = []


func _initialize() -> void:
	await _test_opens_hidden()
	await _test_texts_and_badges()
	await _test_resource_like_entries()
	await _test_dismiss_with_key_once()
	_test_dismiss_key_is_free()
	await _test_dismiss_with_button()
	await _test_done_from_save()
	await _test_complete()
	await _test_does_not_block()
	await _test_targets()
	await _test_scale_and_motion()
	await _test_layout_sizes()
	await _test_default_avoids_dock_band()
	await _test_palette()
	_test_texts_reveal_no_ending()
	if _failures == 0:
		print("PASS test_tutorial_help")
	quit(1 if _failures > 0 else 0)


# --- Helpers -----------------------------------------------------------------

func _make(container_size: Vector2 = Vector2(1920, 1080)) -> Array:
	var frame := Control.new()
	frame.size = container_size
	root.add_child(frame)
	var help: Control = HelpScene.instantiate()
	help.appear_duration = 0.0
	help.completed_hold = 0.0
	frame.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help.set_help_texts(TextsStub.entries())
	await process_frame
	return [frame, help]


func _record(help: Control) -> void:
	_log.clear()
	help.help_shown.connect(func(id: StringName) -> void: _log.append("shown:%s" % id))
	help.help_dismissed.connect(func(id: StringName) -> void: _log.append("dismissed:%s" % id))
	help.help_completed.connect(func(id: StringName) -> void: _log.append("completed:%s" % id))
	help.help_hidden.connect(func(id: StringName) -> void: _log.append("hidden:%s" % id))


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _frames(count: int) -> void:
	for i in count:
		await process_frame


# --- Tests -------------------------------------------------------------------

func _test_opens_hidden() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_check(not help.is_help_visible(), "no help is visible at start")
	_check(help.get_current_help() == &"", "no current help at start")
	_check(not (help.get_node("Card") as Control).visible, "the card is hidden at start")
	_check(help.theme != null, "the root has the shared theme")
	made[0].free()


func _test_texts_and_badges() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_record(help)
	_check(help.has_help(STEP_1) and help.has_help(TIP_PAUSE), "the injected texts are known")
	_check(not help.show_help(&"nope"), "an unknown id is not shown")
	_check(help.show_help(STEP_1), "a known step is shown")
	await _frames(2)
	var shown: Dictionary = help.get_shown_texts()
	_check(shown.title == "Muévete y abre el teléfono", "title comes from the injected text")
	_check(String(shown.body).begins_with("Muévete con WASD."), "body comes from the injected text")
	_check(shown.badge == "Paso 1 de 9", "a step shows its number (%s)" % shown.badge)
	_check(String(shown.dismiss).contains("F1"), "the close key is written on the card (%s)" % shown.dismiss)
	_check(_log == ["shown:%s" % STEP_1], "help_shown is emitted once (%s)" % [_log])
	_check(help.show_help(TIP_PAUSE), "another help replaces the current one")
	await _frames(2)
	_check(help.get_shown_texts().badge == "Ayuda", "a contextual tip has no step number")
	_check(_log.has("hidden:%s" % STEP_1), "the replaced help reports help_hidden")
	_check(not help.is_help_done(STEP_1), "a replaced help is not marked as done")
	made[0].free()


func _test_resource_like_entries() -> void:
	# R1 will inject TutorialStepData resources (#195): any Object with the same fields works.
	var made: Array = await _make()
	var help: Control = made[1]
	var script := GDScript.new()
	script.source_code = "extends Resource\nvar step_index: int = 2\nvar id: StringName = &\"res_step\"\nvar title: String = \"Título\"\nvar body: String = \"Cuerpo\"\nvar is_contextual_help: bool = false\n"
	script.reload()
	var data: Resource = script.new()
	help.set_help_texts([data])
	_check(help.has_help(&"res_step") and not help.has_help(STEP_1), "set_help_texts replaces the texts and reads objects")
	_check(help.show_help(&"res_step"), "an object entry can be shown")
	await _frames(2)
	_check(help.get_shown_texts().badge == "Paso 2 de 2", "the total is the highest injected step")
	made[0].free()


func _test_dismiss_with_key_once() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_record(help)
	help.show_help(STEP_1)
	await _frames(2)
	root.push_input(_key(KEY_W))
	await _frames(1)
	_check(help.is_help_visible(), "another key does not close the help")
	root.push_input(_key(help.dismiss_key))
	await _frames(2)
	_check(not help.is_help_visible(), "the close key closes the help")
	_check(_log.has("dismissed:%s" % STEP_1) and _log.has("hidden:%s" % STEP_1), "help_dismissed and help_hidden are emitted (%s)" % [_log])
	_check(help.is_help_done(STEP_1), "a dismissed help is done")
	_check(not help.show_help(STEP_1), "a dismissed help never shows again")
	_check(_log.count("shown:%s" % STEP_1) == 1, "the help appeared only once")
	root.push_input(_key(help.dismiss_key))
	await _frames(1)
	_check(_log.count("dismissed:%s" % STEP_1) == 1, "the close key does nothing with no help")
	made[0].free()


## Regression (integrated game): R1 reads its own _input before this view, so the close
## key must not belong to any other project action. It has its own `help_dismiss` action.
func _test_dismiss_key_is_free() -> void:
	var help: Control = HelpScene.instantiate()
	var key: Key = help.dismiss_key
	help.free()
	_check(key != KEY_TAB, "the close key is not Tab (R1's inventory)")
	_check(InputMap.has_action(&"help_dismiss"), "the close key has its own action")
	for action: StringName in InputMap.get_actions():
		if action == &"help_dismiss":
			continue
		for event: InputEvent in InputMap.action_get_events(action):
			var mapped := event as InputEventKey
			if mapped != null:
				_check(mapped.keycode != key and mapped.physical_keycode != key, "the close key is not used by the action %s" % action)
	_check(not (key >= KEY_A and key <= KEY_Z), "the close key is not a letter (El Aserrador, LinkedOut)")


func _test_dismiss_with_button() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_record(help)
	help.show_help(STEP_3)
	await _frames(2)
	var button: Button = help.get_node("%DismissButton")
	_check(button.focus_mode == Control.FOCUS_NONE, "the close button never takes keyboard focus")
	button.pressed.emit()
	await _frames(2)
	_check(_log.has("dismissed:%s" % STEP_3) and not help.is_help_visible(), "the close button closes the help")
	made[0].free()


func _test_done_from_save() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	help.set_done_helps([STEP_1, &"tip_world_interact"])
	_check(not help.show_help(STEP_1), "a help R1 marks as done (save) is not shown")
	_check(help.show_help(STEP_3), "the other helps still show")
	_check(help.get_done_helps().size() == 2, "get_done_helps returns the received set")
	help.set_done_helps([STEP_3])
	_check(not help.is_help_visible(), "receiving the current help as done hides it")
	made[0].free()


func _test_complete() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_record(help)
	help.show_help(STEP_1)
	await _frames(2)
	help.complete_help(STEP_1)
	await _frames(3)
	_check(_log.has("completed:%s" % STEP_1), "complete_help emits help_completed")
	_check(not _log.has("dismissed:%s" % STEP_1), "a completed help is not reported as dismissed")
	_check(not help.is_help_visible() and _log.has("hidden:%s" % STEP_1), "a completed help hides")
	_check(not help.show_help(STEP_1), "a completed help never shows again")
	help.complete_help(STEP_3)
	_check(help.is_help_done(STEP_3) and not help.show_help(STEP_3), "completing a help that is not shown also marks it")
	made[0].free()


func _test_does_not_block() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	help.show_help(STEP_1, [Rect2(800, 900, 320, 100)])
	await _frames(2)
	for path: String in [".", "Dim", "Marks", "Card"]:
		_check((help.get_node(path) as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s lets the mouse through" % path)
	_check(help.process_mode != Node.PROCESS_MODE_ALWAYS, "the help does not run while the game is paused")
	# A sibling behind the help must still receive the movement keys.
	var listener_script := GDScript.new()
	listener_script.source_code = "extends Node\nvar keys: Array = []\nfunc _unhandled_input(e: InputEvent) -> void:\n\tif e is InputEventKey and e.pressed:\n\t\tkeys.append(e.keycode)\n"
	listener_script.reload()
	var listener: Node = listener_script.new()
	made[0].add_child(listener)
	for code: Key in [KEY_W, KEY_E, KEY_ENTER, KEY_ESCAPE, KEY_1]:
		root.push_input(_key(code))
	await _frames(1)
	_check(listener.keys == [KEY_W, KEY_E, KEY_ENTER, KEY_ESCAPE, KEY_1], "game keys pass through while a help is shown (%s)" % [listener.keys])
	_check(help.is_help_visible(), "game keys do not close the help")
	made[0].free()


func _test_targets() -> void:
	var made: Array = await _make()
	var frame: Control = made[0]
	var help: Control = made[1]
	var target := Control.new()
	target.position = Vector2(700, 940)
	target.size = Vector2(520, 110)
	frame.add_child(target)
	help.show_help(STEP_1, [target])
	await _frames(3)
	var rects: Array = help.get_target_rects()
	_check(rects.size() == 1 and (rects[0] as Rect2).is_equal_approx(Rect2(700, 940, 520, 110)), "a Control target is measured (%s)" % [rects])
	_check(help.get_hole_count() == 1, "the dim keeps one hole over the target")
	_check(not help.get_card_rect().intersects(rects[0]), "the card does not cover the target")
	_check(help.get_card_rect().end.y <= 940.0, "the card goes above a target at the bottom")
	help.set_help_targets(STEP_1, [Rect2(40, 40, 400, 300), Rect2(900, 500, 120, 60)])
	await _frames(2)
	_check(help.get_target_rects().size() == 2 and help.get_hole_count() == 2, "several targets are highlighted at once")
	# Step 7 style: three labeled elements side by side; the card covers none of them
	# nor their labels (#182).
	var labeled: Array[Rect2] = [Rect2(490, 880, 440, 110), Rect2(950, 880, 160, 110), Rect2(1130, 880, 300, 110)]
	help.set_help_targets(STEP_1, labeled.map(func(r: Rect2) -> Dictionary: return {"target": r, "label": "Palabra"}))
	await _frames(2)
	for r: Rect2 in labeled:
		_check(not help.get_card_rect().intersects(r.grow_individual(0, 48, 0, 0)), "the card covers no labeled element nor its label (%s)" % [help.get_card_rect()])
	help.set_help_targets(STEP_1, [func() -> Rect2: return Rect2(100, 600, 200, 150)])
	await _frames(2)
	_check((help.get_target_rects()[0] as Rect2).is_equal_approx(Rect2(100, 600, 200, 150)), "a Callable target is evaluated every frame")
	help.set_help_targets(STEP_1, [target])
	await _frames(1)
	target.free()
	await _frames(2)
	_check(help.get_target_rects().is_empty() and help.get_hole_count() == 0, "a freed target falls back to no highlight")
	_check(help.is_help_visible(), "the help stays visible without a target")
	var card: Rect2 = help.get_card_rect()
	_check(Rect2(Vector2.ZERO, frame.size).encloses(card), "the card without target stays inside the screen")
	made[0].free()


func _test_scale_and_motion() -> void:
	var made: Array = await _make()
	var help: Control = made[1]
	_check(is_equal_approx(help.get_ui_scale(), 1.0), "scale starts at 1")
	help.set_ui_scale(0.1)
	_check(is_equal_approx(help.get_ui_scale(), help.ui_scale_min), "a scale below the range is clamped")
	help.set_ui_scale(9.0)
	_check(is_equal_approx(help.get_ui_scale(), help.ui_scale_max), "a scale above the range is clamped")
	help.set_ui_scale(NAN)
	_check(is_equal_approx(help.get_ui_scale(), help.ui_scale_max), "NaN is ignored")
	help.set_ui_scale(0.8)
	help.show_help(STEP_1)
	await _frames(2)
	_check((help.get_node("Card") as Control).scale.is_equal_approx(Vector2(0.8, 0.8)), "the card follows the scale")
	help.hide_help()
	help.appear_duration = 0.3
	help.set_reduce_motion(true)
	_check(help.is_reduce_motion(), "reduce motion is stored")
	help.show_help(STEP_3, [Rect2(800, 900, 320, 100)])
	await _frames(1)
	_check(is_equal_approx((help.get_node("Card") as Control).modulate.a, 1.0), "with reduce motion the card appears at once")
	var first: float = help.get_ring_pulse()
	await _frames(5)
	_check(is_equal_approx(help.get_ring_pulse(), first), "with reduce motion the highlight does not pulse")
	made[0].free()


## Regression (integrated game): R1 shows step 3 on the computer without targets, and
## the card covered the timing dock (Zona de acierto, Avance, Calidad, 72 %-94 % of the
## height). With no target the card stays out of that band at every size and scale.
func _test_default_avoids_dock_band() -> void:
	for container_size in SIZES:
		for ui_scale: float in [0.6, 1.0, 1.25]:
			var made: Array = await _make(container_size)
			var help: Control = made[1]
			help.set_ui_scale(ui_scale)
			help.show_help(STEP_3)
			await _frames(2)
			var band := Rect2(0, container_size.y * help.avoid_band.x, container_size.x, container_size.y * (help.avoid_band.y - help.avoid_band.x))
			var card: Rect2 = help.get_card_rect()
			var label := "%s x%.2f" % [container_size, ui_scale]
			_check(not card.intersects(band), "with no target the card leaves the dock band free (%s, card %s)" % [label, card])
			_check(Rect2(Vector2.ZERO, container_size).encloses(card), "and stays on screen (%s)" % label)
			_check(help.is_text_fully_visible(), "and shows all its text (%s)" % label)
			made[0].free()


func _test_layout_sizes() -> void:
	for container_size in SIZES:
		for ui_scale: float in [0.6, 1.0, 1.25]:
			var made: Array = await _make(container_size)
			var help: Control = made[1]
			help.set_ui_scale(ui_scale)
			var w: float = container_size.x
			var h: float = container_size.y
			var targets: Array[Rect2] = [
				Rect2(w * 0.5 - 300, h - 130, 600, 100),  # quick access, bottom center
				Rect2(24, 24, 430, 300),                  # HUD bars, top left
				Rect2(w - 560, 60, 480, 960),             # phone, right
				Rect2(w * 0.5 - 60, h * 0.5 - 30, 120, 60),  # interaction prompt, center
				Rect2(w * 0.2, h * 0.45, 400, 260),       # bed in the world, left
			]
			var ids: Array = TextsStub.entries().map(func(e: Dictionary) -> StringName: return e.id)
			var bounds := Rect2(Vector2.ZERO, container_size)
			for i in ids.size():
				var target: Rect2 = targets[i % targets.size()]
				help.show_help(ids[i], [target])
				await _frames(3)
				var card: Rect2 = help.get_card_rect()
				var tag: String = "%s %dx%d x%.2f" % [ids[i], int(w), int(h), ui_scale]
				_check(bounds.encloses(card), "card inside the screen: %s (%s)" % [tag, card])
				_check(not card.intersects(target), "card does not cover its target: %s" % tag)
				_check(help.is_text_fully_visible(), "no text is cut: %s" % tag)
				help.hide_help()
			made[0].free()


## Team feedback of 2/12: short palette, no yellow, thin borders, light highlight.
func _test_palette() -> void:
	var made: Array = await _make()
	var frame: Control = made[0]
	var help: Control = made[1]
	var target := Control.new()
	target.position = Vector2(700, 940)
	target.size = Vector2(520, 110)
	frame.add_child(target)
	help.show_help(STEP_1, [target])
	await _frames(3)
	var card := (help.get_node("Card") as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
	_check(card.border_color == Palette.PANEL_BORDER and _max_border(card) <= 2, "the card has a thin PANEL_BORDER border")
	_check(card.bg_color == Palette.PANEL, "the card uses the PANEL fill")
	_check((help.get_node("%Badge") as Label).get_theme_color(&"font_color") == Palette.TEXT_MUTED, "«Paso n de 9» is muted text, not yellow")
	var ring: StyleBoxFlat = help._ring_style
	_check(Color(ring.border_color, 1.0) == Palette.TEXT_MUTED and _max_border(ring) <= 2, "the highlight is a thin light border")
	var pill: StyleBoxFlat = help._label_style
	_check(pill.bg_color == Palette.PANEL and pill.border_color == Palette.PANEL_BORDER and _max_border(pill) <= 2, "target labels use the panel colors with a thin border")
	help.complete_help(STEP_1)
	_check((help.get_node("%Badge") as Label).get_theme_color(&"font_color") != Palette.BRAND_YELLOW, "the done badge is not yellow")
	made[0].free()


func _max_border(box: StyleBoxFlat) -> int:
	return maxi(maxi(box.border_width_left, box.border_width_right), maxi(box.border_width_top, box.border_width_bottom))


func _test_texts_reveal_no_ending() -> void:
	for entry: Dictionary in TextsStub.entries():
		var text: String = ("%s %s" % [entry.title, entry.body]).to_lower()
		for word in ENDING_WORDS:
			_check(not text.contains(word), "%s does not mention «%s»" % [entry.id, word])
		_check(String(entry.body).length() <= 120, "%s fits in two lines (%d chars)" % [entry.id, String(entry.body).length()])


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: %s" % message)
