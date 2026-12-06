extends Node
## Stub of the leisure session rules (#160, R2) for the WasteStation playground: it
## answers the screen's intents after a short delay, as the domain would. It applies no
## dopamine and no time effect. Delete it when #160 arrives.

## A line for the playground's log.
signal logged(text: String)

## Seconds before the stub answers. # PROVISIONAL (stub only)
@export var answer_delay: float = 0.4

var _screen: Control


func bind_screen(screen: Control) -> void:
	_screen = screen
	screen.session_start_requested.connect(_on_start)
	screen.session_end_requested.connect(_on_end)


func _on_start() -> void:
	logged.emit("session_start_requested()")
	await _wait()
	if not is_instance_valid(_screen) or not _screen.is_visible_in_tree() or not _screen.is_start_pending():
		return
	_screen.set_session_active(true)
	logged.emit("(stub) set_session_active(true)")


func _on_end() -> void:
	logged.emit("session_end_requested()")
	_screen.set_session_active(false)
	logged.emit("(stub) set_session_active(false)")


func _wait() -> void:
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
