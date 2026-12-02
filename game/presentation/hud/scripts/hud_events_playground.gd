extends Control
## Playground for #189 on the HUD: the four unexpected events (CON-026) and the panel
## that E opens on an employee (EMP-007), driven by hud_events_stub.gd as R1 would wire
## it. No dependency on game/gameplay/ or game/core/.

const MAX_LOG_LINES := 3

var _log_lines: PackedStringArray = []

@onready var _hud: Control = $Hud
@onready var _stub: Node = $EventsStub
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_stub.logged.connect(_log_intent)
	_stub.bind_hud(_hud)
	_hud.set_balance(2340)
	_hud.set_time(13, 20)
	for bar in [[&"dopamine", 0.55], [&"sleep", 0.3], [&"stress", 0.45], [&"rumination", 0.7]]:
		_hud.set_bar_value(bar[0], bar[1])
	%AiOutage.pressed.connect(func() -> void: _stub.start_event(&"ai_outage", "Vuelve a las 15:20"))
	%Absence.pressed.connect(func() -> void: _stub.start_event(&"employee_absence", "Iván Restrepo"))
	%Requirements.pressed.connect(func() -> void: _stub.start_event(&"requirements_change"))
	%Connectivity.pressed.connect(func() -> void: _stub.start_event(&"connectivity", "Vuelve a las 14:20"))
	%EndAll.pressed.connect(func() -> void:
		for event_id in _hud.get_active_events():
			_stub.end_event(event_id))
	%Lock.toggled.connect(_hud.set_day_locked)
	%EmployeeA.pressed.connect(func() -> void: _stub.interact(&"e1"))
	%EmployeeB.pressed.connect(func() -> void: _stub.interact(&"e2"))


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
