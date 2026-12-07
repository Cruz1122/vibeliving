extends Control

signal closed()
signal quick_item_changed(index: int, product: StringName)
signal place_requested(product: StringName)
signal store_requested(unit: int)

var _items: ItemList
var _details: Label
var _place: Button
var _store: Button
var _slots: Array[OptionButton] = []
var _entries: Array[Dictionary] = []
var _choices: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.055, 0.08, 0.83)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)
	var bar := HBoxContainer.new()
	content.add_child(bar)
	var title := Label.new()
	title.text = "Inventario"
	title.add_theme_font_size_override("font_size", 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var close := Button.new()
	close.text = "Cerrar [I]"
	close.pressed.connect(closed.emit)
	bar.add_child(close)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	content.add_child(columns)
	_items = ItemList.new()
	_items.custom_minimum_size = Vector2(386, 320)
	_items.item_selected.connect(_select_item)
	columns.add_child(_items)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 342
	actions.add_theme_constant_override("separation", 10)
	columns.add_child(actions)
	var quick := Label.new()
	quick.text = "Acceso rápido"
	actions.add_child(quick)
	for index in 4:
		var row := HBoxContainer.new()
		actions.add_child(row)
		var number := Label.new()
		number.text = str(index + 1)
		row.add_child(number)
		var option := OptionButton.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.item_selected.connect(_assign.bind(index))
		row.add_child(option)
		_slots.append(option)
	content.add_child(HSeparator.new())
	_details = Label.new()
	content.add_child(_details)
	var furniture_buttons := HBoxContainer.new()
	content.add_child(furniture_buttons)
	_place = Button.new()
	_place.text = "Colocar en el mundo"
	_place.pressed.connect(_place_selected)
	furniture_buttons.add_child(_place)
	_store = Button.new()
	_store.text = "Guardar en inventario"
	_store.pressed.connect(_store_selected)
	furniture_buttons.add_child(_store)


func configure(entries: Array[Dictionary], choices: Array[Dictionary], equipped: Array[StringName]) -> void:
	var previous := _selection()
	_entries = entries
	_choices = choices
	_items.clear()
	var selected := 0
	for entry in entries:
		_items.add_item(entry["text"])
		if previous.get("product") == entry.get("product") and previous.get("unit") == entry.get("unit"):
			selected = _items.item_count - 1
	if not entries.is_empty():
		_items.select(selected)
	_select_item(selected)
	for index in _slots.size():
		var option := _slots[index]
		option.clear()
		var current := 0
		for choice in choices:
			option.add_item(choice["text"])
			if choice["product"] == equipped[index]:
				current = option.item_count - 1
		option.select(current)


func _selection() -> Dictionary:
	var selected := _items.get_selected_items()
	return _entries[selected[0]] if not selected.is_empty() else {}


func _select_item(_index: int) -> void:
	var entry := _selection()
	_details.text = entry.get("details", "No hay objetos en el inventario.")
	_place.disabled = not entry.get("placeable", false)
	_store.disabled = not entry.has("unit")


func show_status(status: String) -> void:
	_details.text = status


func _assign(choice: int, index: int) -> void:
	quick_item_changed.emit(index, _choices[choice]["product"])


func _place_selected() -> void:
	place_requested.emit(_selection().get("product", &""))


func _store_selected() -> void:
	store_requested.emit(_selection().get("unit", 0))
