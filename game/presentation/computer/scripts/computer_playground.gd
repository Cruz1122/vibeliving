extends Control
## Playground for the vibecoding screen, inside a SubViewport as it will be on a monitor
## (#20). It plays the role of R1: forwards the attempts to the stub of #117 and the
## answers to the screen.

const ToolStyles = preload("res://game/presentation/computer/scripts/tool_styles.gd")
const MAX_LOG_LINES := 8

var _log_lines: PackedStringArray = []

@onready var _screen: Control = %ComputerScreen
@onready var _stub: Node = %VibecodingStub
@onready var _levels: HBoxContainer = %LevelButtons
@onready var _tool_name: Label = %ToolName
@onready var _viewport: SubViewport = $Monitor/Viewport
@onready var _width: HSlider = %ZoneWidth
@onready var _contract: CheckButton = %Contract
@onready var _session: CheckButton = %Session
@onready var _blocked: CheckButton = %Blocked
@onready var _motion: CheckButton = %ReduceMotion
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_screen.attempt_requested.connect(_on_attempt)
	_screen.computer_close_requested.connect(func() -> void: _log_intent("computer_close_requested()"))
	_screen.feedback_cue_requested.connect(func(cue: StringName) -> void: _log_intent("  sonido: &\"%s\"" % cue))
	_stub.attempt_resolved.connect(_on_attempt_resolved)
	_stub.session_finished.connect(_on_session_finished)
	for i in _levels.get_child_count():
		var button: Button = _levels.get_child(i)
		button.pressed.connect(set_tool_level.bind(i))
	_width.value_changed.connect(_on_width_changed)
	_contract.toggled.connect(_on_contract_toggled)
	_session.toggled.connect(func(on: bool) -> void: _screen.set_session_active(on))
	_blocked.toggled.connect(func(on: bool) -> void: _screen.set_progress_blocked(on))
	_motion.toggled.connect(func(on: bool) -> void: _screen.reduce_motion = on)
	%Restart.pressed.connect(_start)
	_start()


## Level selector I-IV (the playground plays R1 forwarding the tool of R2).
func set_tool_level(level: int) -> void:
	_screen.set_tool_level(level)
	var shown: int = _screen.get_tool_level()
	for i in _levels.get_child_count():
		(_levels.get_child(i) as Button).set_pressed_no_signal(i == shown)
	_tool_name.text = ToolStyles.LEVELS[shown]["name"]


## What a monitor in the 3D world would show: the texture of the SubViewport. Stand-in
## for diegetic_screen.tscn (#20): the same object for the whole life of the viewport.
func get_screen_texture() -> Texture2D:
	return _viewport.get_texture()


func _start() -> void:
	_stub.start()
	_screen.set_contract(&"c1", "CLIENTE S.A.", "Portal de recobros", "viernes 18:00")
	_screen.set_zone(_stub.zone_width)
	_screen.set_zone_center(_stub.zone_center)
	_push_values()
	_screen.set_session_active(false)
	_screen.set_session_active(true)
	_contract.set_pressed_no_signal(true)
	_session.set_pressed_no_signal(true)


func _on_attempt(indicator_position: float) -> void:
	_log_intent("attempt_requested(%.3f)" % indicator_position)
	_stub.attempt(indicator_position)


func _on_attempt_resolved(hit: bool, _work_added: float) -> void:
	_push_values()
	_screen.show_attempt_result(hit)


func _on_session_finished(_reason: StringName) -> void:
	_screen.set_session_active(false, "Proyecto listo: entrégalo desde el celular")
	_session.set_pressed_no_signal(false)


func _on_width_changed(value: float) -> void:
	_stub.zone_width = value
	_screen.set_zone(value)


func _on_contract_toggled(on: bool) -> void:
	if on:
		_start()
	else:
		_screen.clear_contract()
		_session.set_pressed_no_signal(false)


func _push_values() -> void:
	_screen.set_progress(_stub.get_progress())
	_screen.set_quality(_stub.get_quality())


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
