extends Control
## Computer screen: the "Torre de control" app, delivery progress, the active
## contract, the prompt input (mode is swappable) and the delivery button.
## Displays the state it receives and emits intents; it never computes progress,
## quality or whether a delivery is on time.
## Contract: docs/contracts/presentation_computer.md (#12, status: proposed).
## Fixed size so it can also render inside a SubViewport (#20).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The player sent a prompt. [param choice_index] is the option used, or -1.
signal prompt_submitted(text: String, choice_index: int)
## The player pressed "Entregar" while delivery was available.
signal delivery_requested(contract_id: StringName)
## The player wants to leave the computer.
signal computer_close_requested()

## Fixed logical size (16:10, GCD mockup). # PROVISIONAL (R5: screen size)
const SCREEN_SIZE := Vector2(1600, 1000)
const PROMPT_MODES: Array[StringName] = [&"free_text", &"choices", &"button", &"hybrid"]
## Tool look per level (GCD: Optical Studio with Copassanger -> OpenVibe in the
## terminal -> Vibex -> Pointer with Clawd). Only the chrome changes; #18 adds skins.
const TOOLS: Array[Dictionary] = [
	{"name": "Optical Studio", "assistant": "Copassanger", "bar": Color(0.161, 0.31, 0.6)},
	{"name": "OpenVibe", "assistant": "OpenVibe (terminal)", "bar": Color(0.07, 0.07, 0.08)},
	{"name": "Vibex", "assistant": "Vibex", "bar": Color(0.357, 0.247, 0.769)},
	{"name": "Pointer", "assistant": "Clawd", "bar": Color(0.851, 0.467, 0.341)},
]
const HISTORY_SIZE := 4

## Prompt input mode. # PROVISIONAL (R5: prompt mode) — default "hybrid".
@export_enum("free_text", "choices", "button", "hybrid") var prompt_mode: String = "hybrid":
	set(value):
		if not PROMPT_MODES.has(StringName(value)):
			push_warning("ComputerScreen: unknown prompt mode '%s'." % value)
			return
		prompt_mode = value
		_refresh_prompt()
## Seconds of the progress bar animation. # PROVISIONAL (R5: progress animation)
@export var progress_duration: float = 0.35

var _tool_level: int = 0
var _progress: float = 0.0
var _contract_id: StringName = &""
var _delivery_available: bool = false
var _delivery_pending: bool = false
var _prompt_enabled: bool = true
var _choices: PackedStringArray = []
var _chip_index: int = -1
var _history: PackedStringArray = []
var _tween: Tween

@onready var _title_bar: PanelContainer = %TitleBar
@onready var _tool_label: Label = %ToolLabel
@onready var _contract_label: Label = %ContractLabel
@onready var _close_button: Button = %CloseButton
@onready var _app: Control = %ControlTowerApp
@onready var _assistant_label: Label = %AssistantLabel
@onready var _client_label: Label = %ClientLabel
@onready var _title_label: Label = %ContractTitle
@onready var _deadline_label: Label = %DeadlineLabel
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _progress_value: Label = %ProgressValue
@onready var _history_label: Label = %HistoryLabel
@onready var _chips: HFlowContainer = %Chips
@onready var _input_row: Control = %InputRow
@onready var _input: LineEdit = %PromptInput
@onready var _send: Button = %SendButton
@onready var _prompt_button: Button = %PromptButton
@onready var _deliver: Button = %DeliverButton


func _ready() -> void:
	custom_minimum_size = SCREEN_SIZE
	size = SCREEN_SIZE
	_close_button.pressed.connect(func() -> void: computer_close_requested.emit())
	_send.pressed.connect(_submit_text)
	_input.text_submitted.connect(func(_t: String) -> void: _submit_text())
	_input.text_changed.connect(_on_text_changed)
	_prompt_button.pressed.connect(func() -> void: _emit_prompt("", -1))
	_deliver.pressed.connect(_on_deliver_pressed)
	_apply_tool()
	_apply_contract_labels()
	_progress_bar.value = _progress
	_show_progress_label()
	_app.set_reveal(_progress)
	_rebuild_chips()
	_refresh_prompt()
	_refresh_delivery()
	_refresh_history()


# --- State in (contract #12) -------------------------------------------------

## Tool look 0-3 (clamped with a warning). Changes only the chrome.
func set_tool_level(level: int) -> void:
	if level < 0 or level >= TOOLS.size():
		push_warning("ComputerScreen.set_tool_level: %d clamped to 0-3." % level)
	_tool_level = clampi(level, 0, TOOLS.size() - 1)
	if is_node_ready():
		_apply_tool()


func get_tool_level() -> int:
	return _tool_level


## Delivery progress 0.0-1.0, display only. NaN is ignored with a warning.
func set_progress(value: float) -> void:
	if is_nan(value):
		push_warning("ComputerScreen.set_progress: NaN ignored.")
		return
	_progress = clampf(value, 0.0, 1.0)
	if not is_node_ready():
		return
	_show_progress_label()
	_app.set_reveal(_progress)
	if _tween != null:
		_tween.kill()
	if progress_duration <= 0.0 or not is_inside_tree():
		_progress_bar.value = _progress
	else:
		_tween = create_tween()
		_tween.tween_property(_progress_bar, "value", _progress, progress_duration)


## Last accepted target progress.
func get_progress() -> float:
	return _progress


## Active contract shown in the header and the assistant panel.
func set_contract(contract_id: StringName, client_name: String, title: String, deadline_label: String) -> void:
	_contract_id = contract_id
	set_meta(&"contract", [client_name, title, deadline_label])
	_delivery_pending = false
	if is_node_ready():
		_apply_contract_labels()
		_refresh_prompt()
		_refresh_delivery()


## No active contract: prompt input and delivery disabled, idle message shown.
func clear_contract() -> void:
	_contract_id = &""
	remove_meta(&"contract")
	_delivery_pending = false
	_delivery_available = false
	if is_node_ready():
		_apply_contract_labels()
		_refresh_prompt()
		_refresh_delivery()


func get_contract_id() -> StringName:
	return _contract_id


## Enables "Entregar". R2 decides when delivery is allowed.
func set_delivery_available(available: bool) -> void:
	_delivery_available = available
	if not available:
		_delivery_pending = false
	if is_node_ready():
		_refresh_delivery()


## Enables or disables the prompt input (for example while the AI "thinks").
func set_prompt_enabled(enabled: bool) -> void:
	_prompt_enabled = enabled
	if is_node_ready():
		_refresh_prompt()


## Selects the prompt mode: &"free_text", &"choices", &"button" or &"hybrid".
func set_prompt_mode(mode: StringName) -> void:
	prompt_mode = String(mode)


func get_prompt_mode() -> StringName:
	return StringName(prompt_mode)


## Options shown in "choices" and "hybrid" modes.
func set_prompt_choices(choices: PackedStringArray) -> void:
	_choices = choices.duplicate()
	if is_node_ready():
		_rebuild_chips()
		_refresh_prompt()


func is_delivery_pending() -> bool:
	return _delivery_pending


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var wants_back: bool = event.is_action_pressed(&"ui_cancel")
	if InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back"):
		wants_back = true
	if wants_back:
		get_viewport().set_input_as_handled()
		if _input.has_focus():
			_input.release_focus()  # First Esc leaves the text field, the next one closes.
		else:
			computer_close_requested.emit()


# --- Internals ---------------------------------------------------------------

func _can_prompt() -> bool:
	return _prompt_enabled and _contract_id != &""


func _submit_text() -> void:
	var text: String = _input.text.strip_edges()
	if text.is_empty():
		return
	var index: int = _chip_index if _chip_index >= 0 and _chip_index < _choices.size() and _choices[_chip_index] == text else -1
	_emit_prompt(text, index)
	_input.clear()
	_chip_index = -1


func _emit_prompt(text: String, index: int) -> void:
	if not _can_prompt():
		return
	_history.append(text if not text.is_empty() else "(promptear)")
	if _history.size() > HISTORY_SIZE:
		_history = _history.slice(_history.size() - HISTORY_SIZE)
	_refresh_history()
	prompt_submitted.emit(text, index)


func _on_chip_pressed(index: int) -> void:
	if prompt_mode == "choices":
		_emit_prompt(_choices[index], index)
	else:
		_input.text = _choices[index]
		_input.caret_column = _input.text.length()
		_chip_index = index
		_input.grab_focus()


func _on_text_changed(_text: String) -> void:
	if _chip_index >= 0 and (_chip_index >= _choices.size() or _input.text != _choices[_chip_index]):
		_chip_index = -1


func _on_deliver_pressed() -> void:
	if not _delivery_available or _contract_id == &"" or _delivery_pending:
		return
	_delivery_pending = true
	_refresh_delivery()
	delivery_requested.emit(_contract_id)


func _apply_tool() -> void:
	var tool: Dictionary = TOOLS[_tool_level]
	_tool_label.text = "%s · %s" % [tool["name"], tool["assistant"]]
	_assistant_label.text = tool["assistant"]
	var box := StyleBoxFlat.new()
	box.bg_color = tool["bar"]
	box.corner_radius_top_left = 14
	box.corner_radius_top_right = 14
	box.content_margin_left = 24
	box.content_margin_right = 12
	_title_bar.add_theme_stylebox_override(&"panel", box)


func _apply_contract_labels() -> void:
	if _contract_id == &"":
		_contract_label.text = "Sin contrato activo"
		_client_label.text = "Sin contrato"
		_title_label.text = "Acepta un contrato en Crews para empezar."
		_deadline_label.text = ""
		_app.set_client("")
		return
	var info: Array = get_meta(&"contract", ["", "", ""])
	var client: String = info[0] if not String(info[0]).is_empty() else "—"
	_contract_label.text = "%s — %s" % [client, info[1]]
	_client_label.text = client
	_title_label.text = info[1]
	_deadline_label.text = "Entrega: %s" % info[2] if not String(info[2]).is_empty() else ""
	_app.set_client(client)


func _show_progress_label() -> void:
	_progress_value.text = "%d%%" % roundi(_progress * 100.0)


func _rebuild_chips() -> void:
	for child in _chips.get_children():
		child.queue_free()
		_chips.remove_child(child)
	for i in _choices.size():
		var chip := _make_chip(_choices[i])
		chip.pressed.connect(_on_chip_pressed.bind(i))
		_chips.add_child(chip)
	if _choices.is_empty():
		var empty := _make_chip("Sin opciones")
		empty.name = "NoChoices"
		empty.disabled = true
		_chips.add_child(empty)


func _make_chip(text: String) -> Button:
	var chip := Button.new()
	chip.text = text
	chip.add_theme_font_size_override(&"font_size", 20)
	chip.add_theme_color_override(&"font_disabled_color", Palette.TEXT_MUTED)
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(18)
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		match state:
			&"normal":
				box.bg_color = Palette.PANEL_BORDER
			&"hover", &"pressed":
				box.bg_color = Palette.RUMINATION
			&"disabled":
				box.bg_color = Color(Palette.PANEL_BORDER, 0.5)
			&"focus":
				box.draw_center = false
				box.border_color = Palette.BRAND_YELLOW
				box.set_border_width_all(3)
		chip.add_theme_stylebox_override(state, box)
	return chip


func _refresh_prompt() -> void:
	if not is_node_ready():
		return
	var can: bool = _can_prompt()
	var uses_text: bool = prompt_mode == "free_text" or prompt_mode == "hybrid"
	var uses_chips: bool = prompt_mode == "choices" or prompt_mode == "hybrid"
	_input_row.visible = uses_text
	# Hybrid without options hides the chips; "choices" shows a disabled "Sin opciones".
	_chips.visible = uses_chips and (prompt_mode == "choices" or not _choices.is_empty())
	_prompt_button.visible = prompt_mode == "button"
	_input.editable = can
	_send.disabled = not can
	_prompt_button.disabled = not can
	for chip in _chips.get_children():
		(chip as Button).disabled = not can or chip.name == &"NoChoices"
	_input.placeholder_text = "Escribe tu prompt…" if can else "Entrada deshabilitada"


func _refresh_delivery() -> void:
	_deliver.disabled = not _delivery_available or _contract_id == &"" or _delivery_pending
	_deliver.text = "Entregando…" if _delivery_pending else "Entregar"


func _refresh_history() -> void:
	if _history.is_empty():
		_history_label.text = "Aún no has enviado prompts."
	else:
		_history_label.text = "\n".join(_history.duplicate())
