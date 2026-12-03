extends Control
## Tutorial playground: the help over a stand-in of the game (low-poly room of the
## title screen, HUD, phone) driven by the R1 stand-in (stubs/tutorial_flow_stub.gd).
## The buttons fire the game events R1 will send; "Recorrido automático" plays the
## day so it can be recorded as a demo. F1 hides the side panel.
## Nothing here is game logic: the stand-ins only give the help something to point at.

const TextsStub = preload("res://game/presentation/tutorial/stubs/tutorial_texts_stub.gd")
const MAX_LOG_LINES: int = 8
## 3D boxes of the title room (menus/scripts/title_room.gd) used as world targets:
## [center, size]. Stand-ins for the real laptop and bed of game/world (R3).
const DESK_BOX: Array[Vector3] = [Vector3(2.6, 1.35, -3.3), Vector3(1.5, 1.0, 0.9)]
const BED_BOX: Array[Vector3] = [Vector3(-2.9, 0.55, -2.4), Vector3(2.0, 0.9, 3.0)]

## [button text, event]: what the game would report to R1 (#110).
const EVENTS: Array = [
	["Partida nueva", &"game_started"],
	["Abrir celular", &"phone_opened"],
	["Cerrar celular", &"phone_closed"],
	["Llega una oferta", &"offer_received"],
	["Aceptar encargo", &"contract_accepted"],
	["Aviso E", &"interact_prompt_shown"],
	["Sentarse (E)", &"interacted"],
	["Primer Enter", &"first_attempt"],
	["Entregar encargo", &"contract_delivered"],
	["Recibir un objeto", &"item_obtained"],
	["Usar el objeto", &"item_used"],
	["Dormir", &"slept"],
]
## [event, seconds to wait before it] of the automatic tour (the demo recording).
const TOUR: Array = [
	[&"game_started", 0.6], [&"phone_opened", 4.5], [&"phone_closed", 4.0],
	[&"offer_received", 1.5], [&"contract_accepted", 4.5], [&"interact_prompt_shown", 1.0],
	[&"interacted", 2.5], [&"first_attempt", 4.5], [&"contract_delivered", 4.5],
	[&"item_obtained", 3.5], [&"item_used", 4.0], [&"slept", 4.5],
]

## Shows the side panel with the event buttons and the intent log.
@export var show_controls: bool = true
## Starts the automatic tour on its own (demo recording).
@export var autoplay: bool = false

var _tour_index: int = -1
var _tour_wait: float = 0.0
var _log_lines: PackedStringArray = []

@onready var _help: Control = $TutorialHelp
@onready var _flow: Node = $TutorialFlowStub
@onready var _viewport: SubViewport = $World/Viewport
@onready var _hud: Control = $Hud
@onready var _quick_access: Control = $QuickAccess
@onready var _prompt: Control = $InteractPrompt
@onready var _phone: Control = $PhoneSlot/Phone
@onready var _phone_slot: Control = $PhoneSlot
@onready var _controls: Control = $Controls
@onready var _buttons: GridContainer = $Controls/Margin/List/Buttons
@onready var _tour_button: Button = $Controls/Margin/List/Tour
@onready var _log: Label = $Controls/Margin/List/Log


func _ready() -> void:
	_help.set_help_texts(TextsStub.entries())
	# Log first, so the lines keep the order in which the view emits.
	for signal_name: StringName in [&"help_shown", &"help_dismissed", &"help_completed", &"help_hidden"]:
		_help.connect(signal_name, func(id: StringName) -> void: _log_intent("%s(%s)" % [signal_name, id]))
	# Wiring R1 will do in game/app/ (#110, #154).
	_flow.show_requested.connect(_on_show_requested)
	_flow.complete_requested.connect(_help.complete_help)
	_flow.hide_requested.connect(_help.hide_help)
	_help.help_dismissed.connect(_flow.on_help_closed)
	_help.help_completed.connect(_flow.on_help_closed)
	_help.help_hidden.connect(_flow.on_help_hidden)
	for pair: Array in EVENTS:
		var button := Button.new()
		button.text = pair[0]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 17)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var event: StringName = pair[1]
		button.pressed.connect(func() -> void: fire(event))
		_buttons.add_child(button)
	_tour_button.pressed.connect(start_tour)
	_controls.visible = show_controls
	for bar: Array in [[&"dopamine", 0.62], [&"sleep", 0.35], [&"stress", 0.4], [&"rumination", 0.5]]:
		_hud.set_bar_value(bar[0], bar[1])
	_phone.set_status_time("08:30")
	_phone_slot.visible = false
	_prompt.visible = false
	if autoplay:
		start_tour()


## Fires a game event: updates the stand-ins as the game would and tells the flow stub.
func fire(event: StringName) -> void:
	_log_intent("evento: %s" % event)
	match event:
		&"game_started", &"phone_closed", &"contract_accepted", &"slept":
			_phone_slot.visible = false
		&"phone_opened":
			_phone_slot.visible = true
			_phone.go_home()
		&"offer_received":
			_phone_slot.visible = true
			_phone.show_contract_offer(&"intro", "Panadería La Miga", "Panel de ventas del día (relleno).", 200, "Mañana, 18:00")
		&"interact_prompt_shown":
			_prompt.visible = true
		&"interacted":
			_prompt.visible = false
	_flow.notify_event(event)


## Plays every event of the day with pauses (demo).
func start_tour() -> void:
	_tour_index = 0
	_tour_wait = TOUR[0][1]


## Shows one help directly with its stand-in in place (captures and tests).
func preview_help(help_id: StringName) -> void:
	var context: StringName = &""
	for entry: Dictionary in TextsStub.entries():
		if entry.id == help_id:
			context = entry.trigger_context
	_phone_slot.visible = context in [&"pause_close", &"contracts_view", &"phone_home", &"scrolltok_feed", &"enterprise_policies"]
	_prompt.visible = context == &"world_interact"
	_help.show_help(help_id, targets_for(context))


## What each help highlights, by the catalog's trigger_context (#195).
func targets_for(context: StringName) -> Array:
	match context:
		&"quick_access", &"quick_access_use":
			return [_quick_access]
		&"contracts_view":
			return [_phone]
		&"world_interact":
			return [_prompt]
		&"laptop_vibecoding", &"contract_delivery":
			return [func() -> Variant: return _project_box(DESK_BOX)]
		&"bed":
			return [func() -> Variant: return _project_box(BED_BOX)]
	return []


func _process(delta: float) -> void:
	if _tour_index < 0:
		return
	_tour_wait -= delta
	if _tour_wait > 0.0:
		return
	fire(TOUR[_tour_index][0])
	_tour_index += 1
	if _tour_index >= TOUR.size():
		_tour_index = -1
	else:
		_tour_wait = TOUR[_tour_index][1]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		_controls.visible = not _controls.visible
		get_viewport().set_input_as_handled()


func _on_show_requested(help_id: StringName, context: StringName) -> void:
	_help.show_help(help_id, targets_for(context))


## Screen rectangle of a 3D box of the room, as R1 would compute it for the real objects.
func _project_box(box: Array[Vector3]) -> Variant:
	var camera: Camera3D = _viewport.get_camera_3d()
	if camera == null:
		return null
	var half: Vector3 = box[1] * 0.5
	var points := PackedVector2Array()
	for corner in 8:
		var offset := Vector3(half.x * (1 if corner & 1 else -1), half.y * (1 if corner & 2 else -1), half.z * (1 if corner & 4 else -1))
		var world: Vector3 = box[0] + offset
		if camera.is_position_behind(world):
			return null
		points.append(camera.unproject_position(world))
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	var scale_factor: Vector2 = size / Vector2(_viewport.size)
	return Rect2(rect.position * scale_factor, rect.size * scale_factor)


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(0)
	_log.text = "\n".join(_log_lines)
