extends Control
## Playground for the computer screen. The screen renders inside a SubViewport
## (as it will on a 3D monitor, #20) and the side controls play the role of R1/R2:
## progress and tool level come from sliders; nothing is computed from prompts.

const MAX_LOG_LINES := 8
const MODES: PackedStringArray = ["hybrid", "free_text", "choices", "button"]
const SAMPLE_CHOICES: PackedStringArray = [
	"Haz el login",
	"Arregla el bug sin romper nada",
	"Que se vea más moderno",
]

var _log_lines: PackedStringArray = []

@onready var _screen: Control = %ComputerScreen
@onready var _progress: HSlider = $Controls/List/Progress
@onready var _tool: HSlider = $Controls/List/ToolLevel
@onready var _mode: OptionButton = $Controls/List/Mode
@onready var _delivery: CheckButton = $Controls/List/Delivery
@onready var _contract: CheckButton = $Controls/List/Contract
@onready var _enabled: CheckButton = $Controls/List/PromptEnabled
@onready var _log: Label = %IntentLog


func _ready() -> void:
	for mode in MODES:
		_mode.add_item(mode)
	_screen.set_prompt_choices(SAMPLE_CHOICES)
	_screen.set_contract(&"c1", "CLIENTE S.A.", "Portal de recobros ACME", "viernes 18:00")
	_screen.prompt_submitted.connect(func(text: String, index: int) -> void:
		_log_intent("prompt_submitted(\"%s\", %d)" % [text, index]))
	_screen.delivery_requested.connect(func(id: StringName) -> void:
		_log_intent("delivery_requested(&\"%s\")" % id))
	_screen.computer_close_requested.connect(func() -> void: _log_intent("computer_close_requested()"))
	_progress.value_changed.connect(func(v: float) -> void: _screen.set_progress(v))
	_tool.value_changed.connect(func(v: float) -> void: _screen.set_tool_level(int(v)))
	_mode.item_selected.connect(func(i: int) -> void: _screen.set_prompt_mode(StringName(MODES[i])))
	_delivery.toggled.connect(func(on: bool) -> void: _screen.set_delivery_available(on))
	_enabled.toggled.connect(func(on: bool) -> void: _screen.set_prompt_enabled(on))
	_contract.toggled.connect(_on_contract_toggled)


func _on_contract_toggled(on: bool) -> void:
	if on:
		_screen.set_contract(&"c1", "CLIENTE S.A.", "Portal de recobros ACME", "viernes 18:00")
		_screen.set_delivery_available(_delivery.button_pressed)
	else:
		_screen.clear_contract()


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
