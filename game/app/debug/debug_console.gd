class_name DebugConsole
extends CanvasLayer
## Minimal monochrome in-game debug console toggled with `|` (or the key left of `1`).
##
## Features a live inline + dropdown command predictor powered by [member registry].

signal opened
signal closed

const PANEL_HEIGHT_RATIO := 0.40
const MAX_HISTORY := 100
const MAX_PREDICTIONS := 7
const LAYER_INDEX := 100

const COL_BG := Color(0.11, 0.11, 0.11, 0.90)
const COL_BG_INPUT := Color(0.15, 0.15, 0.15, 0.96)
const COL_BG_PRED := Color(0.09, 0.09, 0.09, 0.95)
const COL_BG_PRED_SEL := Color(0.22, 0.22, 0.22, 0.96)
const COL_BORDER := Color(0.27, 0.27, 0.27, 0.95)
const COL_TEXT := Color(0.84, 0.84, 0.84, 1.0)
const COL_TEXT_DIM := Color(0.56, 0.56, 0.56, 1.0)
const COL_TEXT_GHOST := Color(0.42, 0.42, 0.42, 0.95)
const COL_TEXT_HINT := Color(0.47, 0.47, 0.47, 1.0)

var registry := DebugCommandRegistry.new()

var _is_open := false
var _saved_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _history: Array[String] = []
var _history_index := 0
var _browsing_history := false
var _predictions: Array[Dictionary] = []
var _selected_prediction := 0

var _root_box: VBoxContainer
var _log: RichTextLabel
var _command_input: LineEdit
var _ghost_label: Label
var _pred_panel: PanelContainer
var _pred_list: VBoxContainer


func _init() -> void:
	name = "DebugConsole"
	layer = LAYER_INDEX
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_root_box.visible = false


func is_open() -> bool:
	return _is_open


func toggle() -> void:
	if _is_open:
		close()
	else:
		open()


func open() -> void:
	if _is_open:
		return
	_is_open = true
	if DisplayServer.get_name() != "headless":
		_saved_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root_box.visible = true
	_command_input.grab_focus()
	_command_input.caret_column = _command_input.text.length()
	_refresh_predictions()
	opened.emit()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_root_box.visible = false
	_command_input.release_focus()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _saved_mouse_mode
	closed.emit()


func clear_log() -> void:
	if is_instance_valid(_log):
		_log.clear()


func execute(line: String) -> Dictionary:
	var trimmed := line.strip_edges()
	if trimmed.is_empty():
		return DebugCommandRegistry.ok("")
	if _history.is_empty() or _history.back() != trimmed:
		_history.append(trimmed)
		if _history.size() > MAX_HISTORY:
			_history.pop_front()
	_history_index = _history.size()
	_browsing_history = false
	_append_bbcode("[color=#8c8c8c]> %s[/color]" % _escape_bbcode(trimmed))
	var result := registry.execute(trimmed)
	var output: String = String(result.get("output", ""))
	if not output.is_empty():
		var ok := bool(result.get("ok", false))
		var prefix := "" if ok else "[!] "
		var color := "#d6d6d6" if ok else "#a8a8a8"
		_append_bbcode("[color=%s]%s%s[/color]" % [color, prefix, _escape_bbcode(output)])
	return result


func log_info(text: String) -> void:
	_append_bbcode("[color=#9a9a9a]%s[/color]" % _escape_bbcode(text))


func get_predictions() -> Array[Dictionary]:
	return _predictions


static func is_toggle_key(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	if key_event.unicode == ord("|") or key_event.keycode == KEY_BAR:
		return true
	if key_event.physical_keycode == KEY_QUOTELEFT and not key_event.ctrl_pressed and not key_event.alt_pressed:
		return true
	return false


func _input(event: InputEvent) -> void:
	if is_toggle_key(event):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		match key_event.keycode:
			KEY_ESCAPE:
				close()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				_accept_prediction()
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				if _can_accept_ghost():
					_accept_prediction()
					get_viewport().set_input_as_handled()
			KEY_UP:
				if _has_selectable_predictions() and not _browsing_history and not _command_input.text.is_empty():
					_move_prediction(-1)
				else:
					_browse_history(-1)
				get_viewport().set_input_as_handled()
			KEY_DOWN:
				if _has_selectable_predictions() and not _browsing_history and not _command_input.text.is_empty():
					_move_prediction(1)
				else:
					_browse_history(1)
				get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_root_box = VBoxContainer.new()
	_root_box.name = "ConsoleRoot"
	_root_box.anchor_left = 0.0
	_root_box.anchor_top = 0.0
	_root_box.anchor_right = 1.0
	_root_box.anchor_bottom = 0.0
	_root_box.offset_left = 0.0
	_root_box.offset_top = 0.0
	_root_box.offset_right = 0.0
	_root_box.add_theme_constant_override("separation", 0)
	_root_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_root_box)

	var main_panel := PanelContainer.new()
	main_panel.name = "ConsolePanel"
	main_panel.custom_minimum_size = Vector2(0.0, 260.0)
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	main_panel.add_theme_stylebox_override("panel", _flat_box(COL_BG, COL_BORDER, 1, 8))
	_root_box.add_child(main_panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	main_panel.add_child(vbox)

	_log = RichTextLabel.new()
	_log.name = "OutputLog"
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_color_override("default_color", COL_TEXT)
	vbox.add_child(_log)

	var input_frame := PanelContainer.new()
	input_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_frame.add_theme_stylebox_override("panel", _flat_box(COL_BG_INPUT, COL_BORDER, 1, 4))
	vbox.add_child(input_frame)

	var prompt_row := HBoxContainer.new()
	prompt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_row.add_theme_constant_override("separation", 6)
	input_frame.add_child(prompt_row)

	var prompt_label := Label.new()
	prompt_label.text = ">"
	prompt_label.add_theme_color_override("font_color", COL_TEXT_DIM)
	prompt_label.add_theme_font_size_override("font_size", 14)
	prompt_row.add_child(prompt_label)

	var input_stack := Control.new()
	input_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_stack.custom_minimum_size = Vector2(0.0, 24.0)
	prompt_row.add_child(input_stack)

	_ghost_label = Label.new()
	_ghost_label.name = "GhostPrediction"
	_ghost_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ghost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ghost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost_label.clip_text = true
	_ghost_label.add_theme_font_size_override("font_size", 14)
	_ghost_label.add_theme_color_override("font_color", COL_TEXT_GHOST)
	input_stack.add_child(_ghost_label)

	_command_input = LineEdit.new()
	_command_input.name = "CommandInput"
	_command_input.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_command_input.keep_editing_on_text_submit = true
	_command_input.flat = true
	_command_input.add_theme_font_size_override("font_size", 14)
	_command_input.add_theme_color_override("font_color", COL_TEXT)
	_command_input.add_theme_color_override("caret_color", COL_TEXT)
	_command_input.add_theme_color_override("selection_color", Color(0.35, 0.35, 0.35, 0.8))
	_command_input.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_command_input.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_command_input.text_submitted.connect(_on_submitted)
	_command_input.text_changed.connect(_on_text_changed)
	input_stack.add_child(_command_input)

	_pred_panel = PanelContainer.new()
	_pred_panel.name = "PredictionsPanel"
	_pred_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pred_panel.visible = false
	_pred_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_pred_panel.add_theme_stylebox_override("panel", _flat_box(COL_BG_PRED, COL_BORDER, 1, 4))
	_root_box.add_child(_pred_panel)

	_pred_list = VBoxContainer.new()
	_pred_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pred_list.add_theme_constant_override("separation", 1)
	_pred_panel.add_child(_pred_list)


func _on_text_changed(_new_text: String) -> void:
	_browsing_history = false
	_selected_prediction = 0
	_refresh_predictions()


func _on_submitted(text: String) -> void:
	_command_input.clear()
	_refresh_predictions()
	execute(text)
	if _is_open:
		_command_input.grab_focus()


func _browse_history(step: int) -> void:
	if _history.is_empty():
		return
	_browsing_history = true
	_history_index = clampi(_history_index + step, 0, _history.size())
	if _history_index >= _history.size():
		_command_input.text = ""
		_browsing_history = false
	else:
		_command_input.text = _history[_history_index]
	_command_input.caret_column = _command_input.text.length()
	_refresh_predictions()


func _has_selectable_predictions() -> bool:
	for item: Dictionary in _predictions:
		if not String(item.get("insert", "")).is_empty():
			return true
	return false


func _move_prediction(step: int) -> void:
	if _predictions.is_empty():
		return
	_selected_prediction = posmod(_selected_prediction + step, _predictions.size())
	_render_predictions()


func _can_accept_ghost() -> bool:
	if not _has_selectable_predictions():
		return false
	if _command_input.caret_column < _command_input.text.length():
		return false
	return not _ghost_label.text.is_empty()


func _accept_prediction(index: int = -1) -> void:
	if _predictions.is_empty():
		return
	var idx := _selected_prediction if index < 0 else clampi(index, 0, _predictions.size() - 1)
	var insert: String = String(_predictions[idx].get("insert", ""))
	if insert.is_empty():
		return
	var next_text := insert + " " if not insert.ends_with(" ") else insert
	_browsing_history = false
	_command_input.text = next_text
	_command_input.caret_column = next_text.length()
	_selected_prediction = 0
	_refresh_predictions()
	if _is_open:
		_command_input.grab_focus()


func _refresh_predictions() -> void:
	if not is_instance_valid(_pred_panel):
		return
	var text := _command_input.text
	_predictions = registry.predict(text, MAX_PREDICTIONS)
	if _selected_prediction >= _predictions.size():
		_selected_prediction = 0
	_render_predictions()


func _render_predictions() -> void:
	_update_ghost()
	for child: Node in _pred_list.get_children():
		child.queue_free()
	_pred_panel.visible = not _predictions.is_empty()
	if _predictions.is_empty():
		return
	for i: int in range(_predictions.size()):
		var item: Dictionary = _predictions[i]
		var insert: String = String(item.get("insert", ""))
		var label_text: String = String(item.get("label", ""))
		var hint_text: String = String(item.get("hint", ""))
		var selected := i == _selected_prediction and not insert.is_empty()

		var row := Button.new()
		row.flat = false
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0.0, 22.0)
		var bg := COL_BG_PRED_SEL if selected else Color(0.0, 0.0, 0.0, 0.0)
		var row_style := _flat_box(bg, Color(0.0, 0.0, 0.0, 0.0), 0, 4)
		row.add_theme_stylebox_override("normal", row_style)
		row.add_theme_stylebox_override("hover", _flat_box(COL_BG_PRED_SEL, Color(0.0, 0.0, 0.0, 0.0), 0, 4))
		row.add_theme_stylebox_override("pressed", _flat_box(COL_BG_PRED_SEL, Color(0.0, 0.0, 0.0, 0.0), 0, 4))
		row.add_theme_font_size_override("font_size", 13)
		row.add_theme_color_override("font_color", COL_TEXT if selected else COL_TEXT_DIM)
		row.add_theme_color_override("font_hover_color", COL_TEXT)
		row.text = "%-30s  %s" % [label_text, hint_text] if not hint_text.is_empty() else label_text
		if not insert.is_empty():
			row.pressed.connect(_accept_prediction.bind(i))
		else:
			row.disabled = true
			row.add_theme_color_override("font_disabled_color", COL_TEXT_HINT)
		_pred_list.add_child(row)


func _update_ghost() -> void:
	if not is_instance_valid(_ghost_label):
		return
	var text := _command_input.text
	if text.is_empty() or _predictions.is_empty():
		_ghost_label.text = ""
		return
	var insert: String = String(_predictions[_selected_prediction].get("insert", ""))
	if insert.is_empty() or insert.length() <= text.length():
		_ghost_label.text = ""
		return
	if insert.to_lower().begins_with(text.to_lower()):
		_ghost_label.text = text + insert.substr(text.length())
	else:
		_ghost_label.text = ""


func _append_bbcode(bbcode: String) -> void:
	if not is_instance_valid(_log):
		return
	_log.append_text(bbcode + "\n")


static func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


static func _flat_box(bg: Color, border: Color, border_width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(margin)
	return style
