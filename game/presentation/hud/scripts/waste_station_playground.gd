extends Control
## Playground for #188: the WasteStation activity with R3's console model, injected
## from game/presentation/_models/ as R1 will inject it from game/world/. Closing the
## activity shows the "world" again with a button that stands for pressing E on the
## placed console. No dependency on game/gameplay/ or game/core/.

const MODEL_PATH := "res://game/presentation/_models/products/waste_station.glb"
const MAX_LOG_LINES := 3

var _log_lines: PackedStringArray = []

@onready var _screen: Control = $WasteStation
@onready var _stub: Node = $SessionStub
@onready var _world: Control = %World
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_stub.logged.connect(_log_intent)
	_stub.bind_screen(_screen)
	_screen.close_requested.connect(_on_close)
	%UseConsole.pressed.connect(_on_use)
	%UseModel.toggled.connect(_inject)
	_inject(%UseModel.button_pressed)
	_world.hide()


func _inject(use_model: bool) -> void:
	var models: Dictionary = {}
	if use_model and ResourceLoader.exists(MODEL_PATH):
		models[&"waste_station"] = load(MODEL_PATH)
	_screen.set_model_library(models)


func _on_close() -> void:
	_log_intent("close_requested()")
	_screen.hide()
	_world.show()
	%UseConsole.grab_focus()


func _on_use() -> void:
	_world.hide()
	_screen.show()
	_log_intent("(world) E sobre la WasteStation")


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
