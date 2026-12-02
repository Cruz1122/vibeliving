extends PanelContainer
## The "Torre de control" dashboard the player is building (GDD 1.1.0 figure 2):
## sidebar, title, four metric cards and seven status cards. It is assembled part by
## part from the received progress. The structure and the texts are the same at every
## tool level; [method set_style] repaints the same nodes (colors, fills, corners).

const GradientPanel = preload("res://game/presentation/computer/scripts/gradient_panel.gd")
const GradientTitle = preload("res://game/presentation/computer/scripts/gradient_title.gd")
const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")

## [title, value, footnote] of the four metric cards (texts of the GDD figure).
const METRICS: Array = [
	["Cartera total", "$ 0", "Deuda viva $ 0"],
	["Casos en cartera", "0", "0 activos"],
	["Mora afectada", "$ 0", "Total recaudado"],
	["Efectividad", "0,00 %", "Recaudado sobre la cartera"],
]
## Metric whose value uses the "positive" color.
const POSITIVE_METRIC := 2
## [label, color] of the status cards. Same colors at every level: they carry meaning.
const CASES: Array = [
	["C1", Color(0.298, 0.765, 0.353)],
	["C2", Color(0.31, 0.482, 0.871)],
	["C3", Color(0.961, 0.635, 0.039)],
	["C4", Color(0.941, 0.227, 0.227)],
	["ILOC", Color(0.38, 0.39, 0.45)],
	["NUEVO", Color(0.62, 0.64, 0.7)],
	["RECUPERADO", Color(0.18, 0.64, 0.45)],
]
const MENU: PackedStringArray = ["Resumen", "Cartera", "Cargas de base", "ACMIA"]
## Badge next to the title from level III on (GDD VIB-020, figure 2).
const BADGE_TEXT := "AI-Powered"

var _colors: Dictionary[StringName, Color] = ToolStyles.DASHBOARD_I
var _look: Dictionary = ToolStyles.LOOK_I
## Parts in building order, and whether only the node itself fades (its children
## are parts of their own).
var _parts: Array[Control] = []
var _part_is_frame: Array[bool] = []
## Every styled node and how to paint it: [node, kind, case color].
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
func _styled_node(node: Node, kind: StringName, color: Color = Color.WHITE) -> Node:
	_styled.append([node, kind, color])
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
		margin.add_theme_constant_override(side, 32)
	for side in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	row.add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override(&"separation", 12)
	margin.add_child(main)
	var crumbs := HBoxContainer.new()
	var path := _label("ACME Recobros / Resumen", 18, &"bg_ink")
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crumbs.add_child(_add_part(path))
	_chip(crumbs, "Acreedor")
	main.add_child(crumbs)
	main.add_child(_build_header())
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override(&"separation", 16)
	main.add_child(metrics)
	for i in METRICS.size():
		metrics.add_child(_metric_card(METRICS[i], &"positive" if i == POSITIVE_METRIC else &"ink"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 12)
	main.add_child(grid)
	for c in CASES:
		grid.add_child(_case_card(c[0], c[1]))
	set_client(_client_name)
	set_reveal(_reveal)


func _build_sidebar() -> Control:
	_sidebar = PanelContainer.new()
	_sidebar.custom_minimum_size = Vector2(250, 0)
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_right", &"margin_top"]:
		margin.add_theme_constant_override(side, 20)
	_sidebar.add_child(margin)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 14)
	margin.add_child(list)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override(&"separation", 10)
	var logo := PanelContainer.new()
	logo.custom_minimum_size = Vector2(44, 44)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(logo, &"logo")
	var letter := _label("A", 24, &"logo_ink", true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(letter)
	brand.add_child(logo)
	var names := _stack(-4)
	names.add_child(_label("ACME GROUP", 20, &"side_accent", true))
	names.add_child(_label("RECOBROS", 16, &"side_muted", true))
	brand.add_child(names)
	list.add_child(_add_part(brand))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	list.add_child(spacer)
	for i in MENU.size():
		var item := PanelContainer.new()
		_styled_node(item, &"menu_selected" if i == 0 else &"menu_item")
		item.add_child(_label(MENU[i], 22, &"side_accent" if i == 0 else &"side_ink", i == 0))
		list.add_child(_add_part(item))
	return _sidebar


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var titles := _stack(-4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_add_part(_label("Portal de acreedores", 18, &"bg_ink")))
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override(&"separation", 14)
	_title = GradientTitle.new()
	_title.name = "TowerTitle"
	_title.font_size = 42
	title_row.add_child(_title)
	_badge = PanelContainer.new()
	_badge.name = "Badge"
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(_badge, &"badge")
	_badge.add_child(_label(BADGE_TEXT, 16, &"badge_ink", true))
	title_row.add_child(_badge)
	titles.add_child(_add_part(title_row))
	row.add_child(titles)
	_client_label = _chip(row, "")
	# A long client name is cut with an ellipsis instead of pushing the layout.
	_client_label.custom_minimum_size = Vector2(360, 0)
	_client_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_client_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip(row, "Corte 12 de nov de 2026")
	return row


func _metric_card(texts: Array, value_role: StringName) -> Control:
	var card := _card(&"card")
	var list := _stack(-2)
	card.add_child(list)
	list.add_child(_add_part(_label(texts[0], 18, &"ink_muted")))
	list.add_child(_add_part(_label(texts[1], 32, value_role, true)))
	list.add_child(_add_part(_label(texts[2], 18, &"ink_muted")))
	return _ghosted(card)


func _case_card(title: String, color: Color) -> Control:
	var card := _card(&"case_card", color)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 2)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(list)
	list.add_child(_add_part(_label(title, 18, &"ink", true)))
	list.add_child(_add_part(_label("0", 28, &"ink", true)))
	list.add_child(_add_part(_label("No hay datos", 18, &"ink_muted")))
	var button: GradientPanel = GradientPanel.new()
	button.set_content_margins(0, 1, 0, 1)
	_styled_node(button, &"case_button", color)
	var caption := _label("Ver %s" % title, 18, &"on_button", true)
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


func _card(kind: StringName, color: Color = Color.WHITE) -> PanelContainer:
	var card := PanelContainer.new()
	_styled_node(card, kind, color)
	_add_part(card, true)
	return card


func _chip(parent: Control, text: String) -> Label:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_styled_node(chip, &"chip")
	var label := _label(text, 18, &"ink")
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
	label.set_meta(&"role", role)
	_styled_node(label, &"text")
	return label


# --- Painting (every level change) ----------------------------------------------

func _apply_style() -> void:
	add_theme_stylebox_override(&"panel", _fill_box(_look["background"], _look["background_to"]))
	var side_box: StyleBox = _fill_box(_look["sidebar"], Vector2(0, 1))
	if side_box is StyleBoxFlat and _colors[&"sidebar_line"].a > 0.0:
		(side_box as StyleBoxFlat).border_color = _colors[&"sidebar_line"]
		(side_box as StyleBoxFlat).border_width_right = 2
	_sidebar.add_theme_stylebox_override(&"panel", side_box)
	_title.color_start = _colors[&"title_start"]
	_title.color_end = _colors[&"title_end"]
	_title.sparkles = _look["sparkles"]
	for stack: Array in _stacks:
		(stack[0] as VBoxContainer).add_theme_constant_override(&"separation", stack[1] + int(_look["line_gap"]))
	var radius: int = _look["radius"]
	for entry: Array in _styled:
		var node: Control = entry[0]
		var color: Color = entry[2]
		match entry[1]:
			&"text":
				node.add_theme_color_override(&"font_color", _colors[node.get_meta(&"role")])
			&"badge":
				node.visible = _look["badge"]
				var badge := _box(_colors[&"badge"], 6)
				badge.content_margin_left = 10
				badge.content_margin_right = 10
				node.add_theme_stylebox_override(&"panel", badge)
			&"logo":
				node.add_theme_stylebox_override(&"panel", _box(_colors[&"brand"], mini(radius, 10)))
			&"menu_selected", &"menu_item":
				var fill: Color = _colors[&"side_selected"] if entry[1] == &"menu_selected" else Color(0, 0, 0, 0)
				var item := _box(fill, mini(radius, 10))
				item.content_margin_left = 14
				item.content_margin_top = 8
				item.content_margin_bottom = 8
				node.add_theme_stylebox_override(&"panel", item)
			&"ghost":
				var ghost := _box(Color(0, 0, 0, 0), radius)
				ghost.border_color = _colors[&"ghost"]
				ghost.set_border_width_all(2)
				node.add_theme_stylebox_override(&"panel", ghost)
			&"card":
				node.add_theme_stylebox_override(&"panel", _card_box(_colors[&"card"], _colors[&"line"], _look["shadow"]))
			&"case_card":
				var glow: Color = Color(color, 0.75) if _look["case_glow"] else _look["shadow"]
				var border: Color = color.lightened(0.3) if _look["case_glow"] else color
				node.add_theme_stylebox_override(&"panel", _card_box(ToolStyles.case_fill(color, _colors, _look), border, glow))
			&"case_button":
				# Pill buttons from level III on (the radius is cut at half the height).
				var button: GradientPanel = node
				button.radius_top = 99.0 if radius >= 12 else float(mini(radius, 6))
				button.radius_bottom = button.radius_top
				button.set_fill(ToolStyles.button_fill(color, _look), Vector2(1, 0))
			&"chip":
				var chip := _box(_colors[&"card"], 18 if radius >= 8 else radius)
				chip.border_color = _colors[&"line"]
				chip.set_border_width_all(2)
				chip.content_margin_left = 16
				chip.content_margin_right = 16
				chip.content_margin_top = 3
				chip.content_margin_bottom = 3
				node.add_theme_stylebox_override(&"panel", chip)


func _card_box(bg: Color, border: Color, shadow: Color) -> StyleBoxFlat:
	var style := _box(bg, _look["radius"])
	style.border_color = border
	style.set_border_width_all(3 if _look["case_glow"] else 2)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	if shadow.a > 0.0:
		style.shadow_color = shadow
		style.shadow_size = _look["shadow_size"]
	return style


## Plain color for one stop; a gradient texture for more.
func _fill_box(stops: Array, fill_to: Vector2) -> StyleBox:
	if stops.size() <= 1:
		return _box(stops[0] if not stops.is_empty() else Color.WHITE, 0)
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in stops.size():
		offsets.append(float(i) / float(stops.size() - 1))
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(stops)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill_from = Vector2.ZERO
	texture.fill_to = fill_to
	var box := StyleBoxTexture.new()
	box.texture = texture
	return box


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
