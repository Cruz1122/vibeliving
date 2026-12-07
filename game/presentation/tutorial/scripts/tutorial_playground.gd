extends Control
## Tutorial playground: the help over a stand-in of the game (low-poly room of the
## title screen, HUD, phone) driven by the R1 stand-in (stubs/tutorial_flow_stub.gd).
## The buttons fire the game events R1 will send; "Recorrido automático" plays the
## day so it can be recorded as a demo. F2 hides the side panel (F1 closes the help).
## Nothing here is game logic: the stand-ins only give the help something to point at.

const TextsStub = preload("res://game/presentation/tutorial/stubs/tutorial_texts_stub.gd")
const MAX_LOG_LINES: int = 5
## 3D boxes of the title room (menus/scripts/title_room.gd) used as world targets:
## [center, size]. Stand-ins for the real laptop and bed of game/world (R3).
const DESK_BOX: Array[Vector3] = [Vector3(2.6, 1.35, -3.3), Vector3(1.5, 1.0, 0.9)]
const BED_BOX: Array[Vector3] = [Vector3(-2.9, 0.55, -2.4), Vector3(2.0, 0.9, 3.0)]

## [button text, event]: what the game would report to R1 (#110).
const EVENTS: Array = [
	["Partida nueva", &"game_started"],
	["Abrir celular", &"phone_opened"],
	["Crear perfil", &"profile_created"],
	["Abrir Crews", &"crews_opened"],
	["Cerrar celular", &"phone_closed"],
	["Llega una oferta", &"offer_received"],
	["Aceptar encargo", &"contract_accepted"],
	["Aviso E", &"interact_prompt_shown"],
	["Sentarse (E)", &"interacted"],
	["Primer Enter", &"first_attempt"],
	["Entregar encargo", &"contract_delivered"],
	["Comprar algo", &"item_bought"],
	["Descansar", &"rested"],
	["Anochece", &"evening"],
	["Dormir", &"slept"],
	["Fin del cuento", &"tale_cinematic_finished"],
	["Abrir ScrollTok", &"scrolltok_opened"],
	["Usar la ducha", &"shower_used"],
	["Recibir un objeto", &"item_obtained"],
	["Usar el objeto", &"item_used"],
	["Inicia reunión", &"meeting_started"],
	["Reunión ganada", &"meeting_won"],
	["Reunión perdida", &"meeting_lost"],
	["Termina reunión", &"meeting_finished"],
	["Comprar Startup", &"stage_startup"],
	["Colocar estación", &"station_placed"],
	["Abrir personal", &"personnel_opened"],
	["Asignar empleado", &"employee_assigned"],
	["Comprar Enterprise", &"stage_enterprise"],
	["Abrir políticas", &"policies_opened"],
	["Delegar", &"delegated"],
]
## [event, seconds to wait before it] of the automatic tour (the demo recording).
## The offer arrives by itself after step 2 (follow_up_requested).
const TOUR: Array = [
	[&"game_started", 0.6], [&"phone_opened", 4.5], [&"profile_created", 4.0],
	[&"crews_opened", 3.0], [&"phone_closed", 4.5], [&"phone_opened", 2.0],
	[&"contract_accepted", 4.5],
	[&"interact_prompt_shown", 1.0], [&"interacted", 2.5], [&"first_attempt", 4.5],
	[&"contract_delivered", 4.5], [&"rested", 4.5], [&"dismiss", 4.0],
	[&"slept", 4.5], [&"evening", 2.0], [&"tale_cinematic_finished", 4.0],
	[&"scrolltok_opened", 2.0], [&"phone_closed", 4.5],
	[&"meeting_started", 1.0], [&"meeting_lost", 5.0], [&"meeting_finished", 0.2],
	[&"stage_startup", 3.0], [&"station_placed", 4.0], [&"employee_assigned", 2.0],
	[&"stage_enterprise", 4.0], [&"policies_opened", 5.0],
]
## Seconds between step 2 and the intro offer in the playground (stand-in of R2).
const OFFER_DELAY: float = 1.5

## Shows the side panel with the event buttons and the intent log.
@export var show_controls: bool = true
## Starts the automatic tour on its own (demo recording).
@export var autoplay: bool = false

var _tour_index: int = -1
var _tour_wait: float = 0.0
var _log_lines: PackedStringArray = []
var _contexts: Dictionary[StringName, StringName] = {}
var _profile_created: bool = false

@onready var _help: Control = $TutorialHelp
@onready var _flow: Node = $TutorialFlowStub
@onready var _viewport: SubViewport = $World/Viewport
@onready var _hud: Control = $Hud
@onready var _quick_access: Control = $Hud/QuickAccess
@onready var _prompt: Control = $InteractPrompt
@onready var _meeting: Control = $Meeting
@onready var _phone: Control = $PhoneSlot/Phone
@onready var _phone_slot: Control = $PhoneSlot
@onready var _controls: Control = $Controls
@onready var _buttons: GridContainer = $Controls/Margin/List/Scroll/Buttons
@onready var _tour_button: Button = $Controls/Margin/List/Tour
@onready var _log: Label = $Controls/Margin/List/Log


func _ready() -> void:
	_help.set_help_texts(TextsStub.entries())
	for entry: Dictionary in TextsStub.entries():
		_contexts[entry.id] = entry.trigger_context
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
	_flow.follow_up_requested.connect(_on_follow_up)
	for pair: Array in EVENTS:
		var button := Button.new()
		button.text = pair[0]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 15)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var event: StringName = pair[1]
		button.pressed.connect(func() -> void: fire(event))
		_buttons.add_child(button)
	_tour_button.pressed.connect(start_tour)
	_controls.visible = show_controls
	# The help draws above the side panel, as it does above everything in the game.
	move_child(_help, get_child_count() - 1)
	for bar: Array in [[&"dopamine", 0.62], [&"sleep", 0.35], [&"stress", 0.4], [&"rumination", 0.5]]:
		_hud.set_bar_value(bar[0], bar[1])
	_phone.set_status_time("08:30")
	_phone_slot.visible = false
	_prompt.visible = false
	_meeting.visible = false
	if autoplay:
		start_tour()


## Fires a game event: updates the stand-ins as the game would and tells the flow stub.
## &"dismiss" presses the close key, as the player would.
func fire(event: StringName) -> void:
	if event == &"dismiss":
		_help.request_dismiss()
		return
	_log_intent("evento: %s" % event)
	match event:
		&"game_started", &"phone_closed", &"contract_accepted", &"slept":
			_phone_slot.visible = false
		&"phone_opened":
			_phone_slot.visible = true
			_phone.go_home()
		&"profile_created":
			_profile_created = true
			_phone.set_linkedout_profile_sent(true)
		&"crews_opened":
			_phone_slot.visible = true
			_phone.open_app(&"crews")
		&"scrolltok_opened":
			_phone_slot.visible = true
			_phone.open_app(&"scrolltok")
		&"offer_received":
			_phone_slot.visible = true
			_phone.show_contract_offer(&"intro", "Panadería La Miga", "Panel de ventas del día (relleno).", 200, "Mañana, 18:00")
		&"interact_prompt_shown":
			_prompt.visible = true
		&"interacted":
			_prompt.visible = false
		&"meeting_started":
			_meeting.visible = true
			_quick_access.visible = false
		&"meeting_finished":
			_meeting.visible = false
			_quick_access.visible = true
		&"personnel_opened", &"stage_enterprise":
			_phone_slot.visible = true
			_phone.go_home()
		&"policies_opened":
			_phone_slot.visible = true
			_phone.open_app(&"crews")
	_flow.notify_event(event)
	_refresh_targets()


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
	_phone_slot.visible = context in [&"pause_close", &"contracts_view", &"phone_home", &"scrolltok_feed", &"enterprise_policies", &"personnel_view"]
	if _phone_slot.visible:
		_phone.go_home()
	_prompt.visible = context == &"world_interact"
	_meeting.visible = context == &"el_aserrador"
	_quick_access.visible = not _meeting.visible
	_help.show_help(help_id, targets_for(context))


## What each help highlights, by the catalog's trigger_context (#195).
func targets_for(context: StringName) -> Array:
	match context:
		&"quick_access", &"quick_access_use":
			# Only the slots: the HUD's QuickAccess box spans the whole bottom edge.
			return [_quick_access_rect]
		&"contracts_view", &"scrolltok_feed", &"personnel_view":
			return [_phone]
		&"el_aserrador":
			# Step 7: the word, the clock and the effect of the phrase (TUT-008).
			return [{"target": $Meeting/Row/Word, "label": "Palabra"},
				{"target": $Meeting/Row/Clock, "label": "Reloj"},
				{"target": $Meeting/Row/Effect, "label": "Efecto"}]
		&"startup_office":
			# The desk stands in for the station of the first employee.
			return [func() -> Variant: return _project_box(DESK_BOX)]
		&"enterprise_policies":
			# Policies live inside Crews (OQ-14).
			return [{"target": _app_button(&"crews"), "label": "Crews"}]
		&"phone_home":
			# Step 2: first LinkedOut, then Crews (TUT-003).
			var app: StringName = &"crews" if _profile_created else &"linkedout"
			return [{"target": _app_button(app), "label": "Crews" if _profile_created else "LinkedOut"}]
		&"hud_bars", &"hud_bars_detail":
			return [_hud.get_node("Margin/Rows")]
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
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F2:
		_controls.visible = not _controls.visible
		get_viewport().set_input_as_handled()


func _refresh_targets() -> void:
	var current: StringName = _help.get_current_help()
	if current != &"":
		_help.set_help_targets(current, targets_for(_contexts.get(current, &"")))


func _on_follow_up(action: StringName) -> void:
	_log_intent("pedido a R1: %s" % action)
	if action == &"send_intro_offer_by_crews":
		get_tree().create_timer(OFFER_DELAY).timeout.connect(func() -> void:
			if is_inside_tree():
				fire(&"offer_received"))


func _quick_access_rect() -> Variant:
	var rect := Rect2()
	for slot in _quick_access.get_node("Slots").get_children():
		var control := slot as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var local := Rect2(control.global_position - global_position, control.size)
		rect = local if not rect.has_area() else rect.merge(local)
	return rect if rect.has_area() else null


func _app_button(app_id: StringName) -> Control:
	return _phone.get_node("ScreenMargin/Screen/Layout/Content/Home").get_app_button(app_id)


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
