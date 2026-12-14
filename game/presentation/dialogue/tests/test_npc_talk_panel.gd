extends SceneTree
## Headless regression test for the NPC talk panel (T-326, A19-009, A19-011).
##
## While the dialogue is open it shows how to leave it, and a number key is consumed only
## when it selects an option that exists.
##
## Run with:
##   godot --headless --path . -s res://game/presentation/dialogue/tests/test_npc_talk_panel.gd

const TalkPanel: GDScript = preload("res://game/presentation/dialogue/npc_talk_panel.gd")

const CLOSE_HINT_NODE: String = "CloseHint"
const EXPECTED_HINT: String = "Esc para salir"
const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := TalkPanel.new() as NpcTalkPanel
	layer.add_child(panel)
	await process_frame

	_check(not panel.try_number(KEY_1), "a closed panel does not consume number keys")

	panel.open_bank(_bank(2), 0)
	await process_frame
	_test_close_hint(panel)
	_test_unused_keys(panel)
	await _test_valid_key(panel)
	_test_overflow_warning(panel)

	if _failures == 0:
		print("PASS test_npc_talk_panel")
	else:
		printerr("FAIL test_npc_talk_panel: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_close_hint(panel: NpcTalkPanel) -> void:
	var hint := panel.find_child(CLOSE_HINT_NODE, true, false) as Label
	_check(hint != null, "the open dialogue has a close hint")
	if hint == null:
		return
	_check(hint.text == EXPECTED_HINT, "the hint says how to leave (got '%s')" % hint.text)
	_check(hint.is_visible_in_tree(), "the hint is visible while the dialogue is open")
	var rect := hint.get_global_rect()
	_check(rect.size.x > 0.0 and rect.size.y > 0.0, "the hint has a size")
	_check(Rect2(Vector2.ZERO, panel.size).encloses(rect), "the hint stays inside the panel")
	var line := panel.find_child("Line", true, false) as Label
	var speaker := panel.find_child("Speaker", true, false) as Label
	_check(not rect.intersects(line.get_global_rect()), "the hint does not overlap the line")
	_check(not rect.intersects(speaker.get_global_rect()), "the hint does not overlap the speaker name")


func _test_unused_keys(panel: NpcTalkPanel) -> void:
	# Two options are on screen: keys 3-9 and 0 select nothing and must be left alone.
	for key: Key in [KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_A]:
		_check(not panel.try_number(key), "key %s selects nothing and is not consumed" % OS.get_keycode_string(key))


func _test_valid_key(panel: NpcTalkPanel) -> void:
	var line := panel.find_child("Line", true, false) as Label
	_check(panel.try_number(KEY_2), "key 2 selects the second option and is consumed")
	_check(line.text == "Reply 2", "the second option's reply is shown (got '%s')" % line.text)
	_check(not panel.try_number(KEY_1), "a second answer while the reply shows is not consumed")


func _test_overflow_warning(panel: NpcTalkPanel) -> void:
	var before: int = panel.get_warning_count()
	panel.open_bank(_bank(NpcTalkPanel.MAX_CHOICES), 0)
	_check(panel.get_warning_count() == before, "a bank that fits the choices does not warn")
	panel.open_bank(_bank(NpcTalkPanel.MAX_CHOICES + 1), 0)
	_check(panel.get_warning_count() == before + 1, "a bank with more options than MAX_CHOICES warns when it is loaded")


func _bank(option_count: int) -> NpcDialogueBankData:
	var bank := NpcDialogueBankData.new()
	bank.character_id = &"test_npc"
	bank.display_name = "Prueba"
	bank.npc_lines = PackedStringArray(["Hola."])
	for index: int in range(option_count):
		var option := NpcPlayerOptionData.new()
		option.text = "Option %d" % (index + 1)
		option.npc_reply = "Reply %d" % (index + 1)
		bank.player_options.append(option)
	return bank


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
