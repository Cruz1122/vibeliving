extends Control
## In-world phone: case, status bar, home screen with the four apps and navigation
## (open app, back, home, close). Displays the state it receives and emits intents.
## Contract: docs/contracts/presentation_phone.md (#12, status: proposed).
## This card (#13) implements the shell, navigation, Crews unread badge and muted
## state. Offers, LinkedOut, ScrollTok and Stopify content arrive with #14 / #15 / #16.

## The player wants to put the phone away (Cerrar, or back on the home screen).
signal phone_close_requested()
## The player pressed the bell in the status bar. The icon changes only when
## [method set_muted] arrives.
signal mute_requested(muted: bool)
## The player opened a Crews message (emitted by the Crews app, #14).
signal crews_message_opened(message_id: StringName)
## The player left ScrollTok while it was active, or closed the phone during it.
signal scrolltok_stop_requested()
## The player sent the LinkedOut profile form (no fields: the profile is a gag).
signal linkedout_profile_submitted()

## Canonical app ids, in home-screen order (contract #12).
const APP_IDS: Array[StringName] = [&"crews", &"linkedout", &"scrolltok", &"stopify"]
const APP_NAMES: Dictionary[StringName, String] = {
	&"crews": "Crews",
	&"linkedout": "LinkedOut",
	&"scrolltok": "ScrollTok",
	&"stopify": "Stopify",
}
## Fixed logical size at the 1920x1080 base. # PROVISIONAL (R5: phone size)
const PHONE_SIZE := Vector2(480, 960)
const PLACEHOLDER_APP: PackedScene = preload("res://game/presentation/phone/apps/placeholder_app.tscn")
## Apps already implemented; [member app_scenes] can still override them.
const DEFAULT_APP_SCENES: Dictionary[StringName, PackedScene] = {
	&"linkedout": preload("res://game/presentation/phone/apps/linkedout/linkedout_app.tscn"),
}

## Scene used for each app id. Missing ids use the placeholder app. Each app scene
## is a Control; if it has `configure(app_id, display_name)` the phone calls it,
## and if it has `signal message_opened(message_id)` the phone forwards it as
## [signal crews_message_opened].
@export var app_scenes: Dictionary[StringName, PackedScene] = {}
## Seconds of the open/close app transition. # PROVISIONAL (R5: phone animation)
@export var transition_duration: float = 0.16
## Turns off the app transition.
@export var reduce_motion: bool = false

var _current_app: StringName = &""
var _app_node: Control = null
var _muted: bool = false
var _status_time: String = ""
var _scrolltok_active: bool = false
var _linkedout_sent: bool = false
var _linkedout_text: PackedStringArray = ["", ""]  # display only: [name, headline]
var _messages: Dictionary[StringName, Dictionary] = {}
var _message_order: Array[StringName] = []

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
	_home.build(APP_IDS, APP_NAMES)
	_home.app_pressed.connect(open_app)
	_mute_button.mute_toggled.connect(func(on: bool) -> void: mute_requested.emit(on))
	_back_button.pressed.connect(go_back)
	_home_button.pressed.connect(go_home)
	_close_button.pressed.connect(request_close)
	_refresh_status()
	_refresh_badges()
	_home.focus_first()


# --- State in (contract #12) -------------------------------------------------

## Adds or replaces a Crews message. Unread messages count in the Crews badge.
func add_crews_message(message_id: StringName, sender: String, body: String, unread: bool = true) -> void:
	if not _messages.has(message_id):
		_message_order.push_front(message_id)
	_messages[message_id] = {
		"sender": sender if not sender.is_empty() else "—",
		"body": body if not body.is_empty() else "—",
		"unread": unread,
	}
	_refresh_badges()


## Marks a message read or unread.
func set_crews_message_read(message_id: StringName, read: bool) -> void:
	if not _messages.has(message_id):
		push_warning("Phone.set_crews_message_read: unknown message '%s'." % message_id)
		return
	_messages[message_id]["unread"] = not read
	_refresh_badges()


## Removes a message.
func remove_crews_message(message_id: StringName) -> void:
	if not _messages.has(message_id):
		push_warning("Phone.remove_crews_message: unknown message '%s'." % message_id)
		return
	_messages.erase(message_id)
	_message_order.erase(message_id)
	_refresh_badges()


## Shows the muted state (status bar pill and crossed-out bell).
func set_muted(muted: bool) -> void:
	_muted = muted
	_refresh_status()


## In-game clock shown in the status bar, already formatted. Empty hides it.
func set_status_time(text: String) -> void:
	_status_time = text
	_refresh_status()


## false: LinkedOut shows the "create profile" form. true: the finished profile
## and the (always empty) inbox.
func set_linkedout_profile_sent(sent: bool) -> void:
	_linkedout_sent = sent
	_sync_app()


## Shows whether the ScrollTok feed is running (used to stop it on leave/close).
func set_scrolltok_active(active: bool) -> void:
	_scrolltok_active = active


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
	if _app_node.has_signal(&"message_opened"):
		_app_node.connect(&"message_opened", func(message_id: StringName) -> void: crews_message_opened.emit(message_id))
	if _app_node.has_signal(&"profile_submitted"):
		_app_node.connect(&"profile_submitted", _on_profile_submitted)
	_content.add_child(_app_node)
	_current_app = app_id
	_sync_app()
	_app_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home.hide()
	_animate_in(_app_node)
	_focus_later.call_deferred(_back_button)


## Returns to the home screen (no signal: navigation is presentation-only).
func go_home() -> void:
	if _current_app == &"":
		return
	_close_current_app()
	_home.reset_search()
	_home.show()
	_animate_in(_home)
	_home.focus_first()


## Back: from an app to home; from home it asks to close the phone.
func go_back() -> void:
	if _current_app == &"":
		request_close()
	else:
		go_home()


## Emits the close intent (stopping ScrollTok first if it was active).
func request_close() -> void:
	_stop_scrolltok_if_active()
	phone_close_requested.emit()


## `&""` on the home screen, otherwise the open app id.
func get_current_app() -> StringName:
	return _current_app


## Unread Crews messages shown in the badge.
func get_unread_count() -> int:
	var count: int = 0
	for message in _messages.values():
		if message["unread"]:
			count += 1
	return count


## Messages newest first, as shown by the Crews app (#14): Array of
## {id, sender, body, unread}. Read-only copy.
func get_crews_messages() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for message_id in _message_order:
		var entry: Dictionary = _messages[message_id].duplicate()
		entry["id"] = message_id
		list.append(entry)
	return list


func is_muted_shown() -> bool:
	return _muted_pill.visible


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
	linkedout_profile_submitted.emit()


## Pushes the stored state into the open app (apps are freed when left).
func _sync_app() -> void:
	if _app_node == null:
		return
	if _app_node.has_method(&"set_profile_text"):
		_app_node.call(&"set_profile_text", _linkedout_text[0], _linkedout_text[1])
	if _app_node.has_method(&"set_profile_sent"):
		_app_node.call(&"set_profile_sent", _linkedout_sent)


func _stop_scrolltok_if_active() -> void:
	if _scrolltok_active:
		# Emit once per active session; the domain answers with set_scrolltok_active(false).
		_scrolltok_active = false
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


## Deferred focus that re-checks at execution time: the node may have left the
## tree (an app is freed when the player goes back) before the call runs.
func _focus_later(control: Variant) -> void:  # untyped: it may be freed by now
	if is_instance_valid(control) and control is Control and control.is_inside_tree() and control.is_visible_in_tree():
		(control as Control).grab_focus()
