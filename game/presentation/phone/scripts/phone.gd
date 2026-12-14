extends Control
## In-world phone: case, status bar, home screen with the apps and navigation
## (open app, back, home, close). Displays the state it receives and emits intents.
## Contract: docs/contracts/presentation_phone.md (#12, status: proposed).
## #13: shell, navigation, Crews unread badge and muted state. #14: Crews app
## (conversations, contract offers) and the pop-up notification banner.
## #16: ScrollTok feed and Stopify player (UI only, no audio). LinkedOut: #15.
## #138: team view in Crews (candidates, employees, stations and their tool).
## #203: Enterprise policies in the team view and daily meetings in Crews.
## #176: the client app is called Mensajes (team decision of 2026-12-01; its internal id
## is still `&"chateo"`), with Redactar, Chats and Solicitudes de mensajes.
## #189: change requests in Crews (CON-015), the aggregated reputation in Crews and the
## client's answer after a delivery, which names the lateness or the quality (NPC-005).
## Linterna: the phone flashlight toggle, which replaces the old L key.

## The player wants to put the phone away (Cerrar, or back on the home screen).
signal phone_close_requested()
## The player pressed the bell in the status bar. The icon changes only when
## [method set_muted] arrives.
signal mute_requested(muted: bool)
## The player toggled the phone flashlight from the Linterna app.
signal flashlight_change_requested(on: bool)
## A notification banner popped up for [param app_id]. Muted, hidden or deep ScrollTok
## focus shows no banner, so it emits nothing (19_state_modifiers.md section 1).
signal notification_banner_shown(app_id: StringName)
## A notification reached the player for [param app_id] while unmuted, even when the
## phone is put away and no banner pops up. Stress rules listen here.
signal notification_posted(app_id: StringName)
## A project reached [member deadline_warning_hours]. Once per contract per warning:
## only going back above the threshold arms it again. Emitted even while muted.
signal deadline_warning_raised(contract_id: StringName)
## The player opened a Crews message (emitted by the Crews app, #14).
signal crews_message_opened(message_id: StringName)
## The player opened a Chateo conversation that holds this unread client message.
signal chat_message_opened(message_id: StringName)
## The player picked one of the (up to 3) reply options of a Crews / Chateo message.
## The options wait disabled until the domain answers (contract change #106).
signal crews_reply_chosen(message_id: StringName, option_index: int)
signal chat_reply_chosen(message_id: StringName, option_index: int)
## The player starts scrolling in ScrollTok. The feed runs only after
## [method set_scrolltok_active] (true).
signal scrolltok_start_requested()
## The player stopped scrolling, left ScrollTok while it was active, or closed the
## phone during it. At most once per active session.
signal scrolltok_stop_requested()
## The player pressed play on a Stopify song.
signal stopify_play_requested(track_index: int)
## The player pressed pause in Stopify.
signal stopify_pause_requested()
## The player sent the LinkedOut profile form with this name and headline. The
## profile has no gameplay value; R1 only saves the text to show it again.
signal linkedout_profile_submitted(display_name: String, headline: String)
## The player pressed "Aceptar" on a contract offer. The card stays pending until
## [method remove_contract_offer].
signal contract_accept_requested(offer_id: StringName)
## The player pressed "Rechazar" on a contract offer.
signal contract_reject_requested(offer_id: StringName)
## The player pressed "Entregar" on a project whose state is `&"ready"` (#135; same name
## and meaning as in presentation_computer). The project waits pending until the domain
## answers with [method set_contract_state] or [method remove_contract].
signal delivery_requested(contract_id: StringName)
## The player pressed "Cancelar" on a project and confirmed it. Same pending rule.
signal contract_cancel_requested(contract_id: StringName)
## The player pressed "Pedir recuperación" on a late project with its work done. Same
## pending rule; the domain schedules the recovery meeting and answers with a state.
signal recovery_requested(contract_id: StringName)
## The player pressed "Contratar" on a candidate (#138). Only possible while a station
## is free. The candidate waits pending until [method remove_candidate] (hired) or a new
## [method show_candidate] for the same id (refused).
signal hire_requested(candidate_id: StringName)
## The player chose a project for an employee; `&""` = leave the employee without one.
## The employee waits pending until [method show_employee] or [method remove_employee].
signal assign_requested(employee_id: StringName, project_id: StringName)
## The player pressed "Despedir" and confirmed it. Same pending rule as assign.
signal fire_requested(employee_id: StringName)
## The player chose another tool level (0-3) for a station. The station waits pending
## until [method show_station] or [method remove_station].
signal tool_change_requested(station_id: StringName, tool_level: int)
## The player pressed "Fijar" on a policy with a new value (#203, Enterprise only). The
## policy waits pending until [method set_policy].
signal policy_value_requested(policy_id: StringName, value: int)
## The player turned a policy on or off (Enterprise only). Same pending rule.
signal policy_toggle_requested(policy_id: StringName, enabled: bool)
## The player pressed Atender / Saltar / Delegar on a pending daily meeting (#203). The
## meeting waits pending until [method set_daily_meeting_state], a new
## [method show_daily_meeting] or [method remove_daily_meeting]. Delegar is offered
## only in Enterprise with a coordination employee on the payroll.
signal meeting_attend_requested(meeting_id: StringName)
signal meeting_skip_requested(meeting_id: StringName)
signal meeting_delegate_requested(meeting_id: StringName)
## The player pressed "Enviar" on a client in Redactar, or offered services again from
## the client's chat (#176). The phone shows a placeholder offer of services in that
## thread and the client waits until the domain answers with [method add_client_reply]
## (or any client message or offer from that client).
signal outreach_requested(client_id: StringName)
## The player pressed "Aceptar", "Negociar" or "Rechazar" on a change request (#189,
## CON-015). The request waits pending until [method set_change_request_state], a new
## [method show_change_request] with another state or [method remove_change_request].
signal change_request_accept_requested(request_id: StringName)
signal change_request_negotiate_requested(request_id: StringName)
signal change_request_reject_requested(request_id: StringName)

## Canonical app ids and display names, in home-screen order (contract #12). The values
## live in `game/core/phone/phone_app_catalog.gd` so authored content can lint against them
## (T-300); this module keeps the public constants. Crews = team messages (satire);
## Mensajes = client conversations with offers (team decision 2026-12-01, #176).
const PhoneAppCatalog = preload("res://game/core/phone/phone_app_catalog.gd")
const APP_IDS: Array[StringName] = PhoneAppCatalog.APP_IDS
const APP_NAMES: Dictionary[StringName, String] = PhoneAppCatalog.APP_NAMES
## Fixed logical size at the 1920x1080 base. # PROVISIONAL (R5: phone size)
const PHONE_SIZE := Vector2(480, 960)
const PLACEHOLDER_APP: PackedScene = preload("res://game/presentation/phone/apps/placeholder_app.tscn")
## Apps already implemented; [member app_scenes] can still override them.
const DEFAULT_APP_SCENES: Dictionary[StringName, PackedScene] = {
	&"crews": preload("res://game/presentation/phone/apps/crews/crews_app.tscn"),
	&"chateo": preload("res://game/presentation/phone/apps/chateo/chateo_app.tscn"),
	&"scrolltok": preload("res://game/presentation/phone/apps/scrolltok/scrolltok_app.tscn"),
	&"stopify": preload("res://game/presentation/phone/apps/stopify/stopify_app.tscn"),
	&"linkedout": preload("res://game/presentation/phone/apps/linkedout/linkedout_app.tscn"),
	&"linterna": preload("res://game/presentation/phone/apps/flashlight/flashlight_app.tscn"),
}
## Project states in which a close deadline is notified (CON-017: the domain turns an
## active or ready project into a late one).
const DEADLINE_STATES: Array[StringName] = [&"active", &"ready"]
const CONTRACT_STATES: Array[StringName] = [&"negotiation", &"active", &"ready", &"late", &"delivered", &"cancelled", &"lost"]
const BannerScript = preload("res://game/presentation/phone/scripts/phone_notification_banner.gd")
const TeamStyle = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
## Bottom bar (Atrás / Inicio / Cerrar) height: SPACE_6 + SPACE_5, the phone's largest target.
const NAV_BUTTON_H := UiTokens.SPACE_6 + UiTokens.SPACE_5
const ASSIGNABLE_STATES: Array[StringName] = [&"active", &"late"]
const NO_TOOL_PENDING := -99
const MEETING_STATES: Array[StringName] = [&"pending", &"attended", &"skipped", &"delegated", &"expired"]
## Sections of Mensajes, in tab order (#176).
const MESSAGE_SECTIONS: Array[StringName] = [&"compose", &"chats", &"requests"]
## States of a change request (#189). Only `&"pending"` can be answered.
const CHANGE_REQUEST_STATES: Array[StringName] = [&"pending", &"negotiating", &"accepted", &"rejected"]
const STAFF_CREWS_HISTORY_LIMIT := 100
## Lines the policy screen keeps of the Enterprise decision log (AUT-003).
const POLICY_LOG_LIMIT := 10
## Projects that ended (delivered, cancelled or lost) stay in the contracts view this many
## game days, then [method set_day] drops them (PERF-D8).
const ENDED_CONTRACT_RETENTION_DAYS := 3
const ENDED_CONTRACT_STATES: Array[StringName] = [&"delivered", &"cancelled", &"lost"]
## Mensajes keeps this many messages; the oldest are dropped first (PERF-D8).
const CHAT_HISTORY_LIMIT := 30

## Scene used for each app id. Missing ids use the placeholder app. Each app scene
## is a Control; if it has `configure(app_id, display_name)` the phone calls it,
## and if it has `signal message_opened(message_id)` the phone forwards it as
## [signal crews_message_opened].
@export var app_scenes: Dictionary[StringName, PackedScene] = {}
## Seconds of the open/close app transition. # PROVISIONAL (R5: phone animation)
@export var transition_duration: float = 0.16
## Turns off the app transition and the banner slide.
@export var reduce_motion: bool = false
## Seconds a notification banner stays on screen. # PROVISIONAL (R5: banner duration)
@export var banner_duration: float = 3.0
## App that hosts the contracts view (it must have `set_contracts`).
## # PROVISIONAL (R5: Crews as in OQ-14, or Chateo as today — #144)
@export var contracts_app: StringName = &"chateo"
## In-game hours left from which a project counts as close to its deadline and is
## notified (once). Display only. # PROVISIONAL (R5: deadline warning threshold)
@export var deadline_warning_hours: float = 6.0
## App that hosts the team view (OQ-14: the personnel screen is a view inside Crews).
@export var team_app: StringName = &"crews"
## Stage from which each tool level (0-3) can be chosen; earlier stages show it locked.
## # PROVISIONAL (R5: OQ-20 — I and II with Freelancer, III with Startup, IV with Enterprise)
@export var tool_unlock_stage: Array[StringName] = [&"freelancer", &"freelancer", &"startup", &"enterprise"]
## Lowest value, highest value and step of each policy's stepper (#203): lucas, days,
## difficulty, stations. # PROVISIONAL (R5: policy ranges; the GDD only names the four)
@export var policy_ranges: Dictionary[StringName, Vector3i] = {
	&"min_profit": Vector3i(0, 20000, 500), &"viable_deadline": Vector3i(1, 10, 1),
	&"max_difficulty": Vector3i(1, 5, 1), &"station_reserve": Vector3i(0, 10, 1),
}
## When the daily meetings open and expire, used when the domain sends no due time.
## # PROVISIONAL (R5: OQ-25 — 09:00 to 13:00)
@export var meeting_open_label: String = "09:00"
@export var meeting_due_label: String = "13:00"
## Stages that show "Redactar" and "Solicitudes" in Mensajes (team decision of
## 2026-12-01: Redactar for Freelancer and Startup, Solicitudes for Startup and
## Enterprise). Chats is always there.
@export var compose_stages: Array[StringName] = [&"freelancer", &"startup"]
@export var request_stages: Array[StringName] = [&"startup", &"enterprise"]
## Offer of services the player sends from Redactar or a client's chat; one is picked at
## random. # PROVISIONAL (R5: texts)
@export var outreach_texts: PackedStringArray = [
	"¡Hola! Hago apps, páginas y dashboards. ¿Tienes algún proyecto?",
	"Buenas. Vi tu negocio y creo que le falta una app. Yo te la hago.",
	"Hola, ¿cómo vas? Tengo agenda libre esta semana (y la siguiente, y la otra).",
	"¿Necesitas un dashboard? Tengo IA, café y cero vida social.",
	"Hola de nuevo. Por si acaso, sigo haciendo proyectos. Precio amigo.",
]
## Words for a client's relationship (client_estimate 0-100, GDD tabla 9): each word
## starts at the value with the same index. # PROVISIONAL (R5: bands and words)
@export var relationship_bands: PackedInt32Array = [0, 30, 60, 85]
@export var relationship_names: PackedStringArray = ["Mala", "Tibia", "Buena", "Excelente"]
## App where change requests arrive: the client app, next to that client's offers and
## projects (UX-D1 B: Crews = team, Mensajes = clients; supersedes OQ-12's Crews).
@export var change_request_app: StringName = &"chateo"
## Highest value of the aggregated reputation, shown as "64/100" in Crews.
## # PROVISIONAL (R5: scale of the aggregated reputation; the GDD only calls it informative)
@export var reputation_scale: int = 100
## The client's line after a delivery when the domain sends no text, by what happened
## (the domain says whether it was late or of low quality). # PROVISIONAL (R5: texts)
@export var delivery_reply_texts: Dictionary[StringName, String] = {
	&"late": "Llegó tarde. Igual lo recibimos, pero el día que lo necesitábamos ya pasó.",
	&"low_quality": "Lo recibimos. La calidad no es la que esperábamos.",
	&"late_low_quality": "Llegó tarde y con una calidad por debajo de lo acordado.",
	&"good": "¡Recibido a tiempo y bien hecho! Gracias.",
}
## Optional notification sound. Empty on purpose: audio is blocked until R5 clears
## the licence (#16 / #25). When set, it plays with the banner (never while muted).
@export var notification_sound: AudioStream = null

var _current_app: StringName = &""
var _app_node: Control = null
var _muted: bool = false
var _flashlight_on: bool = false
var _status_time: String = ""
var _scrolltok_active: bool = false
var _scrolltok_focus := 0.0
var _scrolltok_streams: Array[VideoStream] = []
var _scrolltok_posts: Dictionary = {}
var _scrolltok_reactions: Dictionary = {}
signal scrolltok_swiped(forward: bool)
var _scrolltok_stop_sent: bool = false
var _stopify_tracks: PackedStringArray = []
var _stopify_track: int = -1
var _stopify_playing: bool = false
var _linkedout_sent: bool = false
var _linkedout_text: PackedStringArray = ["", ""]  # display only: [name, headline]
var _messages: Dictionary[StringName, Dictionary] = {}
var _message_order: Array[StringName] = []
var _staff_crews_order: Array[StringName] = []
var _chat_messages: Dictionary[StringName, Dictionary] = {}
var _chat_order: Array[StringName] = []
var _seq: int = 0   # arrival order shared by messages and offers
var _reply_options: Dictionary[StringName, PackedStringArray] = {}
var _reply_pending: Dictionary[StringName, int] = {}   # message id -> chosen option
var _offers: Dictionary[StringName, Dictionary] = {}
var _offer_order: Array[StringName] = []
var _contracts: Dictionary[StringName, Dictionary] = {}
var _contract_order: Array[StringName] = []
var _day: int = -1   # game day from [method set_day]; -1 until R1 sends it
var _contract_ended_day: Dictionary[StringName, int] = {}   # ended project id -> day it was seen ended
var _locked: Dictionary[StringName, bool] = {}   # ids that cannot be rejected or cancelled
var _deadline_flagged: Dictionary[StringName, bool] = {}   # already warned (or queued)
var _deadline_queue: Array[StringName] = []                # waiting to be shown
var _banner_opens_contracts: bool = false
var _stage: StringName = &"freelancer"
var _candidates: Dictionary[StringName, Dictionary] = {}
var _candidate_order: Array[StringName] = []
var _hiring_capacity := -1
var _employees: Dictionary[StringName, Dictionary] = {}
var _employee_order: Array[StringName] = []
var _stations: Dictionary[StringName, Dictionary] = {}
var _station_order: Array[StringName] = []
var _policy_log: PackedStringArray = []
var _policies: Dictionary[StringName, Dictionary] = {
	&"min_profit": {"value": -1, "known": false, "enabled": false, "pending": &""},
	&"viable_deadline": {"value": -1, "known": false, "enabled": false, "pending": &""},
	&"max_difficulty": {"value": -1, "known": false, "enabled": false, "pending": &""},
	&"station_reserve": {"value": -1, "known": false, "enabled": false, "pending": &""},
}
var _meetings: Dictionary[StringName, Dictionary] = {}
var _meeting_order: Array[StringName] = []
var _banner_opens_meetings: bool = false
var _clients: Dictionary[StringName, Dictionary] = {}   # #176: Redactar and relationships
var _client_order: Array[StringName] = []
var _outreach_count: int = 0
var _rng := RandomNumberGenerator.new()
var _change_requests: Dictionary[StringName, Dictionary] = {}   # #189
var _change_order: Array[StringName] = []
var _reputation: int = -1
var _reputation_known: bool = false
var _banner: Button = null
var _sound: AudioStreamPlayer = null

@onready var _content: Control = %Content
@onready var _home: Control = %Home
@onready var _time_label: Label = %TimeLabel
@onready var _muted_pill: Control = %MutedPill
@onready var _mute_button: Button = %MuteButton
@onready var _back_button: Button = %BackButton
@onready var _home_button: Button = %HomeButton
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	custom_minimum_size = PHONE_SIZE
	size = PHONE_SIZE
	_style_shell()
	_home.build(APP_IDS, APP_NAMES)
	_home.app_pressed.connect(open_app)
	_mute_button.mute_toggled.connect(func(on: bool) -> void: mute_requested.emit(on))
	_back_button.pressed.connect(go_back)
	_home_button.pressed.connect(go_home)
	_close_button.pressed.connect(request_close)
	_build_banner()
	_refresh_status()
	_refresh_badges()
	_home.focus_first()
	visibility_changed.connect(_on_visibility_changed)
	_flush_deadlines.call_deferred()


## Design guide (#178): status bar and bottom bar spacing, and the three bottom buttons
## with every state (normal, hover, pressed, disabled and a clear focus ring).
func _style_shell() -> void:
	var status := get_node("ScreenMargin/Screen/Layout/StatusBar") as MarginContainer
	status.add_theme_constant_override(&"margin_left", UiTokens.SPACE_6)
	status.add_theme_constant_override(&"margin_right", UiTokens.SPACE_6)
	status.add_theme_constant_override(&"margin_top", UiTokens.SPACE_3)
	status.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_1)
	(status.get_node("Row") as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	var nav := get_node("ScreenMargin/Screen/Layout/NavBar") as MarginContainer
	nav.add_theme_constant_override(&"margin_left", UiTokens.SPACE_5)
	nav.add_theme_constant_override(&"margin_right", UiTokens.SPACE_5)
	nav.add_theme_constant_override(&"margin_top", UiTokens.SPACE_3)
	nav.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_5)
	(nav.get_node("Row") as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	for button: Button in [_back_button, _home_button, _close_button]:
		button.custom_minimum_size.y = NAV_BUTTON_H
		button.add_theme_font_size_override(&"font_size", UiTokens.BODY)
		button.add_theme_color_override(&"font_color", Palette.TEXT)
		button.add_theme_color_override(&"font_hover_color", Palette.TEXT)
		button.add_theme_color_override(&"font_pressed_color", Palette.TEXT)
		button.add_theme_color_override(&"font_focus_color", Palette.TEXT)
		button.add_theme_color_override(&"font_disabled_color", Palette.TEXT_MUTED)
		var normal := UiTokens.box(Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_2)
		var hover := UiTokens.box(Palette.PANEL_BORDER.lightened(0.18), UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_2)
		var pressed := UiTokens.box(Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_2)
		var disabled := UiTokens.box(Color(Palette.PANEL_BORDER, UiTokens.DISABLED_ALPHA), UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_2)
		var focus := UiTokens.box(Color(0, 0, 0, 0), UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_2)
		focus.draw_center = false
		focus.set_border_width_all(UiTokens.BORDER)
		focus.border_color = Palette.FOCUS
		focus.set_expand_margin_all(UiTokens.SPACE_1)
		for pair: Array in [[&"normal", normal], [&"hover", hover], [&"pressed", pressed], [&"hover_pressed", pressed], [&"disabled", disabled], [&"focus", focus]]:
			button.add_theme_stylebox_override(pair[0], pair[1])


# --- State in (contract #12) -------------------------------------------------

## Adds or replaces a Crews message. Unread messages count in the Crews badge.
## With [param from_player] it is the player's confirmed reply: [param sender] names
## the conversation; it is never unread and never notifies.
func add_crews_message(message_id: StringName, sender: String, body: String, unread: bool = true,
		from_player: bool = false, announce: bool = true) -> void:
	var is_new: bool = not _messages.has(message_id)
	var day_field := _day_field(_messages.get(message_id, {}))
	if is_new:
		_message_order.push_front(message_id)
	_messages[message_id] = {
		"sender": sender if not sender.is_empty() else "—",
		"body": body if not body.is_empty() else "—",
		"unread": unread and not from_player,
		"from_player": from_player,
		"seq": _next_seq() if is_new else _messages[message_id]["seq"],
	}
	_messages[message_id].merge(day_field)
	_refresh_badges()
	_sync_app()
	if is_new and unread and not from_player and announce:
		_notify(&"crews", _messages[message_id]["sender"], _messages[message_id]["body"])


## Adds a structured Office Crews message; {id, sender, author, body, unread, notify}.
func add_staff_crews_message(entry: Dictionary, announce: bool = false) -> void:
	var message_id: StringName = entry.get("id", &"")
	if message_id == &"":
		push_warning("Phone.add_staff_crews_message: message needs an id.")
		return
	var is_new: bool = not _messages.has(message_id)
	if is_new:
		_message_order.push_front(message_id)
	if not _staff_crews_order.has(message_id):
		_staff_crews_order.push_back(message_id)
	var message := {
		"sender": "Equipo", "author": str(entry.get("author", entry.get("sender", "Equipo"))),
		"body": str(entry.get("body", "—")), "unread": bool(entry.get("unread", true)),
		"from_player": false, "seq": _next_seq() if is_new else _messages[message_id]["seq"],
	}
	message.merge(_day_field(_messages.get(message_id, {})))
	_messages[message_id] = message
	while _staff_crews_order.size() > STAFF_CREWS_HISTORY_LIMIT:
		var oldest: StringName = _staff_crews_order.pop_front()
		_messages.erase(oldest)
		_message_order.erase(oldest)
		_reply_options.erase(oldest)
	_refresh_badges()
	_sync_app()
	if is_new and message["unread"] and announce and entry.get("notify", false):
		_notify(&"crews", message["author"], message["body"])


## Whether Crews still holds [param message_id] (the staff history is bounded).
func has_crews_message(message_id: StringName) -> bool:
	return _messages.has(message_id)


## Marks a message read or unread.
func set_crews_message_read(message_id: StringName, read: bool) -> void:
	if not _messages.has(message_id):
		push_warning("Phone.set_crews_message_read: unknown message '%s'." % message_id)
		return
	_messages[message_id]["unread"] = not read
	_refresh_badges()
	_sync_app()


## Removes a message.
func remove_crews_message(message_id: StringName) -> void:
	if not _messages.has(message_id):
		push_warning("Phone.remove_crews_message: unknown message '%s'." % message_id)
		return
	_messages.erase(message_id)
	_reply_options.erase(message_id)
	_message_order.erase(message_id)
	_refresh_badges()
	_sync_app()


## Adds or replaces a client message in Mensajes, in the conversation [param client_name].
## A client message (not [param from_player]) also ends a wait for that client (#176).
func add_chat_message(message_id: StringName, client_name: String, body: String, unread: bool = true, from_player: bool = false) -> void:
	_add_chat(message_id, client_name, body, unread, from_player, false)


func _add_chat(message_id: StringName, client_name: String, body: String, unread: bool, from_player: bool, request: bool, extra: Dictionary = {}) -> void:
	var is_new: bool = not _chat_messages.has(message_id)
	var day_field := _day_field(_chat_messages.get(message_id, {}))
	if is_new:
		_chat_order.push_front(message_id)
	_chat_messages[message_id] = {
		"sender": client_name if not client_name.is_empty() else "—",
		"body": body if not body.is_empty() else "—",
		"unread": unread and not from_player,
		"from_player": from_player,
		"request": request and not from_player,
		"seq": _next_seq() if is_new else _chat_messages[message_id]["seq"],
	}
	_chat_messages[message_id].merge(extra)
	_chat_messages[message_id].merge(day_field)
	_trim_chat_history()
	if not from_player:
		_end_outreach(_chat_messages[message_id]["sender"])
	_refresh_badges()
	_sync_app()
	if is_new and unread and not from_player:
		var title: String = _chat_messages[message_id]["sender"]
		_notify(&"chateo", ("Solicitud · %s" % title) if request else title, _chat_messages[message_id]["body"])


# --- Mensajes: clients, outreach and message requests (#176) --------------------

## Shows (or replaces) a client the player can write to in Redactar, with its
## relationship ([param relationship] = client_estimate 0-100, GDD tabla 9; -1 = not
## known) and whether they worked together before. A waiting outreach stays waiting.
func show_client(client_id: StringName, display_name: String, relationship: int = -1, worked_before: bool = false) -> void:
	var old: Dictionary = _clients.get(client_id, {})
	if old.is_empty():
		_client_order.append(client_id)
	_clients[client_id] = {
		"name": display_name if not display_name.is_empty() else "—",
		"relationship": relationship, "worked_before": worked_before,
		"pending": old.get("pending", false),
	}
	_sync_messages()


## Takes a client off Redactar. Its chats and projects stay.
func remove_client(client_id: StringName) -> void:
	if not _clients.has(client_id):
		push_warning("Phone.remove_client: unknown client '%s'." % client_id)
		return
	_clients.erase(client_id)
	_client_order.erase(client_id)
	_sync_messages()


## The client's answer to the player's outreach (the domain decides what it says and
## whether an offer follows with [method show_contract_offer]). It ends the wait.
func add_client_reply(message_id: StringName, client_id: StringName, body: String, unread: bool = true) -> void:
	if not _clients.has(client_id):
		push_warning("Phone.add_client_reply: unknown client '%s'." % client_id)
		return
	_add_chat(message_id, _clients[client_id]["name"], body, unread, false, false)


## A client writes first asking for a project: the conversation shows in "Solicitudes de
## mensajes" until the player writes to that client or has a project with them. Where
## Solicitudes is hidden (Freelancer), it shows in Chats.
func add_message_request(message_id: StringName, client_id: StringName, body: String, unread: bool = true) -> void:
	if not _clients.has(client_id):
		push_warning("Phone.add_message_request: unknown client '%s'." % client_id)
		return
	_add_chat(message_id, _clients[client_id]["name"], body, unread, false, true)


## Clients in arrival order (read-only copy): {id, name, relationship, worked_before,
## pending, status_text, relationship_text}.
func get_clients() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for client_id in _client_order:
		var entry: Dictionary = _clients[client_id].duplicate()
		entry["id"] = client_id
		entry["relationship_text"] = relationship_text(entry["relationship"])
		entry["status_text"] = "%s · %s" % ["Cliente antiguo" if entry["worked_before"] else "Cliente nuevo",
			entry["relationship_text"] if entry["relationship"] >= 0 or entry["worked_before"] else "sin historial"]
		list.append(entry)
	return list


## "Relación: Buena (72/100)" from [member relationship_bands]; "Relación: —" if unknown.
func relationship_text(relationship: int) -> String:
	if relationship < 0:
		return "Relación: —"
	var word: String = "—"
	for i in mini(relationship_bands.size(), relationship_names.size()):
		if relationship >= relationship_bands[i]:
			word = relationship_names[i]
	return "Relación: %s (%d/100)" % [word, relationship]


## Sections of Mensajes shown in the current stage, in tab order: `&"compose"`
## (Redactar, only while the domain lists a client to write to: OQ-08 contacts), `&"chats"`,
## `&"requests"` (Solicitudes de mensajes). An unknown stage is treated as Freelancer.
func get_message_sections() -> Array[StringName]:
	var stage: StringName = _stage if TeamStyle.STAGES.has(_stage) else &"freelancer"
	var list: Array[StringName] = []
	for section in MESSAGE_SECTIONS:
		if section == &"chats" or (section == &"compose" and compose_stages.has(stage) and not _clients.is_empty()) or (section == &"requests" and request_stages.has(stage)):
			list.append(section)
	return list


## Opens Mensajes on [param section] (a hidden section opens Chats).
func open_messages(section: StringName = &"chats") -> void:
	open_app(&"chateo")
	if _current_app == &"chateo" and _app_node.has_method(&"open_section"):
		_app_node.call(&"open_section", section)


## Why a section is missing in this stage (empty when nothing is hidden).
func _sections_hint() -> String:
	var sections: Array[StringName] = get_message_sections()
	var parts: PackedStringArray = []
	var stage: StringName = _stage if TeamStyle.STAGES.has(_stage) else &"freelancer"
	if not compose_stages.has(stage):
		parts.append("Redactar no está en esta etapa: ya no ruegas, los clientes te escriben.")
	elif _clients.is_empty():   # OQ-08: only contacts can be written to
		parts.append("Redactar aparece cuando un cliente ya trabajó contigo y te tiene confianza.")
	if not sections.has(&"requests"):
		parts.append("Solicitudes de mensajes llega con Startup: por ahora te toca escribir a ti.")
	return " ".join(parts)


func _on_outreach_requested(client_id: StringName) -> void:
	if not _clients.has(client_id) or _clients[client_id]["pending"]:
		return
	_clients[client_id]["pending"] = true   # presentation state; the domain answers
	_outreach_count += 1
	var body: String = outreach_texts[_rng.randi() % outreach_texts.size()] if not outreach_texts.is_empty() else "—"
	_add_chat(StringName("outreach_%d" % _outreach_count), _clients[client_id]["name"], body, false, true, false)
	outreach_requested.emit(client_id)


## Any message or offer from the client is the domain's answer to a waiting outreach.
func _end_outreach(client_name: String) -> void:
	var changed: bool = false
	for client_id in _client_order:
		if _clients[client_id]["name"] == client_name and _clients[client_id]["pending"]:
			_clients[client_id]["pending"] = false
			changed = true
	if changed:
		_sync_messages()


## Pushes clients, sections and projects into Mensajes, if it is open.
func _sync_messages() -> void:
	if _app_node != null and _current_app == &"chateo" and _app_node.has_method(&"set_messaging"):
		_app_node.call(&"set_messaging", {
			"sections": get_message_sections(), "hint": _sections_hint(),
			"clients": get_clients(), "projects": get_contracts(),
		})


## Marks a Chateo message read or unread.
func set_chat_message_read(message_id: StringName, read: bool) -> void:
	if not _chat_messages.has(message_id):
		push_warning("Phone.set_chat_message_read: unknown message '%s'." % message_id)
		return
	_chat_messages[message_id]["unread"] = not read
	_refresh_badges()
	_sync_app()


## Removes a Chateo message.
func remove_chat_message(message_id: StringName) -> void:
	if not _chat_messages.has(message_id):
		push_warning("Phone.remove_chat_message: unknown message '%s'." % message_id)
		return
	_chat_messages.erase(message_id)
	_reply_options.erase(message_id)
	_chat_order.erase(message_id)
	_refresh_badges()
	_sync_app()


## Shows (or replaces) a contract offer card with accept / reject buttons inside the
## Chateo conversation with [param client_name] and in the contracts view.
## [param payment] is shown as received; [param deadline_label] comes formatted.
## [param work_required], [param expected_quality] and [param difficulty] complete the
## data the player reads before accepting (CON-008); negative = not known, shown as "—".
func show_contract_offer(offer_id: StringName, client_name: String, summary: String, payment: int, deadline_label: String, work_required: int = -1, expected_quality: int = -1, difficulty: int = -1) -> void:
	var is_new: bool = not _offers.has(offer_id)
	if is_new:
		_offer_order.append(offer_id)
	_offers[offer_id] = {
		"client": client_name if not client_name.is_empty() else "—",
		"summary": summary if not summary.is_empty() else "—",
		"payment": payment,
		"deadline": deadline_label if not deadline_label.is_empty() else "—",
		"work_required": work_required,
		"expected_quality": expected_quality,
		"difficulty": difficulty,
		"pending": false,
		"locked": _locked.has(offer_id),
		"policy_match": false if is_new else _offers[offer_id].get("policy_match", false),
		"seq": _next_seq() if is_new else _offers[offer_id]["seq"],
	}
	_end_outreach(_offers[offer_id]["client"])
	_sync_app()
	if is_new:
		_notify(&"chateo", "Nueva oferta · %s" % _offers[offer_id]["client"], _offers[offer_id]["summary"])


## Removes an offer after the domain accepted, rejected or expired it.
func remove_contract_offer(offer_id: StringName) -> void:
	if not _offers.has(offer_id):
		push_warning("Phone.remove_contract_offer: unknown offer '%s'." % offer_id)
		return
	_offers.erase(offer_id)
	_offer_order.erase(offer_id)
	_sync_app()


## Shows (or replaces) an accepted project in the contracts view (#135). Every value is
## shown as received. [param state] is one of CON-016 (`&"negotiation"`, `&"active"`,
## `&"ready"`, `&"late"`, `&"delivered"`, `&"cancelled"`, `&"lost"`) and alone decides
## which actions are enabled. A request waiting for an answer stays pending while the
## state does not change.
func show_contract(contract_id: StringName, client_name: String, summary: String, payment: int, deadline_label: String, work_required: int, work_done: int, expected_quality: int, difficulty: int, state: StringName) -> void:
	var old: Dictionary = _contracts.get(contract_id, {})
	if old.is_empty():
		_contract_order.append(contract_id)
	_warn_unknown_state("show_contract", contract_id, state)
	_contracts[contract_id] = {
		"client": client_name if not client_name.is_empty() else "—",
		"summary": summary if not summary.is_empty() else "—",
		"payment": payment,
		"deadline": deadline_label if not deadline_label.is_empty() else "—",
		"work_required": work_required,
		"work_done": work_done,
		"expected_quality": expected_quality,
		"difficulty": difficulty,
		"state": state,
		"pending": old["pending"] if not old.is_empty() and old["state"] == state else &"",
		"locked": _locked.has(contract_id),
		"hours_left": old.get("hours_left", INF),
	}
	_track_contract_end(contract_id)
	_check_deadline(contract_id)
	_sync_contracts()


## Changes the state of a project. It is also the answer to a delivery or cancel
## request: it ends the pending state, even with the same state (request refused).
func set_contract_state(contract_id: StringName, state: StringName) -> void:
	if not _contracts.has(contract_id):
		push_warning("Phone.set_contract_state: unknown contract '%s'." % contract_id)
		return
	_warn_unknown_state("set_contract_state", contract_id, state)
	_contracts[contract_id]["state"] = state
	_contracts[contract_id]["pending"] = &""
	_track_contract_end(contract_id)
	_check_deadline(contract_id)
	_sync_contracts()


## Locks an offer or project by id: its card hides Rechazar and Cancelar and the phone
## never emits a reject or cancel for it. The lock holds for offers and projects shown
## later with the same id. The domain still decides every state.
func set_contract_locked(contract_id: StringName, locked: bool) -> void:
	if locked:
		_locked[contract_id] = true
	else:
		_locked.erase(contract_id)
	for entries: Dictionary in [_offers, _contracts]:
		if entries.has(contract_id):
			entries[contract_id]["locked"] = locked
	_sync_app()
	_sync_contracts()


## In-game hours left until the deadline (from R2's clock). Reaching
## [member deadline_warning_hours] notifies once; only going back above it (an extended
## deadline) allows another warning. Never changes the state.
func set_contract_hours_left(contract_id: StringName, hours_left: float) -> void:
	if not _contracts.has(contract_id):
		push_warning("Phone.set_contract_hours_left: unknown contract '%s'." % contract_id)
		return
	_contracts[contract_id]["hours_left"] = hours_left
	_check_deadline(contract_id)
	_sync_contracts()


## Tells the phone the current game day (R1 calls it on every day change and when a run
## starts or loads). Projects that ended [constant ENDED_CONTRACT_RETENTION_DAYS] or
## more days ago leave the contracts view. A day before the last one prunes nothing.
func set_day(day: int) -> void:
	_day = day
	var expired: Array[StringName] = []
	for contract_id: StringName in _contract_order:
		if not ENDED_CONTRACT_STATES.has(_contracts[contract_id]["state"]):
			continue
		if not _contract_ended_day.has(contract_id) or _contract_ended_day[contract_id] < 0:
			_contract_ended_day[contract_id] = day   # ended before the phone knew the day
		elif day - _contract_ended_day[contract_id] >= ENDED_CONTRACT_RETENTION_DAYS:
			expired.append(contract_id)
	for contract_id in expired:
		remove_contract(contract_id)


## Takes a project off the contracts view (finished projects stay until this call, or
## until [method set_day] ages them out).
func remove_contract(contract_id: StringName) -> void:
	if not _contracts.has(contract_id):
		push_warning("Phone.remove_contract: unknown contract '%s'." % contract_id)
		return
	_contracts.erase(contract_id)
	_contract_order.erase(contract_id)
	_contract_ended_day.erase(contract_id)
	_deadline_flagged.erase(contract_id)
	_deadline_queue.erase(contract_id)
	_sync_contracts()


# --- Change requests, reputation and delivery answers (#189) ---------------------

## Shows (or replaces) a client's change request for the active project
## [param contract_id] (CON-015, OQ-12). It arrives through [member change_request_app]
## (Crews), in the conversation with the project's client, as a card with "Aceptar",
## "Negociar" and "Rechazar". [param body] is the client's words. The terms of each
## answer come from the domain and are only shown: [param work_percent] (work added when
## accepted), [param price_percent] (price added when a negotiation is won) and
## [param esteem_cost] (esteem lost when rejected); a negative value hides its line.
## [param state]: `&"pending"`, `&"negotiating"`, `&"accepted"`, `&"rejected"` (others:
## shown, no actions). A pending answer stays pending while the state does not change.
## An unknown project is ignored with a warning (send [method show_contract] first).
func show_change_request(request_id: StringName, contract_id: StringName, body: String, work_percent: int = -1, price_percent: int = -1, esteem_cost: int = -1, state: StringName = &"pending") -> void:
	if not _contracts.has(contract_id):
		push_warning("Phone.show_change_request: unknown contract '%s'." % contract_id)
		return
	_warn_unknown_change_state("show_change_request", request_id, state)
	var old: Dictionary = _change_requests.get(request_id, {})
	if old.is_empty():
		_change_order.append(request_id)
	var contract: Dictionary = _contracts[contract_id]
	_change_requests[request_id] = {
		"contract_id": contract_id, "client": contract["client"], "project": contract["summary"],
		"body": body if not body.is_empty() else "—",
		"work_percent": work_percent, "price_percent": price_percent, "esteem_cost": esteem_cost,
		"state": state, "pending": old["pending"] if not old.is_empty() and old["state"] == state else &"",
		"seq": _next_seq() if old.is_empty() else old["seq"],
	}
	_sync_app()
	if old.is_empty() and state == &"pending":
		_notify(change_request_app, "Cambio de alcance · %s" % contract["client"], _change_requests[request_id]["body"])


## Changes the state of a change request. It is also the answer to Aceptar / Negociar /
## Rechazar: it ends the pending state, even with the same state (answer refused).
func set_change_request_state(request_id: StringName, state: StringName) -> void:
	if not _change_requests.has(request_id):
		push_warning("Phone.set_change_request_state: unknown change request '%s'." % request_id)
		return
	_warn_unknown_change_state("set_change_request_state", request_id, state)
	_change_requests[request_id]["state"] = state
	_change_requests[request_id]["pending"] = &""
	_sync_app()


## Takes a change request off Crews.
func remove_change_request(request_id: StringName) -> void:
	if not _change_requests.has(request_id):
		push_warning("Phone.remove_change_request: unknown change request '%s'." % request_id)
		return
	_change_requests.erase(request_id)
	_change_order.erase(request_id)
	_sync_app()


## Change requests in arrival order (read-only copy): {id, contract_id, client, project,
## body, work_percent, price_percent, esteem_cost, state, pending, seq}.
func get_change_requests() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for request_id in _change_order:
		var entry: Dictionary = _change_requests[request_id].duplicate()
		entry["id"] = request_id
		list.append(entry)
	return list


## Aggregated reputation, shown in Crews as data only ("Reputación general · 64/100").
## The GDD calls it informative: each client's relationship decides its offers. A
## negative value shows "—". Until the first call nothing is shown.
func set_reputation(reputation: int) -> void:
	_reputation = reputation
	_reputation_known = true
	_sync_app()


## Last reputation received (-1 before the first one).
func get_reputation() -> int:
	return _reputation


## The client's answer after a delivery of [param contract_id] (NPC-005), in its Mensajes
## thread. The domain says what happened: [param late_label] how late it arrived, already
## formatted ("1 día"; empty = on time), [param quality] the delivered quality (-1 = not
## known) and [param low_quality] whether it is below what the client expected. The
## bubble names them under the text, so the player links the answer to the delivery.
## An empty [param body] uses [member delivery_reply_texts]. Re-using a
## [param message_id] replaces it. An unknown project is ignored with a warning.
func add_delivery_reply(message_id: StringName, contract_id: StringName, body: String, late_label: String = "", quality: int = -1, low_quality: bool = false, unread: bool = true) -> void:
	if not _contracts.has(contract_id):
		push_warning("Phone.add_delivery_reply: unknown contract '%s'." % contract_id)
		return
	var contract: Dictionary = _contracts[contract_id]
	var late: bool = not late_label.is_empty()
	var key: StringName = &"good"
	if late and low_quality:
		key = &"late_low_quality"
	elif late:
		key = &"late"
	elif low_quality:
		key = &"low_quality"
	var text: String = body if not body.is_empty() else delivery_reply_texts.get(key, "")
	var notes := PackedStringArray(["Entrega: %s" % contract["summary"]])
	notes.append(("Llegó tarde: %s" % late_label) if late else "Llegó a tiempo")
	if quality >= 0:
		var quality_text: String = "Calidad: %d/100" % quality
		if contract["expected_quality"] >= 0:
			quality_text += " · esperaba %d" % contract["expected_quality"]
		notes.append(quality_text + (" · baja" if low_quality else ""))
	elif low_quality:
		notes.append("Calidad: baja")
	_add_chat(message_id, contract["client"], text, unread, false, false, {
		"delivery": {"contract_id": contract_id, "late": late_label, "quality": quality, "low_quality": low_quality},
		"delivery_note": notes,
	})


func _warn_unknown_change_state(method: String, request_id: StringName, state: StringName) -> void:
	if not CHANGE_REQUEST_STATES.has(state):
		push_warning("Phone.%s: unknown state '%s' for '%s'; shown as received, no actions." % [method, state, request_id])


func _on_change_request_requested(request_id: StringName, action: StringName) -> void:
	if not _change_requests.has(request_id) or not [&"accept", &"negotiate", &"reject"].has(action):
		return
	var request: Dictionary = _change_requests[request_id]
	if request["pending"] != &"" or request["state"] != &"pending":
		return
	request["pending"] = action   # presentation state; the domain answers
	_sync_app()
	match action:
		&"accept":
			change_request_accept_requested.emit(request_id)
		&"negotiate":
			change_request_negotiate_requested.emit(request_id)
		&"reject":
			change_request_reject_requested.emit(request_id)


# --- Team view (#138) -----------------------------------------------------------

## Company stage: `&"freelancer"`, `&"startup"` or `&"enterprise"`. It only decides which
## tool levels show as locked ([member tool_unlock_stage]). An unknown stage is kept as
## received (warning) and unlocks nothing beyond Freelancer.
func set_company_stage(stage: StringName) -> void:
	if not TeamStyle.STAGES.has(stage):
		push_warning("Phone.set_company_stage: unknown stage '%s'; shown as received." % stage)
	_stage = stage
	_sync_team()
	_sync_messages()   # Redactar / Solicitudes depend on the stage (#176)


## Shows (or replaces) a candidate of the day. [param role]: `&"development"`,
## `&"coordination"` or `&"acquisition"`; [param level]: `&"junior"`, `&"intermediate"` or
## `&"senior"`; [param attributes]: `productivity`, `social`, `discipline`, `scrolltok`
## (GDD tabla 20). Missing or negative values show as "—". Shown as received; a new call
## for a candidate waiting on a hire is the answer "refused".
func show_candidate(candidate_id: StringName, display_name: String, role: StringName, level: StringName, salary: int, attributes: Dictionary) -> void:
	if not _candidates.has(candidate_id):
		_candidate_order.append(candidate_id)
	_candidates[candidate_id] = {
		"name": display_name if not display_name.is_empty() else "—", "role": role, "level": level,
		"salary": salary, "attributes": _attributes(attributes), "pending": false,
	}
	_sync_team()


## Takes a candidate off the list (hired, or the day changed).
func remove_candidate(candidate_id: StringName) -> void:
	if not _candidates.has(candidate_id):
		push_warning("Phone.remove_candidate: unknown candidate '%s'." % candidate_id)
		return
	_candidates.erase(candidate_id)
	_candidate_order.erase(candidate_id)
	_sync_team()


## Shows (or replaces) a hired employee: station and project by id (`&""` = none; an id
## the phone does not know shows "—"), [param status] (`&"working"`, `&"distracted"`,
## `&"idle"`, `&"off_shift"`, `&"in_meeting"`; others are shown as received) and the same
## data as a candidate. It is also the answer to an assign or fire request: it ends the
## pending state. [param extras] is optional: `experience_hours` (worked hours, float; a
## missing or negative value shows "—") and `project_etas` (`{project_id: String}`, the
## domain's ETA text per assignable project, shown on the card and in the project list).
func show_employee(employee_id: StringName, display_name: String, role: StringName, level: StringName, salary: int, station_id: StringName, project_id: StringName, status: StringName, attributes: Dictionary, extras: Dictionary = {}) -> void:
	if not _employees.has(employee_id):
		_employee_order.append(employee_id)
	var etas: Dictionary = {}
	for key in extras.get("project_etas", {}):
		etas[StringName(key)] = str(extras["project_etas"][key])
	_employees[employee_id] = {
		"name": display_name if not display_name.is_empty() else "—", "role": role, "level": level,
		"salary": salary, "station_id": station_id, "project_id": project_id, "status": status,
		"attributes": _attributes(attributes), "pending": &"",
		"experience_hours": float(extras.get("experience_hours", -1.0)), "project_etas": etas,
	}
	_sync_team()


## Changes only the state shown (working, distracted…). A pending request stays pending.
func set_employee_status(employee_id: StringName, status: StringName) -> void:
	if not _employees.has(employee_id):
		push_warning("Phone.set_employee_status: unknown employee '%s'." % employee_id)
		return
	_employees[employee_id]["status"] = status
	_sync_team()


## Takes an employee off the team (fired, resigned or left).
func remove_employee(employee_id: StringName) -> void:
	if not _employees.has(employee_id):
		push_warning("Phone.remove_employee: unknown employee '%s'." % employee_id)
		return
	_employees.erase(employee_id)
	_employee_order.erase(employee_id)
	_sync_team()


## Shows (or replaces) a work station: [param tool_level] 0-3 as in presentation_computer
## (-1 = no paid tool) and whether it is [param free] for a new hire (the domain decides:
## the player's own station is never free). Hiring is enabled only while one is free.
## It is also the answer to a tool change request.
func show_station(station_id: StringName, label: String, tool_level: int, free: bool) -> void:
	if not _stations.has(station_id):
		_station_order.append(station_id)
	_stations[station_id] = {"label": label if not label.is_empty() else "—", "tool_level": tool_level, "free": free, "pending_level": NO_TOOL_PENDING}
	_sync_team()


func remove_station(station_id: StringName) -> void:
	if not _stations.has(station_id):
		push_warning("Phone.remove_station: unknown station '%s'." % station_id)
		return
	_stations.erase(station_id)
	_station_order.erase(station_id)
	_sync_team()


## Opens the team view, in the app that hosts it ([member team_app]).
func open_team() -> void:
	open_app(team_app)
	if _current_app == team_app and _app_node.has_method(&"open_team"):
		_app_node.call(&"open_team")


## Whether the team view (Equipo) is open inside [member team_app]. Opening the
## app alone shows its chats, not the team.
func is_team_open() -> bool:
	return _current_app == team_app and _app_node != null and _app_node.has_method(&"is_team_open") \
		and bool(_app_node.call(&"is_team_open"))


## Whole Enterprise policy as the domain has it (#203): `&"min_profit"` (lucas),
## `&"viable_deadline"` (days), `&"max_difficulty"`, `&"station_reserve"` (stations).
## It is also the answer to a value or toggle request. Unknown ids are ignored.
func set_policy(policy_id: StringName, value: int, enabled: bool) -> void:
	if not _policies.has(policy_id):
		push_warning("Phone.set_policy: unknown policy '%s'." % policy_id)
		return
	_policies[policy_id] = {"value": value, "known": true, "enabled": enabled, "pending": &""}
	_sync_team()


## Adds one line to the policy screen's decision log (AUT-003), newest first; it keeps
## the latest [constant POLICY_LOG_LIMIT], apart from the Crews history. The domain
## writes the text and decides [param notify]: a banner in [member team_app] with it.
func add_policy_log(text: String, notify: bool = false) -> void:
	_policy_log.insert(0, text)
	if _policy_log.size() > POLICY_LOG_LIMIT:
		_policy_log.resize(POLICY_LOG_LIMIT)
	_sync_team()
	if notify:
		_notify(team_app, "Políticas", text)


## Marks an offer that the active policies would accept (the domain decides). The card
## says "Tus políticas la aceptarían"; the player can still reject it by hand.
func set_offer_policy_match(offer_id: StringName, matches: bool) -> void:
	if not _offers.has(offer_id):
		push_warning("Phone.set_offer_policy_match: unknown offer '%s'." % offer_id)
		return
	_offers[offer_id]["policy_match"] = matches
	_sync_app()


## Shows (or replaces) a daily meeting of an active project (ASE-023). [param due_label]
## comes formatted; empty uses [member meeting_due_label]. [param state]: `&"pending"`,
## `&"attended"`, `&"skipped"`, `&"delegated"`, `&"expired"` (others: shown, no
## actions). A new pending meeting notifies in Crews. It ends a pending request.
func show_daily_meeting(meeting_id: StringName, project_id: StringName, due_label: String = "", state: StringName = &"pending") -> void:
	var is_new: bool = not _meetings.has(meeting_id)
	if is_new:
		_meeting_order.append(meeting_id)
	_warn_unknown_meeting_state("show_daily_meeting", meeting_id, state)
	_meetings[meeting_id] = {"project_id": project_id, "due": due_label, "state": state, "pending": &""}
	_sync_team()
	if is_new and state == &"pending" and _banner != null and not _muted and _current_app != &"crews" and is_visible_in_tree():
		var meeting: Dictionary = get_daily_meetings()[_meeting_order.find(meeting_id)]
		_show_banner(&"crews", "Reunión diaria · %s" % meeting["project_label"], "Vence a las %s" % meeting["due"])
		_banner_opens_meetings = true


## Changes the state of a daily meeting. It is also the answer to Atender / Saltar /
## Delegar: it ends the pending state, even with the same state (request refused).
func set_daily_meeting_state(meeting_id: StringName, state: StringName) -> void:
	if not _meetings.has(meeting_id):
		push_warning("Phone.set_daily_meeting_state: unknown meeting '%s'." % meeting_id)
		return
	_warn_unknown_meeting_state("set_daily_meeting_state", meeting_id, state)
	_meetings[meeting_id]["state"] = state
	_meetings[meeting_id]["pending"] = &""
	_sync_team()


func remove_daily_meeting(meeting_id: StringName) -> void:
	if not _meetings.has(meeting_id):
		push_warning("Phone.remove_daily_meeting: unknown meeting '%s'." % meeting_id)
		return
	_meetings.erase(meeting_id)
	_meeting_order.erase(meeting_id)
	_sync_team()


## Opens the daily meetings in Crews. The team view can live in another app.
func open_meetings() -> void:
	open_app(&"crews")
	if _current_app == &"crews" and _app_node.has_method(&"open_meetings"):
		_app_node.call(&"open_meetings")


## Meetings in arrival order (read-only copy): {id, project_id, project_label, opens,
## due, state, pending (`&""`, `&"attend"`, `&"skip"`, `&"delegate"`)}.
func get_daily_meetings() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for meeting_id in _meeting_order:
		var entry: Dictionary = _meetings[meeting_id].duplicate()
		entry["id"] = meeting_id
		var project_id: StringName = entry["project_id"]
		entry["project_label"] = _project_label(project_id) if _contracts.has(project_id) else "—"
		entry["opens"] = meeting_open_label
		if String(entry["due"]).is_empty():
			entry["due"] = meeting_due_label
		list.append(entry)
	return list


## Whether Delegar is offered: Enterprise with a coordination employee on the payroll
## (OQ-25, OQ-37).
func can_delegate_meetings() -> bool:
	if _stage != &"enterprise":
		return false
	for employee in _employees.values():
		if employee["role"] in [&"coordination", &"administrative"]:
			return true
	return false


## Everything the team view shows (read-only copy): {stage, candidates, employees,
## stations, projects, tools, free_stations, hire_slots, policies, policies_locked}. Employees carry `station_label`
## and `project_label`; stations carry `occupant`; `hire_slots` = free stations minus
## the hires already requested.
func set_hiring_capacity(capacity: int) -> void:
	_hiring_capacity = capacity
	_sync_team()


func get_team() -> Dictionary:
	var candidates: Array[Dictionary] = []
	var pending_hires: int = 0
	for candidate_id in _candidate_order:
		var entry: Dictionary = _candidates[candidate_id].duplicate(true)
		entry["id"] = candidate_id
		candidates.append(entry)
		if entry["pending"]:
			pending_hires += 1
	var projects: Array[Dictionary] = []
	for contract_id in _contract_order:
		if ASSIGNABLE_STATES.has(_contracts[contract_id]["state"]):
			projects.append({"id": contract_id, "label": _project_label(contract_id)})
	var employees: Array[Dictionary] = []
	var occupants: Dictionary[StringName, String] = {}
	for employee_id in _employee_order:
		var entry: Dictionary = _employees[employee_id].duplicate(true)
		entry["id"] = employee_id
		var station_id: StringName = entry["station_id"]
		entry["station_label"] = _stations[station_id]["label"] if _stations.has(station_id) else "—"
		entry["project_label"] = "Sin proyecto" if entry["project_id"] == &"" else (_project_label(entry["project_id"]) if _contracts.has(entry["project_id"]) else "—")
		employees.append(entry)
		occupants[station_id] = entry["name"]
	var stations: Array[Dictionary] = []
	var free: int = 0
	for station_id in _station_order:
		var entry: Dictionary = _stations[station_id].duplicate()
		entry["id"] = station_id
		entry["occupant"] = occupants.get(station_id, "")
		stations.append(entry)
		if entry["free"]:
			free += 1
	if _hiring_capacity >= 0:
		free = mini(free, _hiring_capacity)
	var stage_index: int = maxi(0, TeamStyle.STAGES.find(_stage))
	var tools: Array[Dictionary] = []
	for level in TeamStyle.TOOL_NAMES.size():
		var unlock: StringName = tool_unlock_stage[level] if level < tool_unlock_stage.size() else &"freelancer"
		tools.append({"level": level, "name": TeamStyle.tool_name(level), "price": TeamStyle.TOOL_PRICES[level],
			"unlock_stage": unlock, "locked": TeamStyle.STAGES.find(unlock) > stage_index})
	var policies: Array[Dictionary] = []
	for policy_id in TeamStyle.POLICIES:
		var entry: Dictionary = _policies[policy_id].duplicate()
		var limits: Vector3i = policy_ranges.get(policy_id, Vector3i(0, 0, 1))
		entry["id"] = policy_id
		entry["min"] = limits.x
		entry["max"] = limits.y
		entry["step"] = limits.z
		policies.append(entry)
	return {
		"stage": _stage, "candidates": candidates, "employees": employees, "stations": stations,
		"projects": projects, "tools": tools, "free_stations": free, "hire_slots": free - pending_hires,
		"policies": policies, "policies_locked": _stage != &"enterprise",
		"policy_log": Array(_policy_log),
	}


## Shows the muted state (status bar pill and crossed-out bell).
func set_muted(muted: bool) -> void:
	_muted = muted
	if muted and _banner != null:
		_banner.dismiss()
	_refresh_status()
	_flush_deadlines.call_deferred()


## In-game clock shown in the status bar, already formatted. Empty hides it.
func set_status_time(text: String) -> void:
	_status_time = text
	_refresh_status()


## The name and headline the finished LinkedOut profile shows, as R1 restores
## them from the save. Display only.
func set_linkedout_profile_text(display_name: String, headline: String) -> void:
	_linkedout_text = PackedStringArray([display_name, headline])
	_sync_app()


## [name, headline] of the LinkedOut profile; empty strings before it is sent.
func get_linkedout_profile_text() -> PackedStringArray:
	return _linkedout_text.duplicate()


## false: LinkedOut shows the "create profile" form. true: the finished profile
## and the (always empty) inbox.
func set_linkedout_profile_sent(sent: bool) -> void:
	_linkedout_sent = sent
	_sync_app()


## Shows whether the ScrollTok feed is running (also used to stop it on leave/close).
## A repeated true keeps the session (and its single stop request). If the
## confirmation arrives after the player left ScrollTok or the phone was hidden
## (late domain answer), the phone asks to stop right away.
func set_scrolltok_active(active: bool) -> void:
	var new_session: bool = active and not _scrolltok_active
	_scrolltok_active = active
	if not active or new_session:
		_scrolltok_stop_sent = false  # Only a false -> true change starts a new session.
	_sync_app()
	if active and (_current_app != &"scrolltok" or not is_visible_in_tree()):
		_stop_scrolltok_if_active()


## Song titles (from R5 content through R1). The GCD defines five; any count is shown.
func set_stopify_tracks(titles: PackedStringArray) -> void:
	_stopify_tracks = titles.duplicate()
	if _stopify_track >= _stopify_tracks.size():
		_stopify_track = -1
		_stopify_playing = false
	_sync_app()


## Current song (-1 = none) and play / pause state. An index outside the list is
## shown as -1 with a warning.
func set_stopify_state(track_index: int, playing: bool) -> void:
	if track_index < -1 or track_index >= _stopify_tracks.size():
		push_warning("Phone.set_stopify_state: track %d is outside the %d-song list." % [track_index, _stopify_tracks.size()])
		track_index = -1
	_stopify_track = track_index
	_stopify_playing = playing and track_index >= 0
	_sync_app()


## Stopify state shown: {track, playing, tracks}. Read-only copy (tests).
func get_stopify_state() -> Dictionary:
	return {"track": _stopify_track, "playing": _stopify_playing, "tracks": _stopify_tracks.duplicate()}


## Whether ScrollTok is shown as running (the last set_scrolltok_active).
func is_scrolltok_active_shown() -> bool:
	return _scrolltok_active


# --- Navigation --------------------------------------------------------------

## Opens [param app_id] as a child scene. Unknown ids are ignored with a warning.
func open_app(app_id: StringName) -> void:
	if not APP_IDS.has(app_id):
		push_warning("Phone.open_app: unknown app '%s'." % app_id)
		return
	if app_id == _current_app:
		return
	_close_current_app()
	var scene: PackedScene = app_scenes.get(app_id, DEFAULT_APP_SCENES.get(app_id, PLACEHOLDER_APP))
	_app_node = scene.instantiate() as Control
	_app_node.name = "%sApp" % APP_NAMES[app_id]
	if _app_node.has_method(&"configure"):
		_app_node.call(&"configure", app_id, APP_NAMES[app_id])
	if "reduce_motion" in _app_node:
		_app_node.set(&"reduce_motion", reduce_motion)
	if _app_node.has_signal(&"message_opened"):
		var opened_signal: Signal = chat_message_opened if app_id == &"chateo" else crews_message_opened
		_app_node.connect(&"message_opened", func(message_id: StringName) -> void: opened_signal.emit(message_id))
	if _app_node.has_signal(&"offer_accept_requested"):
		_app_node.connect(&"offer_accept_requested", _on_offer_requested.bind(true))
	if _app_node.has_signal(&"offer_reject_requested"):
		_app_node.connect(&"offer_reject_requested", _on_offer_requested.bind(false))
	if _app_node.has_signal(&"delivery_requested"):
		_app_node.connect(&"delivery_requested", _on_contract_requested.bind(&"deliver"))
	if _app_node.has_signal(&"cancel_requested"):
		_app_node.connect(&"cancel_requested", _on_contract_requested.bind(&"cancel"))
	if _app_node.has_signal(&"recovery_requested"):
		_app_node.connect(&"recovery_requested", _on_contract_requested.bind(&"recover"))
	if _app_node.has_signal(&"hire_requested"):
		_app_node.connect(&"hire_requested", _on_hire_requested)
		_app_node.connect(&"assign_requested", _on_employee_requested.bind(&"assign"))
		_app_node.connect(&"fire_requested", _on_employee_requested.bind(&"", &"fire"))
		_app_node.connect(&"tool_change_requested", _on_tool_requested)
	if _app_node.has_signal(&"policy_value_requested"):
		_app_node.connect(&"policy_value_requested", _on_policy_requested.bind(&"value"))
		_app_node.connect(&"policy_toggle_requested", func(id: StringName, on: bool) -> void: _on_policy_requested(id, 1 if on else 0, &"toggle"))
		_app_node.connect(&"meeting_attend_requested", _on_meeting_requested.bind(&"attend"))
		_app_node.connect(&"meeting_skip_requested", _on_meeting_requested.bind(&"skip"))
		_app_node.connect(&"meeting_delegate_requested", _on_meeting_requested.bind(&"delegate"))
	if app_id == &"scrolltok" and _app_node.has_signal(&"start_requested"):
		if _app_node.has_method(&"set_clip_streams"):
			_app_node.set_clip_streams(_scrolltok_streams, _scrolltok_posts, _scrolltok_reactions)
		if _app_node.has_signal(&"clip_swiped"):
			_app_node.clip_swiped.connect(scrolltok_swiped.emit)
		_app_node.connect(&"start_requested", func() -> void: scrolltok_start_requested.emit())
	if app_id == &"stopify" and _app_node.has_signal(&"play_requested"):
		_app_node.connect(&"play_requested", func(index: int) -> void: stopify_play_requested.emit(index))
		_app_node.connect(&"pause_requested", func() -> void: stopify_pause_requested.emit())
	if app_id == &"linterna" and _app_node.has_signal(&"flashlight_change_requested"):
		_app_node.connect(&"flashlight_change_requested", _on_flashlight_requested)
		if _app_node.has_method(&"set_on"):
			_app_node.call(&"set_on", _flashlight_on)
	if _app_node.has_signal(&"outreach_requested"):
		_app_node.connect(&"outreach_requested", _on_outreach_requested)
	if _app_node.has_signal(&"reply_requested"):
		_app_node.connect(&"reply_requested", _on_reply_requested)
	if _app_node.has_signal(&"profile_submitted"):
		_app_node.connect(&"profile_submitted", _on_profile_submitted)
	if _app_node.has_signal(&"change_request_requested"):
		_app_node.connect(&"change_request_requested", _on_change_request_requested)
	_content.add_child(_app_node)
	_current_app = app_id
	_sync_app()
	_app_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _banner != null and _banner.get_app_id() == app_id:
		_banner.dismiss()
	_home.hide()
	_animate_in(_app_node)
	_focus_later.call_deferred(_back_button)
	if app_id == &"scrolltok" and not _scrolltok_streams.is_empty():
		scrolltok_start_requested.emit()


func set_scrolltok_streams(streams: Array[VideoStream], posts: Dictionary = {}) -> void:
	_scrolltok_streams = streams.duplicate()
	_scrolltok_posts = posts


func use_physical_screen_layout() -> void:
	$Case.hide()
	var margin := $ScreenMargin as MarginContainer
	for side in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 0)
	var panel := $ScreenMargin/Screen as Panel
	var background := StyleBoxFlat.new()
	background.bg_color = Color("261d39")
	panel.add_theme_stylebox_override(&"panel", background)
	($ScreenMargin/Screen/Wallpaper as Control).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var navbar := $ScreenMargin/Screen/Layout/NavBar as MarginContainer
	navbar.add_theme_constant_override(&"margin_bottom", 9)
	navbar.add_theme_constant_override(&"margin_top", 5)


func set_scrolltok_focus(amount: float) -> void:
	var was_focused: bool = _scrolltok_focus >= 0.65
	_scrolltok_focus = amount
	var opacity := 1.0 - smoothstep(0.2, 0.86, amount)
	for bar: Control in [$ScreenMargin/Screen/Layout/StatusBar, $ScreenMargin/Screen/Layout/NavBar]:
		bar.modulate.a = opacity
		bar.visible = opacity > 0.0
	if amount >= 0.65 and is_instance_valid(_banner) and _banner.visible:
		_banner.dismiss()
	if was_focused and amount < 0.65:
		_flush_deadlines.call_deferred()


func scroll_feed(forward: bool) -> void:
	if _current_app != &"scrolltok" or not _scrolltok_active or not is_instance_valid(_app_node):
		return
	if forward:
		_app_node.next_clip()
	elif _app_node.has_method(&"previous_clip"):
		_app_node.previous_clip()


## Opens the contracts view, in the app that hosts it ([member contracts_app]).
func open_contracts() -> void:
	open_app(contracts_app)
	if _current_app == contracts_app and _app_node.has_method(&"open_contracts"):
		_app_node.call(&"open_contracts")


## Returns to the home screen (no signal: navigation is presentation-only).
func go_home() -> void:
	if _current_app == &"":
		return
	_close_current_app()
	_home.reset_search()
	_home.show()
	_animate_in(_home)
	_home.focus_first()


## Back: inside an app first (if it has its own back, e.g. a Crews conversation),
## then from the app to home; from home it asks to close the phone.
func go_back() -> void:
	if _current_app == &"":
		request_close()
	elif _app_node != null and _app_node.has_method(&"handle_back") and _app_node.call(&"handle_back"):
		return
	else:
		go_home()


## Emits the close intent (stopping ScrollTok first if it was active).
func request_close() -> void:
	_stop_scrolltok_if_active()
	phone_close_requested.emit()


## `&""` on the home screen, otherwise the open app id.
func get_current_app() -> StringName:
	return _current_app


## Mirrors the viewmodel flashlight in the Linterna app while it is open.
func set_flashlight_state(on: bool) -> void:
	_flashlight_on = on
	if _current_app == &"linterna" and _app_node != null and _app_node.has_method(&"set_on"):
		_app_node.call(&"set_on", on)


func is_flashlight_on() -> bool:
	return _flashlight_on


func _on_flashlight_requested(on: bool) -> void:
	_flashlight_on = on
	flashlight_change_requested.emit(on)


## Unread Crews messages shown in the badge.
func get_unread_count() -> int:
	var count: int = 0
	for message in _messages.values():
		if message["unread"]:
			count += 1
	return count


## Messages newest first, as shown by the Crews app (#14): Array of
## {id, sender, body, unread}. Read-only copy.
## Up to 3 reply options for a Crews or Chateo message (texts from R5). The player
## cannot type freely. More than 3 are cut with a warning; empty removes them.
func set_reply_options(message_id: StringName, options: PackedStringArray) -> void:
	if not _messages.has(message_id) and not _chat_messages.has(message_id):
		push_warning("Phone.set_reply_options: unknown message '%s'." % message_id)
		return
	_reply_pending.erase(message_id)
	if options.is_empty():
		_reply_options.erase(message_id)
	else:
		if options.size() > 3:
			push_warning("Phone.set_reply_options: %d options for '%s'; showing the first 3." % [options.size(), message_id])
		_reply_options[message_id] = options.slice(0, 3)
	_sync_app()


## Reply options currently offered for a message (tests).
func get_reply_options(message_id: StringName) -> PackedStringArray:
	return _reply_options.get(message_id, PackedStringArray())


## Unread Chateo messages shown in its badge.
func get_chat_unread_count() -> int:
	var count: int = 0
	for message in _chat_messages.values():
		if message["unread"]:
			count += 1
	return count


## Chateo messages newest first: {id, sender, body, unread, seq}. Read-only copy.
func get_chat_messages() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for message_id in _chat_order:
		var entry: Dictionary = _chat_messages[message_id].duplicate()
		entry["id"] = message_id
		list.append(entry)
	return list


func get_crews_messages() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for message_id in _message_order:
		var entry: Dictionary = _messages[message_id].duplicate()
		entry["id"] = message_id
		list.append(entry)
	return list


## Offers in arrival order, as shown by Crews: Array of
## {id, client, summary, payment, deadline, work_required, expected_quality, difficulty,
## pending, seq}. Read-only copy.
func get_contract_offers() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for offer_id in _offer_order:
		var entry: Dictionary = _offers[offer_id].duplicate()
		entry["id"] = offer_id
		list.append(entry)
	return list


## Projects in arrival order, as shown by the contracts view: Array of {id, client,
## summary, payment, deadline, work_required, work_done, expected_quality, difficulty,
## state, pending (`&""`, `&"deliver"` or `&"cancel"`), hours_left, near}. Read-only copy.
func get_contracts() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for contract_id in _contract_order:
		var entry: Dictionary = _contracts[contract_id].duplicate()
		entry["id"] = contract_id
		entry["near"] = _is_near_deadline(contract_id)
		list.append(entry)
	return list


func is_muted_shown() -> bool:
	return _muted_pill.visible


## Whether the pop-up notification banner is on screen (tests).
func is_banner_shown() -> bool:
	return _banner != null and _banner.visible


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var wants_back: bool = event.is_action_pressed(&"ui_cancel")
	if InputMap.has_action(&"ui_back") and event.is_action_pressed(&"ui_back"):
		wants_back = true
	if wants_back:
		get_viewport().set_input_as_handled()
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused is LineEdit:
			focused.release_focus()  # First Esc leaves the text field.
		else:
			go_back()


func _close_current_app() -> void:
	if _current_app == &"scrolltok":
		_stop_scrolltok_if_active()
	if _app_node != null:
		_app_node.queue_free()
		_content.remove_child(_app_node)
		_app_node = null
	_current_app = &""


func _on_profile_submitted(display_name: String, headline: String) -> void:
	_linkedout_text = PackedStringArray([display_name, headline])
	linkedout_profile_submitted.emit(display_name, headline)


func _on_offer_requested(offer_id: StringName, accept: bool) -> void:
	if not _offers.has(offer_id) or _offers[offer_id]["pending"]:
		return
	if not accept and _locked.has(offer_id):
		return
	_offers[offer_id]["pending"] = true  # Presentation state only; the domain removes it.
	_sync_app()   # the same offer is in the conversation and in the contracts view
	if accept:
		contract_accept_requested.emit(offer_id)
	else:
		contract_reject_requested.emit(offer_id)


## The card already checks that the received state allows it; here only the pending
## mark is set (presentation state) and the intent is emitted.
func _on_contract_requested(contract_id: StringName, action: StringName) -> void:
	if not _contracts.has(contract_id) or _contracts[contract_id]["pending"] != &"":
		return
	if action == &"cancel" and _locked.has(contract_id):
		return
	_contracts[contract_id]["pending"] = action
	_sync_contracts()
	if action == &"deliver":
		delivery_requested.emit(contract_id)
	elif action == &"recover":
		recovery_requested.emit(contract_id)
	else:
		contract_cancel_requested.emit(contract_id)


func _on_hire_requested(candidate_id: StringName) -> void:
	if not _candidates.has(candidate_id) or _candidates[candidate_id]["pending"] or get_team()["hire_slots"] <= 0:
		return
	_candidates[candidate_id]["pending"] = true   # presentation state; the domain answers
	_sync_team()
	hire_requested.emit(candidate_id)


func _on_employee_requested(employee_id: StringName, project_id: StringName, action: StringName) -> void:
	if not _employees.has(employee_id) or _employees[employee_id]["pending"] != &"":
		return
	_employees[employee_id]["pending"] = action
	_sync_team()
	if action == &"assign":
		assign_requested.emit(employee_id, project_id)
	else:
		fire_requested.emit(employee_id)


func _on_tool_requested(station_id: StringName, tool_level: int) -> void:
	if not _stations.has(station_id) or _stations[station_id]["pending_level"] != NO_TOOL_PENDING:
		return
	var tools: Array = get_team()["tools"]
	if tool_level < 0 or tool_level >= tools.size() or tools[tool_level]["locked"] or tool_level == _stations[station_id]["tool_level"]:
		return
	_stations[station_id]["pending_level"] = tool_level
	_sync_team()
	tool_change_requested.emit(station_id, tool_level)


func _on_policy_requested(policy_id: StringName, value: int, action: StringName) -> void:
	if _stage != &"enterprise" or not _policies.has(policy_id) or _policies[policy_id]["pending"] != &"":
		return
	_policies[policy_id]["pending"] = action
	_sync_team()
	if action == &"value":
		policy_value_requested.emit(policy_id, value)
	else:
		policy_toggle_requested.emit(policy_id, value == 1)


func _on_meeting_requested(meeting_id: StringName, action: StringName) -> void:
	if not _meetings.has(meeting_id) or _meetings[meeting_id]["pending"] != &"" or _meetings[meeting_id]["state"] != &"pending":
		return
	if action == &"delegate" and not can_delegate_meetings():
		return
	_meetings[meeting_id]["pending"] = action
	_sync_team()
	match action:
		&"attend":
			meeting_attend_requested.emit(meeting_id)
		&"skip":
			meeting_skip_requested.emit(meeting_id)
		_:
			meeting_delegate_requested.emit(meeting_id)


func _warn_unknown_meeting_state(method: String, meeting_id: StringName, state: StringName) -> void:
	if not MEETING_STATES.has(state):
		push_warning("Phone.%s: unknown state '%s' for '%s'; shown as received, no actions." % [method, state, meeting_id])


func _project_label(contract_id: StringName) -> String:
	var contract: Dictionary = _contracts[contract_id]
	return "%s · %s" % [contract["client"], contract["summary"]]


## Attributes with StringName keys and int values; anything else shows as "—".
func _attributes(attributes: Dictionary) -> Dictionary:
	var clean: Dictionary = {}
	for key in attributes:
		var value: Variant = attributes[key]
		if value is int or value is float:
			clean[StringName(key)] = int(value)
	return clean


func _warn_unknown_state(method: String, contract_id: StringName, state: StringName) -> void:
	if not CONTRACT_STATES.has(state):
		push_warning("Phone.%s: unknown state '%s' for '%s'; shown as received, no actions." % [method, state, contract_id])


func _is_near_deadline(contract_id: StringName) -> bool:
	var contract: Dictionary = _contracts[contract_id]
	return DEADLINE_STATES.has(contract["state"]) and contract["hours_left"] <= deadline_warning_hours


## Queues the near-deadline warning the first time a project gets close.
func _check_deadline(contract_id: StringName) -> void:
	if not _is_near_deadline(contract_id):
		_deadline_flagged.erase(contract_id)
		_deadline_queue.erase(contract_id)
	elif not _deadline_flagged.has(contract_id):
		_deadline_flagged[contract_id] = true
		_deadline_queue.append(contract_id)
		deadline_warning_raised.emit(contract_id)
		_flush_deadlines.call_deferred()   # one banner for all the projects of this frame


## Stops active ScrollTok when the phone becomes hidden and retries queued warnings
## when its visibility changes.
func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_stop_scrolltok_if_active()
	_flush_deadlines()


## Shows the queued warnings in one banner. While the phone is muted, hidden, or the
## player is focused on ScrollTok, they wait until the player can see them.
func _flush_deadlines() -> void:
	if (
		_deadline_queue.is_empty()
		or _banner == null
		or _muted
		or not is_visible_in_tree()
		or _scrolltok_focus >= 0.65
	):
		return
	var first: Dictionary = _contracts[_deadline_queue[0]]
	if _deadline_queue.size() == 1:
		_show_banner(contracts_app, "Vence pronto · %s" % first["client"], "Entrega: %s" % first["deadline"])
	else:
		var clients: PackedStringArray = []
		for contract_id in _deadline_queue:
			clients.append(_contracts[contract_id]["client"])
		_show_banner(contracts_app, "%d proyectos vencen pronto" % _deadline_queue.size(), ", ".join(clients))
	_banner_opens_contracts = true
	_deadline_queue.clear()


func _on_banner_opened(app_id: StringName) -> void:
	if _banner_opens_meetings:
		open_meetings()
	elif _banner_opens_contracts:
		open_contracts()
	else:
		open_app(app_id)


func _on_reply_requested(message_id: StringName, option_index: int) -> void:
	if not _reply_options.has(message_id) or _reply_pending.has(message_id):
		return
	if option_index < 0 or option_index >= _reply_options[message_id].size():
		return
	_reply_pending[message_id] = option_index   # presentation state; the domain answers
	if _chat_messages.has(message_id):
		chat_reply_chosen.emit(message_id, option_index)
	else:
		crews_reply_chosen.emit(message_id, option_index)
	_sync_app()


## Pushes the stored state into the open app (apps are freed when left).
func _sync_app() -> void:
	if _app_node == null:
		return
	if _app_node.has_method(&"set_profile_text"):
		_app_node.call(&"set_profile_text", _linkedout_text[0], _linkedout_text[1])
	if _app_node.has_method(&"set_profile_sent"):
		_app_node.call(&"set_profile_sent", _linkedout_sent)
	if _app_node.has_method(&"set_messages"):
		_app_node.call(&"set_messages", get_chat_messages() if _current_app == &"chateo" else get_crews_messages())
	if _app_node.has_method(&"set_offers"):
		_app_node.call(&"set_offers", get_contract_offers())   # the app ignores them in Crews
	if _app_node.has_method(&"set_change_requests"):   # #189: only the app they arrive in
		_app_node.call(&"set_change_requests", get_change_requests() if _current_app == change_request_app else [])
	if _app_node.has_method(&"set_reputation"):   # #189: shown in Crews only
		_app_node.call(&"set_reputation", _reputation, reputation_scale, _current_app == &"crews" and _reputation_known)
	_sync_contracts()
	if _current_app == &"scrolltok" and _app_node.has_method(&"set_active"):
		_app_node.call(&"set_active", _scrolltok_active)
	if _current_app == &"stopify" and _app_node.has_method(&"set_tracks"):
		_app_node.call(&"set_tracks", _stopify_tracks)
		_app_node.call(&"set_playback", _stopify_track, _stopify_playing)
	if _app_node.has_method(&"set_reply_options"):
		var source: Dictionary = _chat_messages if _current_app == &"chateo" else _messages
		var replies: Dictionary = {}
		for message_id in _reply_options:
			if source.has(message_id):
				replies[message_id] = {"options": _reply_options[message_id], "pending": _reply_pending.get(message_id, -1)}
		_app_node.call(&"set_reply_options", replies)
	if "reduce_motion" in _app_node:
		_app_node.set(&"reduce_motion", reduce_motion)


## Pushes offers and projects into the app that hosts the contracts view, if it is open.
func _sync_contracts() -> void:
	if _app_node != null and _current_app == contracts_app and _app_node.has_method(&"set_contracts"):
		_app_node.call(&"set_contracts", get_contract_offers(), get_contracts())
	_sync_team()   # project names and states are part of the team view
	_sync_messages()   # and of the client groups in Mensajes (#176)


## Pushes the team state into the app that hosts the team view, if it is open.
func _sync_team() -> void:
	if _app_node != null and _current_app == team_app and _app_node.has_method(&"set_team"):
		_app_node.call(&"set_team", get_team())
	if _app_node != null and _current_app == &"crews" and _app_node.has_method(&"set_meetings"):
		_app_node.call(&"set_meetings", {
			"meetings": get_daily_meetings(), "can_delegate": can_delegate_meetings(),
			"delegate_hint": _stage == &"enterprise" and not can_delegate_meetings(),
			"opens": meeting_open_label, "due": meeting_due_label,
		})


func _build_banner() -> void:
	_banner = BannerScript.new()
	_banner.name = "NotificationBanner"
	_banner.duration = banner_duration
	_banner.reduce_motion = reduce_motion
	var screen: Control = $ScreenMargin/Screen
	screen.clip_contents = true  # The banner slides in from above the screen edge.
	screen.add_child(_banner)
	_banner.opened.connect(_on_banner_opened)
	_sound = AudioStreamPlayer.new()
	_sound.name = "NotificationSound"
	add_child(_sound)


## Pop-up banner (and the optional sound) for [param app_id], unless muted, that app
## is already open or the phone is hidden (replayed state never pops up).
func _notify(app_id: StringName, title: String, body: String) -> void:
	if _banner == null or _muted:
		return
	# Posted also with the app open (BAL-D7): only the banner is redundant there.
	notification_posted.emit(app_id)
	if _current_app == app_id or not is_visible_in_tree():
		return
	_show_banner(app_id, title, body)


func _show_banner(app_id: StringName, title: String, body: String) -> void:
	if _scrolltok_focus >= 0.65:
		return
	_banner_opens_contracts = false
	_banner_opens_meetings = false
	_banner.duration = banner_duration
	_banner.reduce_motion = reduce_motion
	_banner.notify(title, body, app_id)
	notification_banner_shown.emit(app_id)
	if notification_sound != null and _sound.is_inside_tree():
		_sound.stream = notification_sound
		_sound.play()


func _stop_scrolltok_if_active() -> void:
	if _scrolltok_active and not _scrolltok_stop_sent:
		# Emit once per active session; the domain answers with set_scrolltok_active(false).
		_scrolltok_stop_sent = true
		scrolltok_stop_requested.emit()


func _animate_in(node: Control) -> void:
	if reduce_motion or transition_duration <= 0.0 or not is_inside_tree():
		node.modulate.a = 1.0
		return
	node.modulate.a = 0.0
	create_tween().tween_property(node, "modulate:a", 1.0, transition_duration)


func _refresh_status() -> void:
	if not is_node_ready():
		return
	_time_label.text = _status_time
	_muted_pill.visible = _muted
	_mute_button.set_muted_shown(_muted)


func _refresh_badges() -> void:
	if not is_node_ready():
		return
	_home.set_badge(&"crews", get_unread_count())
	_home.set_badge(&"chateo", get_chat_unread_count())


## Remembers the day a project was first seen ended; a project that is active again
## forgets it, so a later end starts a fresh retention.
func _track_contract_end(contract_id: StringName) -> void:
	if ENDED_CONTRACT_STATES.has(_contracts[contract_id]["state"]):
		if not _contract_ended_day.has(contract_id):
			_contract_ended_day[contract_id] = _day
	else:
		_contract_ended_day.erase(contract_id)


## Drops the oldest Mensajes messages (and their reply state) past [constant CHAT_HISTORY_LIMIT].
func _trim_chat_history() -> void:
	while _chat_order.size() > CHAT_HISTORY_LIMIT:
		var oldest: StringName = _chat_order.pop_back()
		_chat_messages.erase(oldest)
		_reply_options.erase(oldest)
		_reply_pending.erase(oldest)


## `{"day": n}` for a message: the day it already carries, else the current one. Empty
## while the day is unknown, so the apps show no day label (fallback none).
func _day_field(old: Dictionary) -> Dictionary:
	var day: int = old.get("day", _day)
	return {"day": day} if day >= 0 else {}


func _next_seq() -> int:
	_seq += 1
	return _seq


## Deferred focus that re-checks at execution time: the node may have left the
## tree (an app is freed when the player goes back) before the call runs.
func _focus_later(control: Variant) -> void:  # untyped: it may be freed by now
	if is_instance_valid(control) and control is Control and control.is_inside_tree() and control.is_visible_in_tree():
		(control as Control).grab_focus()
