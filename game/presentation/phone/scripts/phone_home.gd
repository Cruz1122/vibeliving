extends Control
## Phone home screen: big clock-style greeting, a "Silenciar" quick toggle and the
## 2x2 grid of app icons. Internal to the phone; the phone root owns the API.

signal app_pressed(app_id: StringName)
signal mute_toggled(muted: bool)

const AppButton = preload("res://game/presentation/phone/scripts/phone_app_button.gd")

var _buttons: Dictionary[StringName, Button] = {}

@onready var _grid: GridContainer = %AppGrid
@onready var _mute: Button = %MuteToggle


func _ready() -> void:
	_mute.toggled.connect(func(on: bool) -> void:
		# Do not change the shown state: the domain answers with set_muted.
		_mute.set_pressed_no_signal(not on)
		mute_toggled.emit(on))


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


func set_muted_shown(muted: bool) -> void:
	_mute.set_pressed_no_signal(muted)
	_mute.text = "Silenciado" if muted else "Silenciar"


func focus_first() -> void:
	if is_visible_in_tree() and not _buttons.is_empty():
		_buttons.values()[0].grab_focus.call_deferred()


func get_app_button(app_id: StringName) -> Button:
	return _buttons.get(app_id)
