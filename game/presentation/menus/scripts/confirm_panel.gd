extends Control
## Modal yes/no question in the menu style. It only emits the answer; whoever opens
## it decides what the answer means. Cancelar is the default answer, so a repeated
## Enter never accepts anything. Internal to menus/ (used by title_menu.tscn).

## The player accepted. Emitted once per open().
signal accepted()
## The player cancelled (button, ui_cancel or ui_back). Emitted once per open().
signal cancelled()

## Turns off the entrance and the button juice.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_apply_reduce_motion()

var _open_tween: Tween

@onready var _panel: Control = %Panel
@onready var _header: Control = %Header
@onready var _message: Label = %Message
@onready var _accept: Button = %AcceptButton
@onready var _cancel: Button = %CancelButton


func _ready() -> void:
	_accept.pressed.connect(_answer.bind(true))
	_cancel.pressed.connect(_answer.bind(false))
	_apply_reduce_motion()


## Shows the question and selects Cancelar.
func open(message: String, accept_text: String) -> void:
	_message.text = message
	_accept.text = accept_text
	show()
	_cancel.grab_focus()
	if _open_tween != null:
		_open_tween.kill()
	_panel.scale = Vector2.ONE
	if reduce_motion:
		return
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.86, 0.86)
	_open_tween = create_tween()
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Hides the question without answering it.
func close() -> void:
	hide()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_answer(false)
	elif event.is_action_pressed(&"ui_accept"):
		# Buttons leave ui_accept unhandled: stop it here so it never reaches the menu
		# behind, and select the safe answer when none is selected.
		get_viewport().set_input_as_handled()
		if not _accept.has_focus() and not _cancel.has_focus():
			_cancel.grab_focus()


func _answer(yes: bool) -> void:
	if not visible:
		return
	hide()
	if yes:
		accepted.emit()
	else:
		cancelled.emit()


func _apply_reduce_motion() -> void:
	_header.reduce_motion = reduce_motion
	_accept.reduce_motion = reduce_motion
	_cancel.reduce_motion = reduce_motion
