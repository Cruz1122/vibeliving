extends Control
## Credits and third-party attributions, shown from the title menu without finishing the
## game (AST-033). It only displays what R1 hands it: the contributor entries come from the
## ending script (`credits_entries`: role, handle and area) through [method set_entries].
## The third-party attributions are fixed here because they come from the rights registry
## (docs/qa/rights_and_licenses_registry.md), not from game content.
## Internal to menus/ (used by title_menu.tscn).

## The player left the credits (Volver, ui_cancel or ui_back). Emitted once per open().
signal back_requested()

## Turns off the entrance animation and the button juice.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_apply_reduce_motion()

## Open source components that ship with the game. PROVISIONAL (R5: copy and final list).
const THIRD_PARTY: Array[Dictionary] = [
	{"name": "Godot Engine", "terms": "Licencia MIT, © contribuidores de Godot Engine."},
	{"name": "Fredoka (fuente de los menús)", "terms": "SIL Open Font License 1.1, © The Fredoka Project Authors."},
]
const ENTRY_TEXT_SIZE := 28
const ROLE_TEXT_SIZE := 32
const SECTION_TEXT_SIZE := 36
const ROW_WIDTH := 840.0
## Pixels one ui_up/ui_down press scrolls the list (a held key repeats it).
const SCROLL_STEP := 72


var _entries: Array = []
var _open_tween: Tween

@onready var _panel: Control = %Panel
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _back: Button = %BackButton


func _ready() -> void:
	_back.pressed.connect(_leave)
	_apply_reduce_motion()
	_rebuild()


## Replaces the contributors. Each entry is a Dictionary with `role`, `handle` and `area`;
## anything else is skipped.
func set_entries(entries: Array) -> void:
	_entries.clear()
	for entry: Variant in entries:
		if entry is Dictionary and not str(entry.get("role", "")).strip_edges().is_empty():
			_entries.append(entry)
	if is_node_ready():
		_rebuild()


## Contributors currently listed.
func get_entry_count() -> int:
	return _entries.size()


## Third-party components currently listed.
func get_attribution_count() -> int:
	return THIRD_PARTY.size()


## Shows the credits and selects Volver.
func open() -> void:
	show()
	_back.grab_focus()
	if _open_tween != null:
		_open_tween.kill()
	_panel.scale = Vector2.ONE
	if reduce_motion:
		return
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	_open_tween = create_tween()
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hides the credits without emitting back_requested.
func close() -> void:
	hide()


func is_open() -> bool:
	return visible


## Volver is the only focusable control, so the keyboard and the gamepad scroll the list
## from here (the viewport would otherwise find no neighbour for ui_up/ui_down).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var direction := 0
	var page := false
	if event.is_action_pressed(&"ui_down", true):
		direction = 1
	elif event.is_action_pressed(&"ui_up", true):
		direction = -1
	elif event.is_action_pressed(&"ui_page_down", true):
		direction = 1
		page = true
	elif event.is_action_pressed(&"ui_page_up", true):
		direction = -1
		page = true
	if direction == 0:
		return
	get_viewport().set_input_as_handled()
	var step := int(_scroll.size.y * 0.9) if page else SCROLL_STEP
	_scroll.scroll_vertical = maxi(0, _scroll.scroll_vertical + direction * step)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if visible:
		back_requested.emit()


func _rebuild() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_list.add_child(_text("Equipo", SECTION_TEXT_SIZE, true))
	for entry: Dictionary in _entries:
		var row := VBoxContainer.new()
		row.name = "CreditEntry"
		row.add_theme_constant_override(&"separation", 2)
		row.add_child(_text("%s · %s" % [str(entry.get("role", "")), str(entry.get("handle", ""))], ROLE_TEXT_SIZE, true))
		var area := str(entry.get("area", "")).strip_edges()
		if not area.is_empty():
			row.add_child(_text(area, ENTRY_TEXT_SIZE, false))
		_list.add_child(row)
	_list.add_child(_text("Atribuciones de terceros", SECTION_TEXT_SIZE, true))
	for item in THIRD_PARTY:
		var row := VBoxContainer.new()
		row.name = "Attribution"
		row.add_theme_constant_override(&"separation", 2)
		row.add_child(_text(item["name"], ROLE_TEXT_SIZE, true))
		row.add_child(_text(item["terms"], ENTRY_TEXT_SIZE, false))
		_list.add_child(row)


func _text(text: String, font_size: int, bold: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	if bold:
		label.theme_type_variation = &"BoldLabel"
	return label


func _apply_reduce_motion() -> void:
	_back.reduce_motion = reduce_motion
