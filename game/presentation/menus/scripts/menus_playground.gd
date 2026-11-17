extends Control
## Playground for the menus: wires the intents the way R1 would (title -> "game",
## Esc -> pause, Salir -> title, reduce motion -> title animation) and logs every
## intent on screen. Not used by the public scenes.

const MAX_LOG_LINES := 8

var _log_lines: PackedStringArray = []

@onready var _title: Control = $TitleMenu
@onready var _game: Control = $FakeGame
@onready var _pause: Control = $PauseMenu
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_title.start_requested.connect(_on_start)
	_pause.resume_requested.connect(_on_resume)
	_pause.quit_requested.connect(_on_quit)
	_pause.volume_change_requested.connect(func(c: StringName, v: float) -> void:
		_log_intent("volume_change_requested(&\"%s\", %.2f)" % [c, v]))
	_pause.reduce_motion_change_requested.connect(_on_reduce_motion)
	_show_title()


func _unhandled_input(event: InputEvent) -> void:
	if not _game.visible or _pause.visible:
		return
	var wants_pause: bool = event.is_action_pressed(&"ui_cancel")
	if InputMap.has_action(&"pause") and event.is_action_pressed(&"pause"):
		wants_pause = true
	if wants_pause:
		get_viewport().set_input_as_handled()
		_log_intent("(playground) pause")
		_pause.show()


func _on_start() -> void:
	_log_intent("start_requested()")
	_title.hide()
	_game.show()
	_pause.show()


func _on_resume() -> void:
	_log_intent("resume_requested()")
	_pause.hide()


func _on_quit() -> void:
	_log_intent("quit_requested()")
	_show_title()


func _on_reduce_motion(enabled: bool) -> void:
	_log_intent("reduce_motion_change_requested(%s)" % enabled)
	# What R1 would do: forward to every scene with motion (HudStyle.reduce_motion, title...).
	_title.set_reduce_motion(enabled)
	_pause.set_reduce_motion(enabled)


func _show_title() -> void:
	_pause.hide()
	_game.hide()
	_title.show()


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "Intenciones emitidas:\n" + "\n".join(_log_lines)
