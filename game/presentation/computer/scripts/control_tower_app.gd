extends PanelContainer
## The "Torre de control" dashboard the player is building (GDD 1.1.0 figure 2):
## sidebar, title, four metric cards and seven status cards. It is assembled part by
## part from the received progress. The structure and the texts are the same at every
## tool level; [method set_style] only changes colors.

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
## [label, color] of the status cards.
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

var _style: Dictionary[StringName, Color] = ToolStyles.DASHBOARD_I
## Parts in building order, and whether only the node itself fades (its children
## are parts of their own).
var _parts: Array[Control] = []
var _part_is_frame: Array[bool] = []
var _client_label: Label
var _client_name: String = ""
var _reveal: float = 0.0


func _ready() -> void:
	_build()


## Changes the colors of the dashboard (tool level). Same structure and content.
func set_style(style: Dictionary[StringName, Color]) -> void:
	_style = style
	if is_node_ready():
		_build()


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


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_parts.clear()
	_part_is_frame.clear()
	add_theme_stylebox_override(&"panel", _box(_style[&"background"], 0))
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
	var path := _label("ACME Recobros / Resumen", 18, _style[&"ink_muted"])
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crumbs.add_child(_add_part(path))
	_chip(crumbs, "Acreedor")
	main.add_child(crumbs)
	main.add_child(_build_header())
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override(&"separation", 16)
	main.add_child(metrics)
	for i in METRICS.size():
		metrics.add_child(_metric_card(METRICS[i], _style[&"positive"] if i == POSITIVE_METRIC else _style[&"ink"]))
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
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	var box := _box(_style[&"card"], 0)
	box.border_color = _style[&"line"]
	box.border_width_right = 2
	panel.add_theme_stylebox_override(&"panel", box)
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_right", &"margin_top"]:
		margin.add_theme_constant_override(side, 20)
	panel.add_child(margin)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 14)
	margin.add_child(list)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override(&"separation", 10)
	var logo := PanelContainer.new()
	logo.custom_minimum_size = Vector2(44, 44)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.add_theme_stylebox_override(&"panel", _box(_style[&"brand"], 8))
	var letter := _label("A", 24, Color.WHITE, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(letter)
	brand.add_child(logo)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", -4)
	names.add_child(_label("ACME GROUP", 20, _style[&"brand"], true))
	names.add_child(_label("RECOBROS", 16, _style[&"ink_muted"], true))
	brand.add_child(names)
	list.add_child(_add_part(brand))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	list.add_child(spacer)
	for i in MENU.size():
		var item := PanelContainer.new()
		var style := _box(_style[&"selected"] if i == 0 else Color(0, 0, 0, 0), 10)
		style.content_margin_left = 14
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		item.add_theme_stylebox_override(&"panel", style)
		item.add_child(_label(MENU[i], 22, _style[&"brand"] if i == 0 else _style[&"ink"], i == 0))
		list.add_child(_add_part(item))
	return panel


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override(&"separation", -4)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_add_part(_label("Portal de acreedores", 18, _style[&"ink_muted"])))
	var title := GradientTitle.new()
	title.name = "TowerTitle"
	title.font_size = 42
	title.color_start = _style[&"title_start"]
	title.color_end = _style[&"title_end"]
	titles.add_child(_add_part(title))
	row.add_child(titles)
	_client_label = _chip(row, "")
	# A long client name is cut with an ellipsis instead of pushing the layout.
	_client_label.custom_minimum_size = Vector2(360, 0)
	_client_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_client_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip(row, "Corte 12 de nov de 2026")
	return row


func _metric_card(texts: Array, value_color: Color) -> Control:
	var card := _card(_style[&"card"], _style[&"line"])
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", -2)
	card.add_child(list)
	list.add_child(_add_part(_label(texts[0], 18, _style[&"ink_muted"])))
	list.add_child(_add_part(_label(texts[1], 32, value_color, true)))
	list.add_child(_add_part(_label(texts[2], 18, _style[&"ink_muted"])))
	return _ghosted(card)


func _case_card(title: String, color: Color) -> Control:
	var card := _card(color.lerp(_style[&"card"], 0.85), color)
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 2)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(list)
	list.add_child(_add_part(_label(title, 18, _style[&"ink"], true)))
	list.add_child(_add_part(_label("0", 28, _style[&"ink"], true)))
	list.add_child(_add_part(_label("No hay datos", 18, _style[&"ink_muted"])))
	var button := PanelContainer.new()
	var style := _box(color.darkened(0.45), 6)
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	button.add_theme_stylebox_override(&"panel", style)
	var caption := _label("Ver %s" % title, 18, Color.WHITE, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(caption)
	list.add_child(_add_part(button))
	var holder := _ghosted(card)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return holder


## Wraps a card in an empty outline: what is still missing from the dashboard.
func _ghosted(card: Control) -> Control:
	var ghost := PanelContainer.new()
	var style := _box(Color(0, 0, 0, 0), 12)
	style.border_color = _style[&"ghost"]
	style.set_border_width_all(2)
	ghost.add_theme_stylebox_override(&"panel", style)
	ghost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghost.add_child(card)
	return ghost


func _card(bg: Color, border: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var style := _box(bg, 12)
	style.border_color = border
	style.set_border_width_all(2)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override(&"panel", style)
	_add_part(card, true)
	return card


func _chip(parent: Control, text: String) -> Label:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := _box(_style[&"card"], 18)
	style.border_color = _style[&"line"]
	style.set_border_width_all(2)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	chip.add_theme_stylebox_override(&"panel", style)
	var label := _label(text, 18, _style[&"ink"])
	chip.add_child(label)
	parent.add_child(_add_part(chip))
	return label


func _label(text: String, size_px: int, color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", 0)
	if bold:
		label.theme_type_variation = &"BoldLabel"
	return label


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
