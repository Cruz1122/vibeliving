extends Control
## One-time content warning shown before the title screen on the first launch (REL-006).
## It only emits the intent: R1 stores the acknowledgement (a preferences flag) and decides
## when to show the card, so a returning player never sees it again. Enter, Escape, a click
## on the button or ui_accept skip it. Internal to menus/ (mounted by game/app/).

## The player read the card and skipped it. Emitted once per [method set_acknowledged] reset.
signal acknowledged()

## Spanish copy. PROVISIONAL (R5: copy review).
const MESSAGE := "VibeLiving es una sátira completamente ficticia.\n\nIncluye vapeo ficticio, humor sobre la cultura de la inteligencia artificial y referencias paródicas a empresas, marcas y personas que no son reales.\n\nNada de lo que ves es una recomendación, y nada representa a personas ni empresas reales."
const ACCEPT_TEXT := "Entendido"

## Turns off the button juice.
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if is_node_ready():
			_accept.reduce_motion = value

var _answered := false

@onready var _message: Label = %Message
@onready var _accept: Button = %AcceptButton


func _ready() -> void:
	_message.text = MESSAGE
	_accept.text = ACCEPT_TEXT
	_accept.reduce_motion = reduce_motion
	_accept.pressed.connect(_acknowledge)
	if visible:
		_grab_focus_if_shown.call_deferred()


## R1 tells the card whether this player already acknowledged it. True hides it for good
## (until set to false again); it emits nothing.
func set_acknowledged(done: bool) -> void:
	_answered = done
	visible = not done
	if not done and is_node_ready():
		_accept.grab_focus()


## True while the card is on screen waiting for the player.
func is_pending() -> bool:
	return visible and not _answered


func _unhandled_input(event: InputEvent) -> void:
	if not is_pending():
		return
	if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel") \
			or (InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back")):
		get_viewport().set_input_as_handled()
		_acknowledge()


## The deferred grab runs after R1 may have hidden the card in the same frame (a player who
## already acknowledged it); a hidden Entendido must not steal the focus from the title.
func _grab_focus_if_shown() -> void:
	if is_visible_in_tree():
		_accept.grab_focus()


func _acknowledge() -> void:
	if _answered:
		return
	_answered = true
	hide()
	acknowledged.emit()
