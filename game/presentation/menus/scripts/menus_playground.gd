extends Control
## Playground for the menus: wires the intents the way R1 would (title -> exit
## transition -> "game", Esc -> pause, Salir -> title, reduce motion -> title) and
## logs every intent on screen. The "juego en vivo" toggle shows how the title
## looks over the already loaded game. Not used by the public scenes.

const MAX_LOG_LINES := 8
const GameCursor = preload("res://game/presentation/theme/cursor/game_cursor.gd")

var _log_lines: PackedStringArray = []

@onready var _title: Control = $TitleMenu
@onready var _game: Control = $FakeGame
@onready var _pause: Control = $PauseMenu
@onready var _log: Label = %IntentLog
@onready var _live: CheckButton = %LiveGameToggle
@onready var _save_status: OptionButton = %SaveStatusSelector


func _ready() -> void:
	GameCursor.apply()  # What R1 would do once at startup.
	_title.start_requested.connect(_on_start.bind("start_requested()"))
	_title.new_game_requested.connect(_on_start.bind("new_game_requested()"))
	_title.continue_requested.connect(_on_start.bind("continue_requested()"))
	_title.exit_transition_finished.connect(_on_exit_finished)
	_pause.resume_requested.connect(_on_resume)
	_pause.quit_requested.connect(_on_quit)
	_title.quit_requested.connect(_log_intent.bind("quit_requested() [título]"))
	for menu: Control in [_title, _pause]:
		menu.volume_change_requested.connect(_on_volume)
		menu.mouse_sensitivity_change_requested.connect(_on_setting.bind("mouse_sensitivity"))
		menu.fov_change_requested.connect(_on_setting.bind("fov"))
		menu.subtitles_change_requested.connect(_on_setting.bind("subtitles"))
		menu.ui_scale_change_requested.connect(_on_setting.bind("ui_scale"))
		menu.invert_y_change_requested.connect(_on_setting.bind("invert_y"))
		menu.fullscreen_change_requested.connect(_on_setting.bind("fullscreen"))
		menu.vsync_change_requested.connect(_on_setting.bind("vsync"))
		menu.quality_preset_change_requested.connect(_on_graphics.bind("quality_preset"))
		menu.msaa_change_requested.connect(_on_graphics.bind("msaa"))
		menu.shadow_distance_change_requested.connect(_on_graphics.bind("shadow_distance"))
		menu.shadow_quality_change_requested.connect(_on_graphics.bind("shadow_quality"))
		menu.reduce_motion_change_requested.connect(_on_reduce_motion)
	_live.toggled.connect(_on_live_toggled)
	_save_status.add_item("Guardado: sin estado (R1 no conectado)")
	_save_status.set_item_disabled(0, true)  # The public API cannot go back to it.
	for status: StringName in _title.SAVE_STATUSES:
		_save_status.add_item("Guardado: %s" % status)
	_save_status.select(0)
	_save_status.item_selected.connect(func(index: int) -> void:
		_title.set_save_status(_title.SAVE_STATUSES[index - 1]))
	_show_title()


func _exit_tree() -> void:
	GameCursor.clear()  # Release the cursor textures before the engine shuts down.


func _unhandled_input(event: InputEvent) -> void:
	if _title.visible or _pause.visible:
		return
	var wants_pause: bool = event.is_action_pressed(&"ui_cancel")
	if InputMap.has_action(&"pause") and event.is_action_pressed(&"pause"):
		wants_pause = true
	if wants_pause:
		get_viewport().set_input_as_handled()
		_log_intent("(playground) pause")
		_pause.show()


func _on_start(intent: String) -> void:
	_log_intent(intent)
	_live.hide()
	_save_status.hide()
	_game.show()  # What R1 would do: the game is (already) behind the title.


func _on_exit_finished() -> void:
	_log_intent("exit_transition_finished()")
	_title.hide()


func _on_resume() -> void:
	_log_intent("resume_requested()")
	_pause.hide()


func _on_quit() -> void:
	_log_intent("quit_requested()")
	_show_title()


## What R1 would do (#153): apply the value and show it in both options screens.
func _on_volume(channel: StringName, value: float) -> void:
	_log_intent("volume_change_requested(&\"%s\", %.2f)" % [channel, value])
	for menu: Control in [_title, _pause]:
		menu.set_volume(channel, value)


func _on_setting(value: Variant, setting: String) -> void:
	_log_intent("%s_change_requested(%s)" % [setting, value])
	for menu: Control in [_title, _pause]:
		menu.call("set_%s" % setting, value)


## Graphics quality intents: same echo pattern, with numeric or preset payloads.
func _on_graphics(value: Variant, setting: String) -> void:
	_log_intent("%s_change_requested(%s)" % [setting, value])
	for menu: Control in [_title, _pause]:
		menu.call("set_%s" % setting, value)


func _on_reduce_motion(enabled: bool) -> void:
	_log_intent("reduce_motion_change_requested(%s)" % enabled)
	# What R1 would do: forward to every scene with motion (HudStyle.reduce_motion, title...).
	_title.set_reduce_motion(enabled)
	_pause.set_reduce_motion(enabled)


func _on_live_toggled(on: bool) -> void:
	_title.set_background_mode(&"live_game" if on else &"builtin_room")
	_game.visible = on


func _show_title() -> void:
	_pause.hide()
	_game.visible = _live.button_pressed
	_live.show()
	_save_status.show()
	_title.reset_title()


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "Intenciones emitidas:\n" + "\n".join(_log_lines)
