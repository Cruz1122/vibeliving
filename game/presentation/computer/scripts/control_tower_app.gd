extends PanelContainer
## The "Torre de control" dashboard the player is building (GDD 1.1.0 figure 2):
## sidebar, title, four metric cards and seven status cards. It is assembled part by
## part from the received progress. The structure and the texts are the same at every
## tool level; [method set_style] repaints the same nodes (background, corners, badge,
## sparkles).
## Every color comes from the theme palette (team comment of 2/12).

const GradientPanel = preload("res://game/presentation/computer/scripts/gradient_panel.gd")
const GradientTitle = preload("res://game/presentation/computer/scripts/gradient_title.gd")
const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")

## Text sizes (#178). The monitor is also shown at 75 % (SubViewport of the playground
## and the diegetic screen), so the smallest text is BODY: 18 px effective = CAPTION.
const TEXT_SMALL := UiTokens.BODY
## KPI value: the strongest text of a card, well above its label and footnote.
const TEXT_KPI := UiTokens.TITLE
const TEXT_COUNT := UiTokens.SUBTITLE
## Dashboard title: above the KPI values.
const TEXT_TITLE := UiTokens.TITLE + UiTokens.SPACE_1
const SIDEBAR_WIDTH := 272
const LOGO_SIZE := 44
const CLIENT_CHIP_WIDTH := 340

## [title, value, footnote] of the four metric cards (texts of the GDD figure). Amounts go
## through CurrencyFormat like every other price (UX-D2): no "$".
static func metrics() -> Array:
	var zero := CurrencyFormat.format(0)
	return [
		["Cartera total", zero, "Deuda viva %s" % zero],
		["Casos en cartera", "0", "0 activos"],
		["Mora afectada", zero, "Total recaudado"],
		["Efectividad", "0,00 %", "Recaudado sobre la cartera"],
	]
## Metric whose value uses the "positive" color.
const POSITIVE_METRIC := 2
## Labels of the status cards. They are told apart by their label, not by color.
const CASES: PackedStringArray = ["C1", "C2", "C3", "C4", "ILOC", "NUEVO", "RECUPERADO"]
const MENU: PackedStringArray = ["Resumen", "Cartera", "Cargas de base", "ACMIA"]
## Badge next to the title from level III on (GDD VIB-020, figure 2).
const BADGE_TEXT := "AI-Powered"

var _colors: Dictionary[StringName, Color] = ToolStyles.DASHBOARD
var _look: Dictionary = ToolStyles.LOOK_I
## Parts in building order, and whether only the node itself fades (its children
## are parts of their own).
var _parts: Array[Control] = []
var _part_is_frame: Array[bool] = []
## Every styled node and how to paint it: [node, kind].
var _styled: Array = []
## Stacked texts and their base gap: [box, separation]. Some fonts need more air.
var _stacks: Array = []
var _sidebar: PanelContainer
var _title: GradientTitle
var _badge: PanelContainer
var _client_label: Label
var _client_name: String = ""
var _reveal: float = 0.0


func _ready() -> void:
	_build()
	_apply_style()


## Repaints the dashboard with the colors and fills of a tool level (see
## tool_styles.gd). The nodes, texts and built parts stay the same.
func set_style(colors: Dictionary[StringName, Color], look: Dictionary) -> void:
	_colors = colors
	_look = look
	if is_node_ready():
		_apply_style()


## Shows the share of the dashboard that corresponds to [param progress] (0.0-1.0).
## The part being built is translucent, so every increase is visible.
func set_reveal(progress: float) -> void:
	_reveal = clampf(progress, 0.0, 1.0)
	for i in _parts.size():
		var alpha: float = clampf(_reveal * _parts.size() - i, 0.0, 1.0)
		if _part_is_frame[i]:
			_parts[i].self_modulate.a = alpha
		else:
			_parts[i].modulate.a = alpha


## Client name in the header chip ("Acreedor: ...").
func set_client(client_name: String) -> void:
	_client_name = client_name
	if _client_label != null:
		_client_label.text = "Acreedor: %s" % (client_name if not client_name.is_empty() else "—")


func get_part_count() -> int:
	return _parts.size()


## Parts completely built (tests).
func get_revealed_count() -> int:
	var count: int = 0
	for i in _parts.size():
		if _part_alpha(i) >= 0.999:
			count += 1
	return count


## Sum of the visible share of every part (tests).
func get_revealed_amount() -> float:
	var amount: float = 0.0
	for i in _parts.size():
		amount += _part_alpha(i)
	return amount


func _part_alpha(index: int) -> float:
	return _parts[index].self_modulate.a if _part_is_frame[index] else _parts[index].modulate.a


func _add_part(node: Control, is_frame: bool = false) -> Control:
	_parts.append(node)
	_part_is_frame.append(is_frame)
	return node


## Remembers how [param node] is painted. [param kind] is a key of _apply_style.
func _styled_node(node: Node, kind: StringName) -> Node:
	_styled.append([node, kind])
	return node


# --- Building (once) ------------------------------------------------------------

func _build() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	add_child(row)
	row.add_child(_build_sidebar())
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, UiTokens.SPACE_5)
	for side in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, UiTokens.SPACE_3)
	row.add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	margin.add_child(main)
	var crumbs := HBoxContainer.new()
	var path := _label("ACME Recobros / Resumen", TEXT_SMALL, &"bg_ink")
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crumbs.add_child(_add_part(path))
	_chip(crumbs, "Acreedor")
	main.add_child(crumbs)
	main.add_child(_build_header())
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	main.add_child(metrics)
	var cards := metrics()
	for i in cards.size():
		metrics.add_child(_metric_card(cards[i], &"positive" if i == POSITIVE_METRIC else &"ink"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", UiTokens.SPACE_4)
	grid.add_theme_constant_override(&"v_separation", UiTokens.SPACE_3)
	main.add_child(grid)
	for title in CASES:
		grid.add_child(_case_card(title))
	set_client(_client_name)
	set_reveal(_reveal)


func _build_sidebar() -> Control:
	_sidebar = PanelContainer.new()
	_sidebar.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_right", &"margin_top"]:
		margin.add_theme_constant_override(side, UiTokens.SPACE_5)
	_sidebar.add_child(margin)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	margin.add_child(list)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	var logo := PanelContainer.new()
	logo.custom_minimum_size = Vector2(LOGO_SIZE, LOGO_SIZE)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(logo, &"logo")
	var letter := _label("A", UiTokens.BODY, &"logo_ink", true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(letter)
	brand.add_child(logo)
	var names := _stack(0)
	names.add_child(_label("ACME GROUP", TEXT_SMALL, &"side_accent", true))
	names.add_child(_label("RECOBROS", TEXT_SMALL, &"side_muted", true))
	brand.add_child(names)
	list.add_child(_add_part(brand))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, UiTokens.SPACE_2)
	list.add_child(spacer)
	for i in MENU.size():
		var item := PanelContainer.new()
		_styled_node(item, &"menu_selected" if i == 0 else &"menu_item")
		item.add_child(_label(MENU[i], TEXT_SMALL, &"side_accent" if i == 0 else &"side_ink", i == 0))
		list.add_child(_add_part(item))
	return _sidebar


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	var titles := _stack(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_add_part(_label("Portal de acreedores", TEXT_SMALL, &"bg_ink")))
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_title = GradientTitle.new()
	_title.name = "TowerTitle"
	_title.font_size = TEXT_TITLE
	title_row.add_child(_title)
	_badge = PanelContainer.new()
	_badge.name = "Badge"
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(_badge, &"badge")
	_badge.add_child(_label(BADGE_TEXT, TEXT_SMALL, &"badge_ink", true))
	title_row.add_child(_badge)
	titles.add_child(_add_part(title_row))
	row.add_child(titles)
	_client_label = _chip(row, "")
	# A long client name is cut with an ellipsis instead of pushing the layout.
	_client_label.custom_minimum_size = Vector2(CLIENT_CHIP_WIDTH, 0)
	_client_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_client_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip(row, "Corte 12 de nov de 2026")
	return row


func _metric_card(texts: Array, value_role: StringName) -> Control:
	var card := _card(&"card")
	var list := _stack(0)
	card.add_child(list)
	list.add_child(_add_part(_label(texts[0], TEXT_SMALL, &"ink_muted", true)))
	list.add_child(_add_part(_label(texts[1], TEXT_KPI, value_role, true)))
	# The footnote wraps instead of widening the card (the terminal font is wider).
	var note := _label(texts[2], TEXT_SMALL, &"ink_muted")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(_add_part(note))
	return _ghosted(card)


func _case_card(title: String) -> Control:
	var card := _card(&"card")
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(list)
	# Label and count share one line: the count is the strongest text of the card.
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	var name_label := _label(title, TEXT_SMALL, &"ink", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_add_part(name_label))
	head.add_child(_add_part(_label("0", TEXT_COUNT, &"ink", true)))
	list.add_child(head)
	list.add_child(_add_part(_label("No hay datos", TEXT_SMALL, &"ink_muted")))
	var button: GradientPanel = GradientPanel.new()
	button.set_content_margins(0, UiTokens.SPACE_1, 0, UiTokens.SPACE_1)
	_styled_node(button, &"case_button")
	var caption := _label("Ver %s" % title, TEXT_SMALL, &"on_button", true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(caption)
	list.add_child(_add_part(button))
	var holder := _ghosted(card)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return holder


## Wraps a card in an empty outline: what is still missing from the dashboard.
func _ghosted(card: Control) -> Control:
	var ghost := PanelContainer.new()
	_styled_node(ghost, &"ghost")
	ghost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghost.add_child(card)
	return ghost


func _card(kind: StringName) -> PanelContainer:
	var card := PanelContainer.new()
	_styled_node(card, kind)
	_add_part(card, true)
	return card


func _chip(parent: Control, text: String) -> Label:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(chip, &"chip")
	var label := _label(text, TEXT_SMALL, &"ink")
	chip.add_child(label)
	parent.add_child(_add_part(chip))
	return label


func _stack(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	_stacks.append([box, separation])
	return box


## [param role] is the key of the text color in the level colors.
func _label(text: String, size_px: int, role: StringName, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_constant_override(&"outline_size", 0)
	if bold:
		label.theme_type_variation = &"BoldLabel"
		label.add_theme_font_size_override(&"font_size", FontSizes.bold(size_px))
	label.set_meta(&"role", role)
	_styled_node(label, &"text")
	return label


# --- Painting (every level change) ----------------------------------------------

func _apply_style() -> void:
	add_theme_stylebox_override(&"panel", _fill_box(_look["background"]))
	var side_box: StyleBoxFlat = _box(_look["sidebar"], 0)
	side_box.border_color = _colors[&"sidebar_line"]
	side_box.border_width_right = UiTokens.BORDER_THIN
	_sidebar.add_theme_stylebox_override(&"panel", side_box)
	_title.color_start = _colors[&"title_start"]
	_title.color_end = _colors[&"title_end"]
	_title.sparkles = _look["sparkles"]
	for stack: Array in _stacks:
		(stack[0] as VBoxContainer).add_theme_constant_override(&"separation", stack[1] + int(_look["line_gap"]))
	var radius: int = _look["radius"]
	for entry: Array in _styled:
		var node: Control = entry[0]
		match entry[1]:
			&"text":
				node.add_theme_color_override(&"font_color", _colors[node.get_meta(&"role")])
			&"badge":
				node.visible = _look["badge"]
				var badge := _box(_colors[&"badge"], UiTokens.RADIUS_S)
				badge.content_margin_left = UiTokens.SPACE_3
				badge.content_margin_right = UiTokens.SPACE_3
				badge.content_margin_top = UiTokens.SPACE_1
				badge.content_margin_bottom = UiTokens.SPACE_1
				node.add_theme_stylebox_override(&"panel", badge)
			&"logo":
				node.add_theme_stylebox_override(&"panel", _box(_colors[&"brand"], mini(radius, UiTokens.RADIUS_M)))
			&"menu_selected", &"menu_item":
				# Selection: a thin light border, no fill (theme rule of 2/12).
				var item := _box(Color(0, 0, 0, 0), mini(radius, UiTokens.RADIUS_M))
				if entry[1] == &"menu_selected":
					item.border_color = _colors[&"side_selected"]
					item.set_border_width_all(UiTokens.BORDER)
				item.content_margin_left = UiTokens.SPACE_3
				item.content_margin_top = UiTokens.SPACE_2
				item.content_margin_bottom = UiTokens.SPACE_2
				node.add_theme_stylebox_override(&"panel", item)
			&"ghost":
				var ghost := _box(Color(0, 0, 0, 0), radius)
				ghost.border_color = _colors[&"ghost"]
				ghost.set_border_width_all(UiTokens.BORDER)
				node.add_theme_stylebox_override(&"panel", ghost)
			&"card":
				node.add_theme_stylebox_override(&"panel", _card_box(_colors[&"card"], _colors[&"line"]))
			&"case_button":
				# Pill buttons from level III on (the radius is cut at half the height).
				var button: GradientPanel = node
				button.radius_top = 99.0 if radius >= 12 else float(mini(radius, 6))
				button.radius_bottom = button.radius_top
				button.set_fill(PackedColorArray([_colors[&"button"]]))
			&"chip":
				var chip := _box(_colors[&"card"], UiTokens.RADIUS_L if radius >= UiTokens.SPACE_2 else radius)
				chip.border_color = _colors[&"line"]
				chip.set_border_width_all(UiTokens.BORDER_THIN)
				chip.content_margin_left = UiTokens.SPACE_3
				chip.content_margin_right = UiTokens.SPACE_3
				chip.content_margin_top = UiTokens.SPACE_1
				chip.content_margin_bottom = UiTokens.SPACE_1
				node.add_theme_stylebox_override(&"panel", chip)


func _card_box(bg: Color, border: Color) -> StyleBoxFlat:
	var style := _box(bg, _look["radius"])
	style.border_color = border
	style.set_border_width_all(UiTokens.BORDER_THIN)
	style.content_margin_left = UiTokens.SPACE_4
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_3
	style.content_margin_bottom = UiTokens.SPACE_3
	return style


var _gradient_cache: Dictionary[String, GradientTexture2D] = {}


## Plain color for one stop; a soft diagonal gradient texture for more (III, IV).
func _fill_box(stops: Array) -> StyleBox:
	if stops.size() <= 1:
		return _box(stops[0] if not stops.is_empty() else Color.WHITE, 0)
	var parts := PackedStringArray()
	for color: Color in stops:
		parts.append(color.to_html(true))
	var key := ",".join(parts)
	var texture: GradientTexture2D = _gradient_cache.get(key)
	if texture == null:
		var gradient := Gradient.new()
		var offsets := PackedFloat32Array()
		for i in stops.size():
			offsets.append(float(i) / float(stops.size() - 1))
		gradient.offsets = offsets
		gradient.colors = PackedColorArray(stops)
		texture = GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 256
		texture.height = 256
		texture.fill_from = Vector2.ZERO
		texture.fill_to = Vector2.ONE
		_gradient_cache[key] = texture
	var box := StyleBoxTexture.new()
	box.texture = texture
	return box


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
