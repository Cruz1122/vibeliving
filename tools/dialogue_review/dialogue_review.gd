extends Control
## Dev-only review of every NPC dialogue bank.
##
## Run this scene directly from the editor (F6) or with:
##   godot --path . res://game/presentation/dialogue/review/dialogue_review.tscn
##
## Left: every bank grouped by cast. Right: all six openings and every player
## option with its reply. The arrow keys move through banks and visits; Enter
## opens the same NpcTalkPanel the game uses, so the text can be checked in the
## real widget. This scene never touches the session, the HUD or the world.

const CATALOG: NpcDialogueCatalogData = preload("res://game/content/characters/dialogue/npc_dialogue_catalog.tres")
const TALK_PANEL := preload("res://game/presentation/dialogue/npc_talk_panel.gd")
const THEME: Theme = preload("res://game/presentation/theme/vibeliving_theme.tres")

const ACCENT := Color(0.30, 0.76, 0.35)
const MUTED := Color(0.79, 0.76, 0.85)
const TITLE_SIZE := 34
const BODY_SIZE := 18
const SMALL_SIZE := 15

var _banks: Array[NpcDialogueBankData] = []
var _groups: Dictionary = {}
var _group_order: Array[String] = []
var _bank_buttons: Dictionary = {}
var _selected := 0
var _visit := 0
var _right: VBoxContainer
var _status: Label
var _panel_dim: ColorRect
var _panel: NpcTalkPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = THEME
	_banks = CATALOG.banks
	_build_groups()
	_build_ui()
	_panel_dim = ColorRect.new()
	_panel_dim.color = Color(0.06, 0.04, 0.09, 0.94)
	_panel_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_dim.hide()
	add_child(_panel_dim)
	_panel = TALK_PANEL.new() as NpcTalkPanel
	_panel.name = "NpcTalkPanel"
	add_child(_panel)
	_panel.dismissed.connect(_on_panel_dismissed)
	_refresh()


func _build_groups() -> void:
	for index in _banks.size():
		var bank := _banks[index]
		var group := _group_for(bank.character_id)
		if not _groups.has(group):
			_groups[group] = []
			_group_order.append(group)
		(_groups[group] as Array).append(index)


func _group_for(character_id: StringName) -> String:
	var id := String(character_id)
	if id.begins_with("client_"):
		return "Clientes"
	if id.begins_with("vendor_"):
		return "Vendedores"
	if id.begins_with("pedestrian_"):
		return "Peatones"
	return "Empleados"


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.11, 0.08, 0.16)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		margin.add_theme_constant_override("margin_%s" % _side_name(side), 28)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var title := Label.new()
	title.text = "Revisión de diálogos · VibeLiving"
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "↑↓ cambia NPC · ←→ cambia visita · Enter abre el panel real · Esc sale · También puedes copiar la banca."
	subtitle.add_theme_font_size_override("font_size", SMALL_SIZE)
	subtitle.add_theme_color_override("font_color", MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(subtitle)

	_status = Label.new()
	_status.text = "Listo. Selecciona una banca para revisar todo el contenido."
	_status.add_theme_font_size_override("font_size", SMALL_SIZE)
	_status.add_theme_color_override("font_color", MUTED)
	root.add_child(_status)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = 360
	root.add_child(split)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(330.0, 0.0)
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(left_scroll)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	left_scroll.add_child(left)

	for group: String in _group_order:
		var group_label := Label.new()
		group_label.text = group.to_upper()
		group_label.add_theme_font_size_override("font_size", SMALL_SIZE)
		group_label.add_theme_color_override("font_color", MUTED)
		group_label.add_theme_constant_override("outline_size", 0)
		group_label.custom_minimum_size.y = 28.0
		left.add_child(group_label)
		for index: int in _groups[group]:
			var bank := _banks[index]
			var button := Button.new()
			button.text = "  " + bank.display_name
			button.tooltip_text = String(bank.character_id)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.toggle_mode = true
			button.custom_minimum_size.y = 34.0
			button.add_theme_font_size_override("font_size", BODY_SIZE)
			button.pressed.connect(_select_bank.bind(index))
			left.add_child(button)
			_bank_buttons[index] = button

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(right_scroll)

	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 10)
	right_scroll.add_child(_right)


func _side_name(side: int) -> String:
	match side:
		SIDE_LEFT:
			return "left"
		SIDE_TOP:
			return "top"
		SIDE_RIGHT:
			return "right"
		_:
			return "bottom"


func _select_bank(index: int) -> void:
	if index < 0 or index >= _banks.size():
		return
	_selected = index
	_visit = 0
	_refresh.call_deferred()


func _change_visit(delta: int) -> void:
	var bank := _banks[_selected]
	if bank.npc_lines.is_empty():
		return
	_visit = posmod(_visit + delta, bank.npc_lines.size())
	_refresh.call_deferred()


func _refresh() -> void:
	if _right == null:
		return
	for child in _right.get_children():
		_right.remove_child(child)
		child.queue_free()
	for index: int in _bank_buttons:
		(_bank_buttons[index] as Button).button_pressed = index == _selected

	var bank := _banks[_selected]
	var heading := Label.new()
	heading.text = bank.display_name
	heading.add_theme_font_size_override("font_size", 30)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(heading)

	var meta := Label.new()
	meta.text = "%s · %d aperturas · %d opciones · visita %d de %d" % [
		String(bank.character_id), bank.npc_lines.size(), bank.player_options.size(),
		_visit + 1, maxi(1, bank.npc_lines.size())]
	meta.add_theme_font_size_override("font_size", SMALL_SIZE)
	meta.add_theme_color_override("font_color", MUTED)
	_right.add_child(meta)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	_right.add_child(actions)
	_add_action(actions, "◀ Visita anterior", func() -> void: _change_visit(-1))
	_add_action(actions, "Visita siguiente ▶", func() -> void: _change_visit(1))
	_add_action(actions, "Probar panel real (Enter)", _open_real_panel)
	_add_action(actions, "Copiar banca", _copy_bank)

	_add_section("Aperturas", "La marcada con ▶ es la que verías en esta visita.")
	for index in bank.npc_lines.size():
		_add_line_card(index, bank.npc_lines[index], index == _visit)

	_add_section("Opciones del jugador", "Cada opción termina en la respuesta del NPC.")
	for index in bank.player_options.size():
		_add_option_card(index, bank.player_options[index])

	var prompt := Label.new()
	prompt.text = "Línea rara: la última apertura de cada banca está pensada para aparecer una vez cada seis visitas."
	prompt.add_theme_font_size_override("font_size", SMALL_SIZE)
	prompt.add_theme_color_override("font_color", MUTED)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(prompt)


func _add_section(title: String, hint: String) -> void:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 22)
	_right.add_child(heading)
	var note := Label.new()
	note.text = hint
	note.add_theme_font_size_override("font_size", SMALL_SIZE)
	note.add_theme_color_override("font_color", MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(note)


func _add_line_card(index: int, text: String, current: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(current))
	var label := Label.new()
	label.text = "%s%d. %s" % ["▶ " if current else "   ", index + 1, text]
	label.add_theme_font_size_override("font_size", BODY_SIZE)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", ACCENT if current else Color.WHITE)
	card.add_child(label)
	_right.add_child(card)


func _add_option_card(index: int, option: NpcPlayerOptionData) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(false))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var question := Label.new()
	question.text = "%d. %s" % [index + 1, option.text]
	question.add_theme_font_size_override("font_size", BODY_SIZE)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(question)
	var reply := Label.new()
	reply.text = "NPC: " + option.npc_reply
	reply.add_theme_font_size_override("font_size", SMALL_SIZE)
	reply.add_theme_color_override("font_color", MUTED)
	reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(reply)
	_right.add_child(card)


func _card_style(current: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.30)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	if current:
		style.border_width_left = 4
		style.border_color = ACCENT
	return style


func _add_action(parent: HBoxContainer, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", SMALL_SIZE)
	button.pressed.connect(callback)
	parent.add_child(button)


func _open_real_panel() -> void:
	var bank := _banks[_selected]
	_status.text = "Panel real abierto. Elige una opción con 1–5 o cierra con Esc."
	_panel_dim.show()
	_panel.open_bank(bank, _visit)


func _on_panel_dismissed() -> void:
	_panel_dim.hide()
	_status.text = "Panel cerrado. Puedes seguir revisando o abrir otra banca."


func _copy_bank() -> void:
	DisplayServer.clipboard_set(_bank_text())
	_status.text = "Banca copiada al portapapeles."


func _bank_text() -> String:
	var bank := _banks[_selected]
	var out := "%s (%s)\n\n" % [bank.display_name, String(bank.character_id)]
	for index in bank.npc_lines.size():
		out += "%d. %s\n" % [index + 1, bank.npc_lines[index]]
	out += "\nOpciones:\n"
	for index in bank.player_options.size():
		var option := bank.player_options[index]
		out += "%d. %s\n   NPC: %s\n" % [index + 1, option.text, option.npc_reply]
	return out


func _input(event: InputEvent) -> void:
	if _panel != null and _panel.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var key_event := event as InputEventKey
			var key: Key = key_event.physical_keycode
			if key == KEY_NONE:
				key = key_event.keycode
			if _panel.try_number(key):
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_up"):
		_select_bank(posmod(_selected - 1, _banks.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down"):
		_select_bank(posmod(_selected + 1, _banks.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_left"):
		_change_visit(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_right"):
		_change_visit(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_open_real_panel()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()
