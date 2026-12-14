extends Control

const ThemeRes = preload("res://game/presentation/theme/vibeliving_theme.tres")
const JuicyButton = preload("res://game/presentation/menus/scripts/juicy_button.gd")
const TitleLogo = preload("res://game/presentation/menus/scripts/title_logo.gd")
const MenuPanel = preload("res://game/presentation/menus/assets/styles/menu_panel.tres")
const ShapedSlider = preload("res://game/presentation/menus/scripts/shaped_slider.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const ButtonMotion = preload("res://game/presentation/theme/scripts/button_motion.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## The four tiles of the title menu, in the same order and colors as title_menu.tscn.
const TitleIcon = preload("res://game/presentation/menus/scripts/title_icon.gd")
## Computer menu elements stay inside the panel. 0.7 keeps the title, tiles and buttons from spilling out.
const ELEMENT_SCALE := 0.7
## The one promise made about Operaciones. The pay box stays the player's rule (GDD-D1):
## Operaciones only tops up what a box lacks, from company funds, at an Enterprise station.
const OPERATIONS_DUTY_CAPTION := "Operaciones completa con fondos de la empresa lo que falte en las cajas de nómina, en Enterprise."
const TITLE_TILES: Array[Color] = [
	Color(0.435, 0.839, 0.722),
	Color(0.639, 0.533, 0.937),
	Color(0.957, 0.537, 0.29),
	Color(0.239, 0.231, 0.267),
]
## Same four attributes the team cards already name. Shown with the options slider.
const QUALITIES: Array = [
	[&"productivity", "Productividad"],
	[&"social", "Social"],
	[&"discipline", "Disciplina"],
	[&"scrolltok", "ScrollTok"],
]
const TALK_OUTLINE := 6

const MIN_TARGET_HEIGHT := 48.0

signal action_requested(action: StringName, value: Variant)
signal closed

var _content: VBoxContainer
var _feedback: Label
var _panel: PanelContainer
var _margin: MarginContainer
var _layout: VBoxContainer
var _scroll: ScrollContainer
var _close_button: Button
var _deposit_spin: SpinBox
var _current_employee_key := ""
var _wallet_balance := 0
var _intro: Tween


func _ready() -> void:
	theme = ThemeRes
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	focus_mode = Control.FOCUS_ALL
	var overlay := ColorRect.new()
	overlay.color = Color(0.02, 0.03, 0.05, 0.82)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_panel.add_theme_stylebox_override("panel", MenuPanel)
	center.add_child(_panel)
	_margin = MarginContainer.new()
	UiTokens.margin(_margin, UiTokens.SPACE_5)
	_panel.add_child(_margin)
	_layout = VBoxContainer.new()
	_layout.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_margin.add_child(_layout)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_layout.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", UiTokens.SPACE_3)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", UiTokens.SPACE_2)
	_layout.add_child(footer)
	_feedback = Label.new()
	_feedback.theme_type_variation = &"MutedLabel"
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_feedback)
	_close_button = JuicyButton.new()
	_close_button.text = "Cerrar"
	_close_button.secondary = true
	_close_button.custom_minimum_size.y = 64
	_close_button.add_theme_font_size_override("font_size", 24)
	_close_button.pressed.connect(close_dialog)
	footer.add_child(_close_button)
	set_process_unhandled_key_input(true)


func show_employee(employee: Dictionary, projects: Array[Dictionary], box_balance: int, wallet_balance: int) -> void:
	var employee_key := str(employee.get("id", employee.get("display_name", "")))
	var initial_deposit := mini(maxi(wallet_balance, 0), maxi(int(employee.get("salary", 0)), 0))
	if visible and _current_employee_key == employee_key and is_instance_valid(_deposit_spin):
		initial_deposit = clampi(int(_deposit_spin.value), 0, maxi(0, wallet_balance))
	_wallet_balance = wallet_balance
	_open()
	_current_employee_key = employee_key
	var view := _viewport_size()
	var panel_w := minf(view.x - float(UiTokens.SPACE_6 * 2), 980.0)
	_panel.clip_contents = false
	_panel.custom_minimum_size = Vector2(panel_w, 0)
	var columns := HBoxContainer.new()
	columns.name = "EmployeeColumns"
	columns.alignment = BoxContainer.ALIGNMENT_BEGIN
	columns.add_theme_constant_override("separation", UiTokens.SPACE_5)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(columns)
	var worker := VBoxContainer.new()
	worker.name = "WorkerColumn"
	worker.custom_minimum_size.x = panel_w * 0.38
	worker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	worker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	worker.add_theme_constant_override("separation", UiTokens.SPACE_4)
	columns.add_child(worker)
	var inner_w := (panel_w - float(UiTokens.SPACE_5 * 2 + UiTokens.SPACE_5)) * 0.42
	_mount_worker(worker, employee, inner_w)
	var jobs := VBoxContainer.new()
	jobs.name = "JobsColumn"
	jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	jobs.add_theme_constant_override("separation", UiTokens.SPACE_4)
	columns.add_child(jobs)
	_mount_jobs(jobs, employee, projects, box_balance, wallet_balance, inner_w, initial_deposit)
	var need := columns.get_combined_minimum_size().y
	var cap := view.y * 0.72
	# Only the overflow scrolls. A short crew fits the panel, with no empty band.
	_scroll.custom_minimum_size.y = cap if need > cap else 0.0
	_focus_first_actionable.call_deferred()


func show_computer(station_name: String, tool_entries: Array[Dictionary], reason: String = "", wallet_balance: int = 0, can_watch := false, worker_name: String = "") -> void:
	_wallet_balance = wallet_balance
	_open()
	_current_employee_key = ""
	var view := _viewport_size()
	# Size from available viewport width so 4 columns with readable copy and >=48 px targets fit inside.
	var max_panel_w := maxf(view.x - float(UiTokens.SPACE_6 * 2), 640.0)
	var panel_w := minf(max_panel_w, maxf(view.x * 0.78, 960.0))
	var gap := float(UiTokens.SPACE_3)
	var inner_w := panel_w - float(UiTokens.SPACE_5 * 2)
	var count := maxi(tool_entries.size(), 1)
	var slot := (inner_w - gap * float(count - 1)) / float(count)
	var tile := clampf(minf(slot * 0.56, view.y * 0.2), 72.0, 148.0)
	_panel.clip_contents = true
	_panel.custom_minimum_size = Vector2(panel_w, 0)
	_scroll.custom_minimum_size.y = 0
	var spark_pad := 88.0 * ELEMENT_SCALE
	var logo := _heading(station_name, maxf(inner_w - spark_pad * 2.0, inner_w * 0.5), true)
	var enter_text := _watch_button_label(worker_name, reason) if can_watch else "¡VIVE CODEAR!"
	# One entry. An occupied station opens the existing watch path; any other block only disables the button.
	var enter := _action_button(enter_text, &"watch_work" if can_watch else &"vibecode", null, not reason.is_empty() and not can_watch, reason, true)
	enter.custom_minimum_size.y = maxf(64.0, 108.0 * ELEMENT_SCALE)
	enter.add_theme_font_size_override("font_size", int(48.0 * ELEMENT_SCALE))
	_content.add_child(enter)
	if not reason.is_empty():
		set_feedback(reason)
	var columns := HBoxContainer.new()
	columns.name = "ToolColumns"
	columns.add_theme_constant_override("separation", int(gap))
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(columns)
	var icons: Array[Control] = []
	for entry in tool_entries:
		var column := _tool_column(entry, tile)
		columns.add_child(column)
		icons.append(column.get_node("TitleIcon"))
	var need: float = _content.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(need, view.y * 0.78)
	_play_intro(logo, icons)
	_focus_first_actionable.call_deferred()


func set_feedback(text: String) -> void:
	_feedback.text = text


func _viewport_size() -> Vector2:
	var size := get_viewport_rect().size
	if size.x < 64.0 or size.y < 64.0:
		return Vector2(1920, 1080)
	return size


func _open() -> void:
	if _intro != null:
		_intro.kill()
		_intro = null
	_deposit_spin = null
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_feedback.text = ""
	_scroll.custom_minimum_size.y = 0
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	visible = true


func _focus_first_actionable() -> void:
	if not visible or not is_inside_tree():
		return
	for node: Node in _content.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.visible and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus()
			return
	if is_instance_valid(_close_button) and _close_button.visible and not _close_button.disabled:
		_close_button.grab_focus()


func _watch_button_label(worker_name: String, reason: String) -> String:
	var name_text := worker_name.strip_edges()
	if name_text.is_empty():
		var marker := reason.find(" está trabajando")
		if marker > 0:
			name_text = reason.left(marker).strip_edges()
	return "Ver a %s trabajar" % name_text if not name_text.is_empty() else "Ver trabajar"


func _heading(text: String, max_width: float, lively: bool) -> Control:
	var logo: Control = TitleLogo.new()
	logo.name = "TitleLogo"
	logo.first_word = text
	logo.second_word = ""
	logo.font_size = int(84.0 * ELEMENT_SCALE) if lively else 48
	logo.arc_degrees = 8.0
	logo.outline_size = int(12.0 * ELEMENT_SCALE) if lively else 6
	logo.depth = 8.0 * ELEMENT_SCALE if lively else 3.0
	logo.wave_height = 7.0 * ELEMENT_SCALE if lively else 0.0
	logo.show_sparks = lively
	logo.shine_period = 2.2 if lively else 0.0
	logo.reduce_motion = not lively
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(logo)
	_fit_logo(logo, max_width)
	return logo


## Shrinks the title until it stays inside [param max_width]. The logo sizes itself from its text.
func _fit_logo(logo: Control, max_width: float) -> void:
	var guard := 0
	while logo.get_combined_minimum_size().x > max_width and logo.font_size > 28 and guard < 16:
		var width: float = maxf(logo.get_combined_minimum_size().x, 1.0)
		logo.font_size = maxi(28, int(logo.font_size * max_width / width))
		logo.outline_size = maxi(4, int(logo.font_size * 0.14))
		logo.depth = maxf(2.0, logo.font_size * 0.08)
		logo.first_word = logo.first_word
		guard += 1


## Same entrance as the title menu: the word drops in, then each tile pops.
func _play_intro(logo: Control, icons: Array[Control]) -> void:
	logo.pivot_offset = logo.size * 0.5
	logo.scale = Vector2(0.7, 0.7)
	for icon in icons:
		icon.pop = 0.0
	_intro = create_tween()
	_intro.set_parallel(true)
	_intro.tween_property(logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in icons.size():
		_intro.tween_property(icons[i], "pop", 1.0, 0.45).set_delay(0.18 + i * 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Left side: the worker's portrait, the menu title with their name, and the
## qualities on the same slider the options menu uses. The title stays inside
## its layout box: sparks and the arch draw outside it and ate the padding.
func _mount_worker(column: VBoxContainer, employee: Dictionary, title_width: float) -> void:
	var portrait: Variant = employee.get("portrait")
	# SPACE_6 * 6. The bust is the left column's hero; the box is a multiple of the scale.
	var preview_size := float(UiTokens.SPACE_6 * 6)
	var holder := MarginContainer.new()
	# The logo outline draws above its box. This margin keeps the name off the bust.
	holder.add_theme_constant_override("margin_bottom", UiTokens.SPACE_4)
	if portrait is Texture2D:
		var frame := TextureRect.new()
		frame.name = "WorkerPreview"
		frame.texture = portrait
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.custom_minimum_size = Vector2(preview_size, preview_size)
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var center := CenterContainer.new()
		center.add_child(frame)
		holder.add_child(center)
	else:
		var icon: Control = TitleIcon.new()
		icon.name = "WorkerPreview"
		icon.kind = TitleIcon.Kind.ROBOT if employee.get("role") == "development" else TitleIcon.Kind.SPARKLE
		icon.tile_color = TITLE_TILES[0] if employee.get("role") == "development" else TITLE_TILES[1]
		icon.custom_minimum_size = Vector2(preview_size, preview_size)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var center := CenterContainer.new()
		center.add_child(icon)
		holder.add_child(center)
	column.add_child(holder)
	# TitleLogo draws the two words back to back. The space has to live in the first word.
	var display_name := str(employee.get("display_name", "Sin nombre"))
	var words := display_name.split(" ", false, 1)
	var second := ""
	var first := display_name
	if words.size() > 1:
		first = words[0] + " "
		second = words[1]
	_heading_in(column, first, title_width, true, second)
	column.add_child(_talk_line("%s · %s" % [_role_name(str(employee.get("role", ""))), _status_name(str(employee.get("status", "")))], UiTokens.BODY))
	column.add_child(_talk_line("Salario: %s / día" % CurrencyFormat.format(int(employee.get("salary", 0))), UiTokens.CAPTION))
	if employee.has("hint") and not str(employee["hint"]).is_empty():
		column.add_child(_talk_line(str(employee["hint"]), UiTokens.CAPTION))
	var attributes: Variant = employee.get("attributes", {})
	if attributes is Dictionary:
		for quality in QUALITIES:
			if not attributes.has(quality[0]):
				continue
			var block := VBoxContainer.new()
			block.add_theme_constant_override("separation", UiTokens.SPACE_1)
			block.add_child(_talk_line(quality[1], UiTokens.CAPTION))
			var meter: HSlider = ShapedSlider.new()
			meter.name = "Quality_%s" % quality[0]
			meter.min_value = 0
			meter.max_value = 100
			meter.step = 1
			meter.value = clampf(float(attributes[quality[0]]), 0.0, 100.0)
			meter.editable = false
			meter.focus_mode = Control.FOCUS_NONE
			meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meter.custom_minimum_size = Vector2(0, UiTokens.SPACE_6)
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			block.add_child(meter)
			column.add_child(block)


## Right side: encargos as the hexagon answers from a conversation, then payroll.
func _mount_jobs(column: VBoxContainer, employee: Dictionary, projects: Array[Dictionary], box_balance: int, wallet_balance: int, title_width: float, initial_deposit: int) -> void:
	_heading_in(column, "Proyectos" if employee.get("role") == "development" else "Tareas", title_width, false)
	if employee.get("role") == "development":
		var current := str(employee.get("project_title", employee.get("project_id", "Sin asignar")))
		column.add_child(_talk_line("Proyecto actual: %s" % current, UiTokens.CAPTION))
		if employee.has("progress"):
			column.add_child(_talk_line("Progreso: %s" % str(employee["progress"]), UiTokens.CAPTION))
		for project in projects:
			var title := str(project.get("title", "Proyecto"))
			var eta := str(project.get("eta", "ETA sin definir"))
			column.add_child(_talk_option("%s · %s · Asignar" % [title, eta], &"assign_project", StringName(str(project.get("id", ""))), false, "%s · %s" % [title, eta]))
		column.add_child(_talk_option("Desasignar proyecto", &"assign_project", &""))
	else:
		column.add_child(_talk_option("Asignar a Coordinación de equipo", &"assign_duty", &"crews"))
		column.add_child(_talk_line("Coordina reuniones y avisos del equipo en Crews.", UiTokens.CAPTION))
		if employee.get("operations_unlocked", false):
			column.add_child(_talk_option("Asignar a Operaciones", &"assign_duty", &"operations"))
			column.add_child(_talk_line(OPERATIONS_DUTY_CAPTION, UiTokens.CAPTION))
		else:
			column.add_child(_talk_line("Operaciones · requiere Enterprise (expande tu empresa para desbloquear).", UiTokens.CAPTION))
		column.add_child(_talk_option("Sin tarea", &"assign_duty", &""))
		column.add_child(_talk_line("Tarea actual: %s" % _duty_name(str(employee.get("admin_duty", ""))), UiTokens.CAPTION))
	_heading_in(column, "Nómina", title_width, false)
	column.add_child(_talk_line("Caja disponible: %s (paga el salario diario)" % CurrencyFormat.format(box_balance), UiTokens.CAPTION))
	column.add_child(_talk_line("Cartera personal: %s" % CurrencyFormat.format(wallet_balance), UiTokens.CAPTION))
	var deposit := SpinBox.new()
	deposit.min_value = 0
	deposit.max_value = maxi(0, wallet_balance)
	deposit.step = 1
	deposit.value = clampi(initial_deposit, 0, maxi(0, wallet_balance))
	deposit.accessibility_name = "Cantidad para depositar de la cartera a la caja"
	column.add_child(deposit)
	_deposit_spin = deposit
	var deposit_button := _juicy("Depositar", int(deposit.value) <= 0, false)
	deposit.value_changed.connect(func(v: float) -> void: deposit_button.disabled = int(v) <= 0)
	deposit_button.pressed.connect(func() -> void: action_requested.emit(&"deposit", int(deposit.value)))
	column.add_child(deposit_button)


func _heading_in(parent: Node, text: String, max_width: float, lively: bool, second := "") -> Control:
	var logo: Control = TitleLogo.new()
	logo.name = "TitleLogo"
	logo.second_word = second
	logo.first_word = text
	# A shallow arch stays inside the control. Arc 0 blows the radius up and the
	# glyphs collapse to a speck; sparks draw outside the box onto the portrait.
	logo.font_size = UiTokens.TITLE if lively else UiTokens.SUBTITLE
	logo.arc_degrees = 8.0 if lively else 4.0
	logo.outline_size = 4 if lively else 3
	logo.depth = 3.0 if lively else 2.0
	logo.wave_height = 0.0
	logo.show_sparks = false
	logo.shine_period = 0.0
	logo.reduce_motion = true
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(logo)
	_fit_logo(logo, max_width)
	return logo


## Outlined line, the same treatment as a speaker's name in a conversation.
func _talk_line(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", TALK_OUTLINE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## One answer row from the talk overlay: elongated hexagon, shared button motion.
func _talk_option(text: String, action: StringName, value: Variant, disabled := false, shown := "") -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 + UiTokens.SPACE_5)
	button.focus_mode = Control.FOCUS_ALL
	button.clip_text = true
	# The words are the child label. The button text stays for tests, with no pixels.
	button.add_theme_font_size_override("font_size", 1)
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		button.add_theme_color_override(color_name, Color(1, 1, 1, 0))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var shape := QuickShape.new()
	shape.name = "Shape"
	shape.kind = QuickShape.Kind.HEXAGON
	shape.tint = TITLE_TILES[0]
	shape.reduce_motion = true
	shape.spin_direction = 0.0
	shape.elongate = true
	shape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.show_behind_parent = true
	button.add_child(shape)
	var caption := _talk_line(shown if shown != "" else text, UiTokens.CAPTION)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.offset_left = UiTokens.SPACE_6
	caption.offset_right = -UiTokens.SPACE_6
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(caption)
	ButtonMotion.attach(button)
	var accent := TITLE_TILES[0]
	var sync := func() -> void:
		var hot := not button.disabled and (button.is_hovered() or button.has_focus() or button.get_draw_mode() == BaseButton.DRAW_PRESSED)
		shape.selected = hot
		shape.tint = accent.lightened(0.28) if hot else TITLE_TILES[0]
	for sig: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited, button.button_down, button.button_up]:
		sig.connect(sync)
	button.pressed.connect(func() -> void: action_requested.emit(action, value))
	return button


func _line(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)


func _add_action(text: String, action: StringName, value: Variant, disabled := false, tooltip := "") -> void:
	_content.add_child(_action_button(text, action, value, disabled, tooltip))


func _action_button(text: String, action: StringName, value: Variant, disabled := false, tooltip := "", primary := false) -> Button:
	var button := _juicy(text, disabled, primary)
	button.tooltip_text = tooltip
	button.pressed.connect(func() -> void: action_requested.emit(action, value))
	return button


## Same button as the menus. [param primary] is the green action; the rest are the purple ones.
func _juicy(text: String, disabled: bool, primary: bool) -> Button:
	var button: Button = JuicyButton.new()
	button.text = text
	button.secondary = not primary
	button.disabled = disabled
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 84 if primary else 64
	button.add_theme_font_size_override("font_size", 36 if primary else 24)
	return button


func _tool_column(entry: Dictionary, tile: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "ToolColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", UiTokens.SPACE_2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon: Control = TitleIcon.new()
	icon.name = "TitleIcon"
	# Billing tiers are 1-4; the title tiles are robot, sparkle, octopus, code.
	var index := clampi(int(entry.get("tier", 1)) - 1, 0, 3)
	icon.kind = index
	icon.tile_color = TITLE_TILES[index]
	icon.reduce_motion = false
	icon.phase = index * 1.4
	icon.pop = 1.0
	icon.custom_minimum_size = Vector2(tile, tile)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var tool_name := str(entry.get("name", "Herramienta"))
	var effect_text := str(entry.get("effect", ""))
	var price := int(entry.get("price", 0))
	var price_text := "%s / 5 días" % CurrencyFormat.format(price)
	var installed: bool = entry.get("selected", false)
	var available: bool = entry.get("available", true)
	var state := "Disponible"
	var button_text := "Instalar"
	var tooltip := "Instalar %s · %s" % [tool_name, price_text]
	if installed:
		state = "Instalada · día %s" % str(entry.get("renewal_day", "—"))
		button_text = "Instalada"
		tooltip = "INSTALADA · %s · renovación día %s" % [price_text, str(entry.get("renewal_day", "—"))]
	elif not available:
		state = str(entry.get("reason", "No disponible"))
		button_text = "No disponible"
		tooltip = state
		icon.modulate = Color(0.45, 0.45, 0.48)
		icon.reduce_motion = true
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = tool_name
	name_label.theme_type_variation = &"BoldLabel"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size = Vector2(tile, 0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(name_label)
	if not effect_text.is_empty():
		var effect_label := Label.new()
		effect_label.name = "Effect"
		effect_label.text = effect_text
		effect_label.theme_type_variation = &"CaptionLabel"
		effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_label.custom_minimum_size = Vector2(tile, 0)
		effect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(effect_label)
	var price_label := Label.new()
	price_label.name = "Price"
	price_label.text = price_text
	price_label.theme_type_variation = &"CaptionLabel"
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	price_label.custom_minimum_size = Vector2(tile, 0)
	price_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(price_label)
	var status := Label.new()
	status.name = "State"
	status.text = state
	status.theme_type_variation = &"CaptionLabel"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(tile, 0)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(status)
	var install := _action_button(button_text, &"install_tool", int(entry.get("tier", 0)), installed or not available, tooltip, false)
	install.name = "Install"
	install.custom_minimum_size = Vector2(tile, maxf(MIN_TARGET_HEIGHT, 56.0 * ELEMENT_SCALE))
	install.clip_text = true
	column.add_child(install)
	return column


func close_dialog() -> void:
	if visible:
		visible = false
		_current_employee_key = ""
		closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_dialog()
		get_viewport().set_input_as_handled()


func _role_name(role: String) -> String:
	return {"development": "Desarrollo", "administrative": "Administración"}.get(role, role)


func _status_name(status: String) -> String:
	return {"active": "Activo", "inactive": "Inactivo", "available": "Disponible", "busy": "Ocupado"}.get(status, status)


func _duty_name(duty: String) -> String:
	return {"crews": "Coordinación de equipo", "operations": "Operaciones", "meetings": "Reuniones", "": "Sin tarea"}.get(duty, duty)
