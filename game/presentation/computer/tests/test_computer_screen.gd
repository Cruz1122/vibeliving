extends SceneTree
## Headless tests for the computer screen (contract: presentation_computer.md).
## Run: godot --headless --path . -s res://game/presentation/computer/tests/test_computer_screen.gd

const SCREEN_PATH := "res://game/presentation/computer/computer_screen.tscn"
const PLAYGROUND_PATH := "res://game/presentation/computer/computer_playground.tscn"
const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"

var _failures: int = 0


func _initialize() -> void:
	await _test_layout_and_state()
	await _test_prompt_modes()
	await _test_delivery_and_close()
	await _test_playground()
	if _failures == 0:
		print("test_computer_screen: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_layout_and_state() -> void:
	var screen: Control = _spawn(SCREEN_PATH)
	await process_frame
	await process_frame
	_check(screen.theme == load(THEME_PATH), "screen uses the shared theme")
	_check(screen.size == Vector2(1600, 1000), "screen has the documented fixed size 1600x1000")
	var layout: Control = screen.get_node("Layout")
	_check(layout.position.x >= 0.0 and layout.position.x + layout.size.x <= 1600.5, "content fits the fixed width (no overflow)")
	_check(screen.get_prompt_mode() == &"hybrid", "default prompt mode is the provisional hybrid")
	_check(screen.get_contract_id() == &"" and screen.get_node("%DeliverButton").disabled, "opens with no contract and delivery disabled")

	screen.progress_duration = 0.0
	var app: Control = screen.get_node("%ControlTowerApp")
	_check(app.get_revealed_count() == 0, "empty app at 0 % progress")
	screen.set_progress(0.42)
	_check(is_equal_approx(screen.get_progress(), 0.42) and screen.get_node("%ProgressValue").text == "42%", "set_progress(0.42) shows 42%")
	_check(app.get_revealed_count() > 0 and app.get_revealed_count() < 11, "the app is partly built at 42 %")
	screen.set_progress(1.7)
	_check(screen.get_node("%ProgressValue").text == "100%" and app.get_revealed_count() == 11, "values above 1 clamp to 100% (whole app shown)")
	screen.set_progress(-3.0)
	_check(screen.get_node("%ProgressValue").text == "0%", "negative values clamp to 0%")
	screen.set_progress(NAN)
	_check(is_equal_approx(screen.get_progress(), 0.0), "NaN is ignored")

	var title: Node = app.find_child("TowerTitle", true, false)
	_check(title != null and title.text == "Torre de control", "app shows the 'Torre de control' title")
	screen.set_tool_level(2)
	_check(screen.get_tool_level() == 2 and screen.get_node("%ToolLabel").text.begins_with("Vibex"), "tool level 2 shows Vibex chrome")
	_check(app.find_child("TowerTitle", true, false).text == "Torre de control", "tool level does not change the app content")
	screen.set_tool_level(9)
	_check(screen.get_tool_level() == 3 and screen.get_node("%AssistantLabel").text == "Clawd", "tool level clamps to 3 (Pointer with Clawd)")
	screen.free()


func _test_prompt_modes() -> void:
	var screen: Control = _spawn(SCREEN_PATH)
	await process_frame
	var sent: Array = []
	screen.prompt_submitted.connect(func(text: String, index: int) -> void: sent.append([text, index]))
	var input: LineEdit = screen.get_node("%PromptInput")
	var send: Button = screen.get_node("%SendButton")

	input.text = "haz el login"
	send.pressed.emit()
	_check(sent.is_empty(), "no prompt is sent without an active contract")

	screen.set_contract(&"c1", "CLIENTE S.A.", "Portal", "viernes")
	screen.set_prompt_choices(PackedStringArray(["Haz el login", "Arregla el bug"]))
	input.text = "haz el login"
	send.pressed.emit()
	_check(sent == [["haz el login", -1]] and input.text == "", "hybrid: free text is sent with index -1 and the field clears")
	_check(is_equal_approx(screen.get_progress(), 0.0), "sending a prompt does not change progress")
	input.text = "   "
	send.pressed.emit()
	_check(sent.size() == 1, "empty text is not sent")

	var chips: HFlowContainer = screen.get_node("%Chips")
	chips.get_child(1).pressed.emit()
	_check(input.text == "Arregla el bug" and sent.size() == 1, "hybrid: a chip fills the field without sending")
	input.text_submitted.emit(input.text)
	_check(sent[-1] == ["Arregla el bug", 1], "hybrid: sending an unedited chip reports its index")

	screen.set_prompt_mode(&"choices")
	await process_frame
	_check(not screen.get_node("%InputRow").visible and chips.visible, "choices mode hides the text field")
	chips.get_child(0).pressed.emit()
	_check(sent[-1] == ["Haz el login", 0], "choices: a chip sends its text and index")

	screen.set_prompt_mode(&"button")
	var prompt_button: Button = screen.get_node("%PromptButton")
	_check(prompt_button.visible and not chips.visible, "button mode shows only 'Promptear'")
	prompt_button.pressed.emit()
	_check(sent[-1] == ["", -1], "button: sends an empty prompt with index -1")

	screen.set_prompt_mode(&"free_text")
	_check(screen.get_node("%InputRow").visible and not chips.visible, "free_text mode shows only the text field")
	screen.set_prompt_mode(&"telepathy")
	_check(screen.get_prompt_mode() == &"free_text", "unknown mode is ignored")

	screen.set_prompt_mode(&"choices")
	screen.set_prompt_choices(PackedStringArray())
	await process_frame
	_check(chips.get_child_count() == 1 and (chips.get_child(0) as Button).disabled, "choices mode with no options shows a disabled 'Sin opciones'")

	screen.set_prompt_mode(&"hybrid")
	screen.set_prompt_enabled(false)
	input.text = "hola"
	send.pressed.emit()
	_check(send.disabled and sent.size() == 4, "disabled input sends nothing")
	screen.free()


func _test_delivery_and_close() -> void:
	var screen: Control = _spawn(SCREEN_PATH)
	await process_frame
	var deliveries: Array = []
	var closes: Array[int] = [0]
	screen.delivery_requested.connect(func(id: StringName) -> void: deliveries.append(id))
	screen.computer_close_requested.connect(func() -> void: closes[0] += 1)
	var deliver: Button = screen.get_node("%DeliverButton")

	screen.set_contract(&"c7", "Cliente", "App", "")
	deliver.pressed.emit()
	_check(deliveries.is_empty() and deliver.disabled, "'Entregar' does nothing while unavailable")
	screen.set_delivery_available(true)
	_check(not deliver.disabled, "set_delivery_available(true) enables 'Entregar'")
	deliver.pressed.emit()
	deliver.pressed.emit()
	_check(deliveries == [&"c7"] and screen.is_delivery_pending() and deliver.disabled, "'Entregar' emits once and shows a pending state")
	screen.clear_contract()
	_check(not screen.is_delivery_pending() and deliver.disabled, "clear_contract ends the pending state")

	screen.get_node("%CloseButton").pressed.emit()
	_check(closes[0] == 1, "'Cerrar' emits computer_close_requested")
	screen.get_node("%PromptInput").grab_focus()
	_push_action(&"ui_cancel")
	await process_frame
	_check(closes[0] == 1, "first Esc only leaves the text field")
	_push_action(&"ui_cancel")
	await process_frame
	_check(closes[0] == 2, "Esc outside the text field emits computer_close_requested")
	screen.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var screen: Control = playground.get_node("%ComputerScreen")
	_check(screen.get_viewport() is SubViewport, "playground renders the screen inside a SubViewport")
	playground.get_node("Controls/List/Progress").value = 0.5
	_check(is_equal_approx(screen.get_progress(), 0.5), "progress slider drives set_progress")
	playground.get_node("Controls/List/ToolLevel").value = 1
	_check(screen.get_tool_level() == 1, "tool slider drives set_tool_level")
	playground.free()


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _push_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
