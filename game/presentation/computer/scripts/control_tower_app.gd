extends PanelContainer
## The "Torre de control" app the player is building (GCD Figure 2a): a light
## dashboard with a sidebar, the gradient title, four metric cards and the case
## cards. Its CONTENT is the same at every tool level (GCD). As delivery progress
## rises, more widgets appear, so the app visibly "gets built". That mapping is
## cosmetic only: it never feeds back into the game.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const GradientTitle = preload("res://game/presentation/computer/scripts/gradient_title.gd")

const INK := Color(0.122, 0.141, 0.204)        # 1F2434
const INK_MUTED := Color(0.42, 0.447, 0.533)   # 6B7288
const APP_BG := Color(0.957, 0.961, 0.98)      # F4F5FA
const CARD_BG := Color(1, 1, 1)
const LINE := Color(0.875, 0.886, 0.925)       # DFE2EC
const BRAND_BLUE := Color(0.153, 0.31, 0.62)   # 274F9E

## [title, value, footnote] of the four metric cards (placeholder app content).
const METRICS: Array = [
	["Cartera total", "$ 0", "Deuda viva $ 0"],
	["Casos en cartera", "0", "0 activos"],
	["Mora afectada", "$ 0", "Total recaudado"],
	["Efectividad", "0,00 %", "Recaudado sobre la cartera"],
]
## [label, color] of the case cards.
const CASES: Array = [
	["C1", Color(0.298, 0.765, 0.353)],
	["C2", Color(0.31, 0.482, 0.871)],
	["C3", Color(0.961, 0.635, 0.039)],
	["C4", Color(0.941, 0.227, 0.227)],
	["ILOC", Color(0.38, 0.39, 0.45)],
	["NUEVO", Color(0.62, 0.64, 0.7)],
	["RECUPERADO", Color(0.18, 0.64, 0.45)],
]

var _widgets: Array[Control] = []
var _client_chip: Label
var _empty_hint: Label
var _reveal: float = 0.0


func _ready() -> void:
	add_theme_stylebox_override(&"panel", _box(APP_BG, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	add_child(row)
	row.add_child(_build_sidebar())
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 32)
	for side in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	row.add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override(&"separation", 20)
	margin.add_child(main)
	main.add_child(_label("ACME Recobros / Resumen", 18, INK_MUTED))
	main.add_child(_build_header())
	_empty_hint = _label("Aún no hay nada aquí. Escribe un prompt para empezar a construir la app.", 22, INK_MUTED)
	_empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main.add_child(_empty_hint)
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override(&"separation", 16)
	main.add_child(metrics)
	for m in METRICS:
		var card := _metric_card(m[0], m[1], m[2])
		metrics.add_child(card)
		_widgets.append(card)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 16)
	main.add_child(grid)
	for c in CASES:
		var card := _case_card(c[0], c[1])
		grid.add_child(card)
		_widgets.append(card)
	set_reveal(_reveal)


## Cosmetic: shows the first ceil(progress * widget_count) widgets.
func set_reveal(progress: float) -> void:
	_reveal = clampf(progress, 0.0, 1.0)
	if _widgets.is_empty():
		return
	var shown: int = ceili(_reveal * _widgets.size())
	for i in _widgets.size():
		_widgets[i].modulate.a = 1.0 if i < shown else 0.0
	_empty_hint.visible = shown == 0


## Number of dashboard widgets currently shown (tests).
func get_revealed_count() -> int:
	var count: int = 0
	for widget in _widgets:
		if widget.modulate.a > 0.5:
			count += 1
	return count


## Client name in the header chip ("Acreedor: ...").
func set_client(client_name: String) -> void:
	if _client_chip != null:
		_client_chip.text = "Acreedor: %s" % (client_name if not client_name.is_empty() else "—")


func _build_sidebar() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(230, 0)
	var box := _box(CARD_BG, 0)
	box.border_color = LINE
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
	logo.custom_minimum_size = Vector2(36, 36)
	logo.add_theme_stylebox_override(&"panel", _box(BRAND_BLUE, 8))
	var letter := _label("A", 20, Color.WHITE, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(letter)
	brand.add_child(logo)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", -4)
	names.add_child(_label("ACME GROUP", 18, BRAND_BLUE, true))
	names.add_child(_label("RECOBROS", 14, Palette.BRAND_YELLOW.darkened(0.1), true))
	brand.add_child(names)
	list.add_child(brand)
	list.add_child(_spacer(12))
	var items: PackedStringArray = ["Resumen", "Cartera", "Cargas de base", "ACMIA"]
	for i in items.size():
		var item := PanelContainer.new()
		var style := _box(Color(0.886, 0.914, 0.98) if i == 0 else Color(0, 0, 0, 0), 10)
		style.content_margin_left = 14
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		item.add_theme_stylebox_override(&"panel", style)
		item.add_child(_label(items[i], 20, BRAND_BLUE if i == 0 else INK, i == 0))
		list.add_child(item)
	return panel


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override(&"separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(_label("Portal de acreedores", 18, INK_MUTED))
	var title := GradientTitle.new()
	title.name = "TowerTitle"
	title.font_size = 46
	titles.add_child(title)
	row.add_child(titles)
	_client_chip = _chip("Acreedor: —")
	row.add_child(_client_chip.get_parent())
	row.add_child(_chip("Corte 12 de nov de 2026").get_parent())
	return row


func _metric_card(title: String, value: String, foot: String) -> Control:
	var card := _card(CARD_BG, LINE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 2)
	card.add_child(list)
	list.add_child(_label(title, 18, INK_MUTED))
	list.add_child(_label(value, 32, INK, true))
	var foot_label := _label(foot, 16, INK_MUTED)
	foot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(foot_label)
	return card


func _case_card(title: String, color: Color) -> Control:
	var card := _card(color.lerp(Color.WHITE, 0.85), color)
	card.custom_minimum_size = Vector2(0, 138)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.add_theme_constant_override(&"separation", 2)
	card.add_child(list)
	list.add_child(_label(title, 16, color.darkened(0.25), true))
	list.add_child(_label("0", 30, INK, true))
	list.add_child(_label("No hay datos", 16, INK_MUTED))
	var button := PanelContainer.new()
	var style := _box(color, 6)
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	button.add_theme_stylebox_override(&"panel", style)
	var caption := _label("Ver %s" % title, 16, Color.WHITE, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(caption)
	list.add_child(button)
	return card


func _card(bg: Color, border: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var style := _box(bg, 12)
	style.border_color = border
	style.set_border_width_all(2)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	card.add_theme_stylebox_override(&"panel", style)
	return card


func _chip(text: String) -> Label:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := _box(CARD_BG, 18)
	style.border_color = LINE
	style.set_border_width_all(2)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	chip.add_theme_stylebox_override(&"panel", style)
	var label := _label(text, 18, INK)
	chip.add_child(label)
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


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
