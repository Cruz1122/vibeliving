class_name NpcTalkPanel
extends Control
## The talk overlay: the NPC's line in the middle of the view, and the answers under it.
##
## Keys 1–3 pick a visible choice and any other number key is left alone. Authored
## follow-up options continue the branch; Esc or Cerrar ends the conversation, and a hint
## on screen says so from the first line.

signal dismissed

const Library := preload("res://game/presentation/dialogue/npc_dialogue_library.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const QuickSlot := preload("res://game/presentation/hud/scripts/hud_quick_slot.gd")

const LINE_SIZE := 24
const NAME_SIZE := 24
const OPTION_SIZE := 16
## A prompt never shows more than three answers at once.
const MAX_CHOICES := 3
const OUTLINE := 8
const MESSAGE_GAP := 12.0
## Five quick-access slots plus the gaps between them. The talk column matches that bar.
const BAR_SLOTS := 5
const BAR_GAP := 8.0
const COLUMN_WIDTH := QuickSlot.SIZE.x * BAR_SLOTS + BAR_GAP * (BAR_SLOTS - 1)
const LINE_WRAP := COLUMN_WIDTH
## The quick-access row occupies the bottom 164 px. The choices sit just above it.
const ABOVE_KEYBINDS := 176.0
const FALLBACK_NAME := Color(0.86, 0.78, 1.0)
const CLOSE_HINT := "Esc para salir"
const HINT_SIZE := 14
const HINT_HEIGHT := 20.0
const HINT_COLOR := Color(1.0, 1.0, 1.0, 0.75)

var _bank: NpcDialogueBankData
var _choices: Array[NpcPlayerOptionData] = []
var _accent := FALLBACK_NAME
var _answered := false
var _warnings: int = 0
var _line_box: Control
var _message_height: float = 0.0
var _speaker: Label
var _hint: Label
var _line: Label
var _options: VBoxContainer
var _raw_text: String = ""


func _ready() -> void:
	# set_anchors_preset alone leaves a Control parented to a CanvasLayer at
	# size 0, so the line sits off the screen and E looks like it did nothing.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	_line_box = Control.new()
	_line_box.name = "LineBox"
	_line_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line_box)
	_hint = _line_label(HINT_SIZE)
	_hint.name = "CloseHint"
	_hint.text = CLOSE_HINT
	_hint.add_theme_color_override(&"font_color", HINT_COLOR)
	_hint.add_theme_constant_override(&"outline_size", OUTLINE / 2)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -COLUMN_WIDTH * 0.5
	_hint.offset_right = COLUMN_WIDTH * 0.5
	_hint.offset_top = 0.0
	_hint.offset_bottom = HINT_HEIGHT
	_line_box.add_child(_hint)
	_speaker = _line_label(NAME_SIZE)
	_speaker.name = "Speaker"
	_line_box.add_child(_speaker)
	_line = _line_label(LINE_SIZE)
	_line.name = "Line"
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL
	_line_box.add_child(_line)
	_options = VBoxContainer.new()
	_options.name = "Options"
	_options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_options.offset_left = -COLUMN_WIDTH * 0.5
	_options.offset_right = COLUMN_WIDTH * 0.5
	_options.offset_bottom = -ABOVE_KEYBINDS
	_options.offset_top = -ABOVE_KEYBINDS - 220.0
	_options.alignment = BoxContainer.ALIGNMENT_END
	_options.add_theme_constant_override(&"separation", 6)
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_options)
	hide()


func open_bank(bank: NpcDialogueBankData, visit: int, accent: Color = FALLBACK_NAME) -> void:
	_bank = bank
	_choices.assign(visit_options(bank, visit) if bank != null else [])
	_accent = readable_name(accent)
	_answered = false
	_set_line(Library.opening(bank, visit))
	_show_choices()
	show()
	move_to_front()


## The answers offered on [param visit]: a bank that fits shows them all, in order. A longer
## one turns MAX_CHOICES at a time, going round, so the next visits offer the rest.
static func visit_options(bank: NpcDialogueBankData, visit: int) -> Array[NpcPlayerOptionData]:
	var count := bank.player_options.size()
	if count <= MAX_CHOICES:
		return bank.player_options.duplicate()
	var indices: Array[int] = []
	for step in MAX_CHOICES:
		indices.append(posmod(visit * MAX_CHOICES + step, count))
	indices.sort()  # the writing keeps its order: a goodbye stays last
	var offered: Array[NpcPlayerOptionData] = []
	for index: int in indices:
		offered.append(bank.player_options[index])
	return offered


## Warnings pushed so far (tests).
func get_warning_count() -> int:
	return _warnings


func _warn(message: String) -> void:
	_warnings += 1
	push_warning(message)


## Lifts a dark garment so the name still reads on the world.
static func readable_name(color: Color) -> Color:
	var ink := color
	ink.a = 1.0
	if ink.get_luminance() < 0.45:
		ink = ink.lightened(0.4)
	return ink


func dismiss() -> void:
	if not visible:
		return
	hide()
	dismissed.emit()


func _show_choices(include_close: bool = false) -> void:
	_clear_options()
	for index in mini(MAX_CHOICES, _choices.size()):
		var choice := _choices[index]
		var button := _option_button(choice.text, index + 1)
		button.pressed.connect(_choose.bind(index))
		_options.add_child(button)
	if include_close:
		var close := _option_button("Cerrar", 0)
		close.pressed.connect(dismiss)
		_options.add_child(close)
	_align_options()
	_anchor_message()


func _choose(index: int) -> void:
	if _answered or _bank == null or index < 0 or index >= _choices.size():
		return
	_answered = true
	var choice := _choices[index]
	_set_line(choice.npc_reply)
	_choices.assign(choice.follow_up_options)
	if _choices.size() > MAX_CHOICES:  # follow-ups do not turn: the rest would be lost
		_warn("NpcTalkPanel: '%s' has %d follow-up options but only the first %d are shown." % [choice.text, _choices.size(), MAX_CHOICES])
	# The click is still inside the button that emitted pressed. Rebuilding
	# now would free that button mid-signal and lock the window.
	_show_followup_choices.call_deferred()


func _show_followup_choices() -> void:
	if not visible or _bank == null:
		return
	if _choices.is_empty():
		_show_close()
		return
	_answered = false
	_show_choices(true)


func _show_close() -> void:
	_clear_options()
	var button := _option_button("Cerrar", 0)
	button.pressed.connect(dismiss)
	_options.add_child(button)
	_align_options()
	_anchor_message()


func _clear_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()


func _set_line(text: String) -> void:
	_raw_text = text
	_speaker.text = _bank.display_name if _bank != null else ""
	_speaker.add_theme_color_override(&"font_color", _accent)
	_fit_message()


## The glow sits on the message block, not on each glyph.
func _fit_message() -> void:
	var font := _line.get_theme_font(&"font")
	if font == null:
		font = ThemeDB.fallback_font
	var font_size := _line.get_theme_font_size(&"font_size")
	_line.text = _raw_text
	# Justified at the same width as the answer rows: every full row ends at
	# the button edge instead of wrapping to a narrower column.
	var measured := font.get_multiline_string_size(_line.text, HORIZONTAL_ALIGNMENT_LEFT, LINE_WRAP, font_size)
	var text_size := Vector2(LINE_WRAP, maxf(measured.y, font.get_height(font_size)))
	_line.custom_minimum_size = text_size
	var name_font := _speaker.get_theme_font(&"font")
	if name_font == null:
		name_font = font
	var name_px := _speaker.get_theme_font_size(&"font_size")
	var name_measured := name_font.get_string_size(_speaker.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px)
	var name_size := Vector2(minf(name_measured.x, LINE_WRAP), maxf(name_measured.y, name_font.get_height(name_px)))
	_speaker.custom_minimum_size = name_size
	var top := HINT_HEIGHT + 6.0
	_speaker.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_speaker.offset_left = -name_size.x * 0.5
	_speaker.offset_right = name_size.x * 0.5
	_speaker.offset_top = top
	_speaker.offset_bottom = top + name_size.y
	var line_top := top + name_size.y + 6.0
	_line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_line.offset_left = -text_size.x * 0.5
	_line.offset_right = text_size.x * 0.5
	_line.offset_top = line_top
	_line.offset_bottom = line_top + text_size.y
	_message_height = line_top + text_size.y + 14.0
	_anchor_message()


## Drops the name and the line onto the choice stack, clear of the face.
func _anchor_message() -> void:
	if _line_box == null:
		return
	var bottom := -(ABOVE_KEYBINDS + _options_height() + MESSAGE_GAP)
	_line_box.anchor_left = 0.5
	_line_box.anchor_right = 0.5
	_line_box.anchor_top = 1.0
	_line_box.anchor_bottom = 1.0
	_line_box.offset_left = -COLUMN_WIDTH * 0.5
	_line_box.offset_right = COLUMN_WIDTH * 0.5
	_line_box.offset_bottom = bottom
	_line_box.offset_top = bottom - _message_height


func _options_height() -> float:
	if _options == null:
		return 0.0
	var height := 0.0
	var count := _options.get_child_count()
	for child in _options.get_children():
		height += (child as Control).get_combined_minimum_size().y
	if count > 1:
		height += float(count - 1) * float(_options.get_theme_constant(&"separation"))
	return height


func _place(control: Control, size: Vector2) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	control.offset_left = -size.x * 0.5
	control.offset_right = size.x * 0.5
	control.offset_top = -size.y * 0.5
	control.offset_bottom = size.y * 0.5


func _line_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Color.WHITE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _option_button(text: String, number: int) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Same height as the home button (68). Width follows the words, so the hexagon's sides run long.
	button.custom_minimum_size = Vector2(COLUMN_WIDTH, 42.0)
	button.text = ""
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var shape := QuickShape.new()
	shape.name = "Shape"
	shape.kind = QuickShape.Kind.HEXAGON
	shape.tint = QuickShape.NEUTRAL
	shape.reduce_motion = true
	shape.spin_direction = 0.0
	shape.elongate = true
	shape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.show_behind_parent = true
	button.add_child(shape)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 28.0
	row.offset_right = -28.0
	row.offset_top = 4.0
	row.offset_bottom = -4.0
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var body := _line_label(OPTION_SIZE)
	body.text = text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body)
	var motion := preload("res://game/presentation/theme/scripts/button_motion.gd").new()
	motion.name = "Motion"
	button.add_child(motion)
	var sync := func() -> void:
		var hot := button.is_hovered() or button.has_focus() or button.get_draw_mode() == BaseButton.DRAW_PRESSED
		_hover_answer(shape, hot)
	for sig: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited, button.button_down, button.button_up]:
		sig.connect(sync)
	return button


## The glass takes the speaker's color and the shared button motion lifts it.
func _hover_answer(shape: Control, hot: bool) -> void:
	shape.selected = hot
	if shape.has_meta(&"hover_tween"):
		(shape.get_meta(&"hover_tween") as Tween).kill()
	if not shape.is_inside_tree():
		shape.tint = _hover_tint(hot)
		return
	var tween := shape.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	shape.set_meta(&"hover_tween", tween)
	tween.tween_property(shape, ^"tint", _hover_tint(hot), 0.2)


func _hover_tint(hot: bool) -> Color:
	if not hot or _bank == null:
		return QuickShape.NEUTRAL
	return _accent.lightened(0.12)


## Every answer is the quick-access bar's width, sharing one left edge.
func _align_options() -> void:
	for child in _options.get_children():
		var button := child as Control
		button.custom_minimum_size.x = COLUMN_WIDTH
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options.offset_left = -COLUMN_WIDTH * 0.5
	_options.offset_right = COLUMN_WIDTH * 0.5
	_options.offset_top = -ABOVE_KEYBINDS - _options_height()


## True only when the key picked an option that exists. Every other key, number or not, is
## left for the caller so it never disappears silently.
func try_number(key: Key) -> bool:
	var index := int(key) - int(KEY_1)
	if index < 0 or _answered or _bank == null or index >= mini(MAX_CHOICES, _choices.size()):
		return false
	_choose(index)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _bank == null:
		return
	if event.is_action_pressed(&"ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key_event := event as InputEventKey
	var key := key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	if try_number(key):
		get_viewport().set_input_as_handled()
