extends Control
## Phone home screen, like a normal phone: a "Buscar" bar on top and the app grid.
## Typing filters the apps by name; Enter opens the first match.
## Internal to the phone; the phone root owns the public API.

signal app_pressed(app_id: StringName)

const AppButton = preload("res://game/presentation/phone/scripts/phone_app_button.gd")

var _buttons: Dictionary[StringName, Button] = {}

@onready var _grid: GridContainer = %AppGrid
@onready var _search: LineEdit = %SearchInput


func _ready() -> void:
	_search.text_changed.connect(_apply_filter)
	_search.text_submitted.connect(_open_first_match)


## Creates one icon per app id (called once by the phone).
func build(app_ids: Array[StringName], names: Dictionary[StringName, String]) -> void:
	for app_id in app_ids:
		var button := AppButton.new()
		_grid.add_child(button)
		button.setup(app_id, names[app_id])
		button.pressed.connect(func() -> void: app_pressed.emit(app_id))
		_buttons[app_id] = button


func set_badge(app_id: StringName, count: int) -> void:
	if _buttons.has(app_id):
		_buttons[app_id].badge = count


func get_badge(app_id: StringName) -> int:
	return _buttons[app_id].badge if _buttons.has(app_id) else 0


## Clears the search (called when coming back home).
func reset_search() -> void:
	_search.clear()
	_apply_filter("")


func focus_first() -> void:
	if not is_visible_in_tree():
		return
	for button in _buttons.values():
		if button.visible:
			_focus_later.call_deferred(button)
			return


func get_app_button(app_id: StringName) -> Button:
	return _buttons.get(app_id)


## Apps currently shown by the search filter, in grid order (tests).
func get_visible_apps() -> Array[StringName]:
	var shown: Array[StringName] = []
	for app_id in _buttons:
		if _buttons[app_id].visible:
			shown.append(app_id)
	return shown


func _apply_filter(text: String) -> void:
	var query: String = text.strip_edges().to_lower()
	for button in _buttons.values():
		var display_name: String = button.get_meta(&"display_name", "")
		button.visible = query.is_empty() or display_name.to_lower().contains(query)


func _open_first_match(_text: String) -> void:
	var shown: Array[StringName] = get_visible_apps()
	if not shown.is_empty():
		app_pressed.emit(shown[0])


## Deferred focus that re-checks at execution time: the node may have left the
## tree (an app is freed when the player goes back) before the call runs.
func _focus_later(control: Variant) -> void:  # untyped: it may be freed by now
	if is_instance_valid(control) and control is Control and control.is_inside_tree() and control.is_visible_in_tree():
		(control as Control).grab_focus()
