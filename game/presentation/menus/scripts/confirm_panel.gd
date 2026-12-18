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

## Widest the header may get: a long title shrinks until it fits over the message.
const TITLE_MAX_WIDTH := 840.0
const TITLE_MIN_FONT := 48

var _open_tween: Tween
## The header the scene opens with (¿Seguro?), shown when a question has no title.
var _default_title: String
var _default_title_size: int

@onready var _panel: Control = %Panel
@onready var _dim: ColorRect = $Dim
@onready var _header: Control = %Header
@onready var _message: Label = %Message
@onready var _detail: Label = %Detail
@onready var _accept: Button = %AcceptButton
@onready var _cancel: Button = %CancelButton


func _ready() -> void:
	_accept.pressed.connect(_answer.bind(true))
	_cancel.pressed.connect(_answer.bind(false))
	_default_title = _header.first_word
	_default_title_size = _header.font_size
	_apply_reduce_motion()


## Makes the accept answer the friendly brand button instead of the coral danger
## glass, for a question whose yes loses nothing (starting the story). Call it before
## the panel enters the tree: the buttons take their look when they become ready.
func make_gentle() -> void:
	assert(not is_inside_tree(), "make_gentle() goes before add_child()")
	(get_node(^"Center/Panel/Margin/Stack/Buttons/AcceptButton") as Button).set(&"danger", false)


## True when the accept answer is the danger one (tests).
func is_accept_danger() -> bool:
	return bool(_accept.get(&"danger"))


## Shows the question and selects the cancel answer. The first sentence of
## [param message] (what is at stake) is the bold line; the rest (what happens)
## goes under it in the calmer detail line. [param cancel_text] renames the cancel
## answer (Cancelar when empty). [param title] replaces the ¿Seguro? header (a long
## one gets a smaller font so it fits).
func open(message: String, accept_text: String, cancel_text := "", title := "") -> void:
	_header.font_size = _default_title_size
	_header.first_word = title if not title.is_empty() else _default_title
	while _header.custom_minimum_size.x > TITLE_MAX_WIDTH and _header.font_size > TITLE_MIN_FONT:
		_header.font_size -= 4
	var parts: PackedStringArray = split_message(message)
	_message.text = parts[0]
	_detail.text = parts[1]
	_detail.visible = not parts[1].is_empty()
	_accept.text = accept_text
	_cancel.text = cancel_text if not cancel_text.is_empty() else "Cancelar"
	show()
	_focus_cancel.call_deferred()
	_cancel.grab_focus()
	# Same entrance as the options: the question pops in with a small bounce over the
	# glass, and the frosted room fades in behind it.
	if _open_tween != null:
		_open_tween.kill()
	var blur := _dim.material as ShaderMaterial
	_panel.scale = Vector2.ONE
	_panel.modulate.a = 1.0
	blur.set_shader_parameter(&"fade", 1.0)
	if reduce_motion:
		return
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.86, 0.86)
	_panel.modulate.a = 0.0
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_open_tween.tween_method(func(v: float) -> void: blur.set_shader_parameter(&"fade", v), 0.0, 1.0, 0.25)


## [headline, detail]: the first sentence and the rest (empty when there is one).
static func split_message(message: String) -> PackedStringArray:
	var text := message.strip_edges()
	for i in text.length() - 1:
		if text[i] in [".", "?", "!"] and text[i + 1] in [" ", "
"]:
			return PackedStringArray([text.substr(0, i + 1), text.substr(i + 1).strip_edges()])
	return PackedStringArray([text, ""])


## The header over the question (¿Seguro? unless open() got a title).
func get_title() -> String:
	return _header.first_word


## The whole question, headline and detail (tests and accessibility).
func get_text() -> String:
	return (_message.text + " " + _detail.text).strip_edges()


## Selects Cancelar again once the panel is laid out (a focus taken in the same frame
## the panel appears can be lost while the menu behind it locks its own focus).
func _focus_cancel() -> void:
	if visible and not _accept.has_focus():
		_cancel.grab_focus()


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
