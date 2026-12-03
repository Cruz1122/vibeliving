extends Node3D
## Isolated test harness for FpsController (#44).
## The overlay is a debug aid for this scene only; it is NOT the HUD (owned by R4).
## `open_phone` (Tab/P) toggles set_input_enabled() to simulate an R4 modal opening/closing.
## `[` / `]` (or `-` / `+`) adjusts mouse_sensitivity live.

const MAX_LOG_LINES: int = 8
const FIRST_LOG_INDEX: int = 0
const SENSITIVITY_STEP: float = 0.0002
const MIN_SENSITIVITY: float = 0.0002
const MAX_SENSITIVITY: float = 0.02
const TRIGGER_FLASH_DURATION: float = 0.25
const NO_FLASH_TIME: float = 0.0

const ACTION_OPEN_PHONE: StringName = &"open_phone"
const WILDCARD_PATTERN: String = "*"
const EMPTY_TYPE_FILTER: String = ""
const LINE_SEPARATOR: String = "\n"

const UNFOCUSED_LABEL: String = "none"
const EMPTY_PROMPT_LABEL: String = ""
const INITIAL_RAY_STATUS: String = "no hit"
const NULL_INTERACTOR_NAME: String = "null"

const CROSSHAIR_IDLE_TEXT: String = "+"
const CROSSHAIR_FOCUSED_TEXT: String = "[ + ]"
const CROSSHAIR_TRIGGERED_TEXT: String = "[ * ]"

const CROSSHAIR_IDLE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.85)
const CROSSHAIR_FOCUSED_COLOR: Color = Color(0.25, 1.0, 0.45, 1.0)
const CROSSHAIR_TRIGGERED_COLOR: Color = Color(1.0, 0.85, 0.2, 1.0)

const HEADER_TITLE: String = "FpsController test (debug overlay, not the HUD)"
const HEADER_CONTROLS: String = "WASD move | mouse/arrows look | E/LMB interact | Esc release mouse, click capture | Tab/P toggle input | [ / ] sensitivity"
const INTENTS_DIVIDER: String = "--- intents ---"
const LOG_PREFIX: String = "[fps_controller_test] "

const FOCUS_TEXT_TEMPLATE: String = "%s [%s] \"%s\""
const PROMPT_TEXT_TEMPLATE: String = "[E / Click] %s (%s)"
const RAY_NO_HIT_TEMPLATE: String = "no hit (reach %.1f m)"
const RAY_INTERACTABLE_HIT_TEMPLATE: String = "hit %s (WorldInteractable: %s) @ %.2f m / %.1f m"
const RAY_GEOMETRY_HIT_TEMPLATE: String = "hit %s (non-interactable) @ %.2f m / %.1f m"
const STATUS_LINE_TEMPLATE: String = "input_enabled: %s | mouse_sensitivity: %.4f"
const RAY_LINE_TEMPLATE: String = "RayCast3D: %s"
const FOCUSED_LINE_TEMPLATE: String = "Focused: %s"
const MODAL_LOG_TEMPLATE: String = "simulated modal -> input_enabled = %s"
const SENSITIVITY_LOG_TEMPLATE: String = "mouse_sensitivity = %.4f"
const FOCUSED_LOG_TEMPLATE: String = "interactable_focused(%s, %s, \"%s\")"
const UNFOCUSED_LOG_TEMPLATE: String = "interactable_unfocused(%s)"
const REQUESTED_LOG_TEMPLATE: String = "interaction_requested(%s, %s)"
const TRIGGERED_LOG_TEMPLATE: String = "interaction_triggered(%s, %s, %s)"

var _focus_text: String = UNFOCUSED_LABEL
var _prompt_text: String = EMPTY_PROMPT_LABEL
var _ray_status: String = INITIAL_RAY_STATUS
var _last_triggered_flash: float = NO_FLASH_TIME
var _log_lines: PackedStringArray = []

@onready var _controller: FpsController = $FpsController
@onready var _interaction_ray: RayCast3D = $FpsController/Head/Camera3D/InteractionRay
@onready var _debug_label: Label = $DebugOverlay/DebugLabel
@onready var _crosshair: Label = $DebugOverlay/Crosshair
@onready var _prompt_label: Label = $DebugOverlay/PromptLabel


func _ready() -> void:
	_controller.interactable_focused.connect(_on_interactable_focused)
	_controller.interactable_unfocused.connect(_on_interactable_unfocused)
	_controller.interaction_triggered.connect(_on_interaction_triggered)
	for node in find_children(WILDCARD_PATTERN, EMPTY_TYPE_FILTER, true, false):
		if node is WorldInteractable:
			(node as WorldInteractable).interaction_requested.connect(_on_interaction_requested)
	_refresh_overlay()


func _process(delta: float) -> void:
	if _last_triggered_flash > NO_FLASH_TIME:
		_last_triggered_flash = maxf(NO_FLASH_TIME, _last_triggered_flash - delta)
	_update_ray_status()
	_refresh_overlay()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION_OPEN_PHONE):
		_controller.set_input_enabled(not _controller.input_enabled)
		_log(MODAL_LOG_TEMPLATE % _controller.input_enabled)
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key_event := event as InputEventKey
		if key_event.keycode in [KEY_BRACKETLEFT, KEY_MINUS, KEY_KP_SUBTRACT]:
			_controller.mouse_sensitivity = clampf(
				_controller.mouse_sensitivity - SENSITIVITY_STEP,
				MIN_SENSITIVITY,
				MAX_SENSITIVITY
			)
			_log(SENSITIVITY_LOG_TEMPLATE % _controller.mouse_sensitivity)
		elif key_event.keycode in [KEY_BRACKETRIGHT, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			_controller.mouse_sensitivity = clampf(
				_controller.mouse_sensitivity + SENSITIVITY_STEP,
				MIN_SENSITIVITY,
				MAX_SENSITIVITY
			)
			_log(SENSITIVITY_LOG_TEMPLATE % _controller.mouse_sensitivity)


func _on_interactable_focused(interactable_id: StringName, interaction_kind: StringName, prompt_text: String) -> void:
	_focus_text = FOCUS_TEXT_TEMPLATE % [interactable_id, interaction_kind, prompt_text]
	_prompt_text = PROMPT_TEXT_TEMPLATE % [prompt_text, interactable_id]
	_log(FOCUSED_LOG_TEMPLATE % [interactable_id, interaction_kind, prompt_text])


func _on_interactable_unfocused(interactable_id: StringName) -> void:
	_focus_text = UNFOCUSED_LABEL
	_prompt_text = EMPTY_PROMPT_LABEL
	_log(UNFOCUSED_LOG_TEMPLATE % interactable_id)


func _on_interaction_requested(interactable_id: StringName, interactor: Node) -> void:
	var interactor_name: String = String(interactor.name) if interactor else NULL_INTERACTOR_NAME
	_log(REQUESTED_LOG_TEMPLATE % [interactable_id, interactor_name])


func _on_interaction_triggered(interactable_id: StringName, interaction_kind: StringName, target: Node) -> void:
	_last_triggered_flash = TRIGGER_FLASH_DURATION
	_log(TRIGGERED_LOG_TEMPLATE % [interactable_id, interaction_kind, target.name])


func _update_ray_status() -> void:
	if not _interaction_ray.is_colliding():
		_ray_status = RAY_NO_HIT_TEMPLATE % _controller.interaction_distance
		return
	var collider: Object = _interaction_ray.get_collider()
	var hit_point: Vector3 = _interaction_ray.get_collision_point()
	var dist: float = _interaction_ray.global_position.distance_to(hit_point)
	var collider_name: String = String((collider as Node).name) if collider is Node else str(collider)
	var interactable: WorldInteractable = WorldInteractable.find_for_collider(collider)
	if interactable != null:
		_ray_status = RAY_INTERACTABLE_HIT_TEMPLATE % [
			collider_name,
			interactable.interactable_id,
			dist,
			_controller.interaction_distance,
		]
	else:
		_ray_status = RAY_GEOMETRY_HIT_TEMPLATE % [
			collider_name,
			dist,
			_controller.interaction_distance,
		]


func _log(line: String) -> void:
	print(LOG_PREFIX, line)
	_log_lines.append(line)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(FIRST_LOG_INDEX)


func _refresh_overlay() -> void:
	if _last_triggered_flash > NO_FLASH_TIME:
		_crosshair.text = CROSSHAIR_TRIGGERED_TEXT
		_crosshair.modulate = CROSSHAIR_TRIGGERED_COLOR
	elif not _prompt_text.is_empty():
		_crosshair.text = CROSSHAIR_FOCUSED_TEXT
		_crosshair.modulate = CROSSHAIR_FOCUSED_COLOR
	else:
		_crosshair.text = CROSSHAIR_IDLE_TEXT
		_crosshair.modulate = CROSSHAIR_IDLE_COLOR
	_prompt_label.text = _prompt_text
	_debug_label.text = LINE_SEPARATOR.join([
		HEADER_TITLE,
		HEADER_CONTROLS,
		STATUS_LINE_TEMPLATE % [_controller.input_enabled, _controller.mouse_sensitivity],
		RAY_LINE_TEMPLATE % _ray_status,
		FOCUSED_LINE_TEMPLATE % _focus_text,
		INTENTS_DIVIDER,
		LINE_SEPARATOR.join(_log_lines),
	])
