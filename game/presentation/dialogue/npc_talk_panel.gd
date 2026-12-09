class_name NpcTalkPanel
extends Control
## The talk overlay: the NPC's line in the middle of the view, and the answers under it.
##
## Keys 1–9 pick a choice. After the NPC replies, Esc or Cerrar closes the talk.

signal dismissed

const Library := preload("res://game/presentation/dialogue/npc_dialogue_library.gd")
const KeyCap := preload("res://game/presentation/theme/scripts/key_cap.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")

const LINE_SIZE := 34
const NAME_SIZE := 28
const OPTION_SIZE := 24
const KEY_SIZE := 22
const OUTLINE := 4
const LINE_WRAP := 460.0
const MESSAGE_GAP := 14.0
## The quick-access row occupies the bottom 164 px. The choices sit just above it.
const ABOVE_KEYBINDS := 176.0

var _bank: NpcDialogueBankData
var _answered := false
var _line_box: Control
var _speaker: Label
var _line: Label
var _halo: Control
var _options: VBoxContainer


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
	_halo = Control.new()
	_halo.name = "Halo"
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_box.add_child(_halo)
	var blooms: Array[Dictionary] = [
		{"size": 40, "alpha": 0.12},
		{"size": 88, "alpha": 0.07},
		{"size": 150, "alpha": 0.04},
	]
	for bloom in blooms:
		var plate := Panel.new()
		plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_theme_stylebox_override(&"panel", _halo_style(int(bloom["size"]), float(bloom["alpha"])))
		_halo.add_child(plate)
	_speaker = _line_label(NAME_SIZE)
	_speaker.name = "Speaker"
	_line_box.add_child(_speaker)
	_line = _line_label(LINE_SIZE)
	_line.name = "Line"
	_line_box.add_child(_line)
	_options = VBoxContainer.new()
	_options.name = "Options"
	_options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_options.offset_left = -250.0
	_options.offset_right = 250.0
	_options.offset_bottom = -ABOVE_KEYBINDS
	_options.offset_top = -ABOVE_KEYBINDS - 220.0
	_options.alignment = BoxContainer.ALIGNMENT_END
	_options.add_theme_constant_override(&"separation", 6)
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_options)
	hide()


func open_bank(bank: NpcDialogueBankData, visit: int) -> void:
	_bank = bank
	_answered = false
	_set_line(Library.opening(bank, visit))
	_show_choices()
	show()
	move_to_front()


func dismiss() -> void:
	if not visible:
		return
	hide()
	dismissed.emit()


func _show_choices() -> void:
	_clear_options()
	for index in _bank.player_options.size():
		var choice := _bank.player_options[index]
		var button := _option_button(choice.text, index + 1)
		button.pressed.connect(_choose.bind(index))
		_options.add_child(button)
	_align_options()
	_anchor_message()
	var first := _options.get_child(0) as Button
	if first != null:
		first.grab_focus()


func _show_close() -> void:
	_clear_options()
	var button := _option_button("Cerrar", 0)
	button.pressed.connect(dismiss)
	_options.add_child(button)
	_align_options()
	_anchor_message()
	button.grab_focus()


func _choose(index: int) -> void:
	if _answered or _bank == null:
		return
	_answered = true
	_set_line(Library.reply(_bank, index))
	# The click is still inside the button that emitted pressed. Rebuilding
	# now would free that button mid-signal and lock the window.
	_show_close.call_deferred()


func _clear_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()


func _set_line(text: String) -> void:
	_line.text = text
	_speaker.text = _bank.display_name if _bank != null else ""
	_fit_message()


## The glow sits on the message block, not on each glyph.
func _fit_message() -> void:
	var font := _line.get_theme_font(&"font")
	if font == null:
		font = ThemeDB.fallback_font
	var font_size := _line.get_theme_font_size(&"font_size")
	var measured := font.get_multiline_string_size(_line.text, HORIZONTAL_ALIGNMENT_CENTER, LINE_WRAP, font_size)
	var text_size := Vector2(minf(measured.x, LINE_WRAP), maxf(measured.y, font.get_height(font_size)))
	_line.custom_minimum_size = text_size
	_place(_line, text_size)
	_place(_halo, text_size + Vector2(48.0, 28.0))
	var name_font := _speaker.get_theme_font(&"font")
	if name_font == null:
		name_font = font
	var name_px := _speaker.get_theme_font_size(&"font_size")
	var name_measured := name_font.get_string_size(_speaker.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_px)
	var name_size := Vector2(name_measured.x, maxf(name_measured.y, name_font.get_height(name_px)))
	_speaker.custom_minimum_size = name_size
	_speaker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_speaker.offset_left = -name_size.x * 0.5
	_speaker.offset_right = name_size.x * 0.5
	_speaker.offset_bottom = -text_size.y * 0.5 - 6.0
	_speaker.offset_top = _speaker.offset_bottom - name_size.y
	_anchor_message()


## Drops the name and the line onto the choice stack, clear of the face.
func _anchor_message() -> void:
	if _line_box == null:
		return
	var text_height := _line.custom_minimum_size.y
	var center_from_bottom := ABOVE_KEYBINDS + _options_height() + MESSAGE_GAP + text_height * 0.5
	_line_box.anchor_left = 0.5
	_line_box.anchor_right = 0.5
	_line_box.anchor_top = 1.0
	_line_box.anchor_bottom = 1.0
	_line_box.offset_left = -280.0
	_line_box.offset_right = 280.0
	_line_box.offset_top = -center_from_bottom
	_line_box.offset_bottom = -center_from_bottom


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


func _halo_style(blur: int, alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.shadow_color = Color(0.0, 0.0, 0.0, alpha)
	style.shadow_size = blur
	style.shadow_offset = Vector2.ZERO
	style.set_corner_radius_all(22)
	return style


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
	button.custom_minimum_size = Vector2(_option_width(text, number), 68.0)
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
	if number > 0:
		row.add_child(KeyCap.make(str(number), KEY_SIZE))
	var body := _line_label(OPTION_SIZE)
	body.text = text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body)
	var sync := func() -> void:
		shape.selected = button.is_hovered() or button.has_focus() or button.get_draw_mode() == BaseButton.DRAW_PRESSED
	for sig: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited, button.button_down, button.button_up, button.resized]:
		sig.connect(sync)
	return button


## Every answer shares the widest one's width, and the column's left edge is shared.
func _align_options() -> void:
	var widest := 0.0
	for child in _options.get_children():
		widest = maxf(widest, (child as Control).custom_minimum_size.x)
	if widest <= 0.0:
		return
	for child in _options.get_children():
		var button := child as Control
		button.custom_minimum_size.x = widest
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options.offset_left = -widest * 0.5
	_options.offset_right = widest * 0.5


func _option_width(text: String, number: int) -> float:
	var font := ThemeDB.fallback_font
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, OPTION_SIZE).x
	var key_w := 44.0 if number > 0 else 0.0
	# At least twice the home button, so a short answer is still an elongated hexagon.
	return maxf(text_w + key_w + 56.0, 68.0 * 2.2)


## True when the key is one of 1–9. Picks that option while the choices are up.
func try_number(key: Key) -> bool:
	var index := int(key) - int(KEY_1)
	if index < 0 or index > 8:
		return false
	if not _answered and _bank != null and index < _bank.player_options.size():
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
