extends Control
## Daily meetings of the day in Crews (#203, ASE-023): one card per meeting with its
## project and expiry, and the actions the host allows. The host gives it the phone's
## state with [method set_meetings] and forwards its intents. Nothing is decided here.

signal attend_requested(meeting_id: StringName)
signal skip_requested(meeting_id: StringName)
## Only offered in Enterprise with a coordination employee on the payroll.
signal delegate_requested(meeting_id: StringName)

const Style = preload("res://game/presentation/phone/apps/team/scripts/team_style.gd")
const MeetingCard = preload("res://game/presentation/phone/apps/meetings/scripts/meeting_card.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## Control that takes the focus when the focused card goes away (the host's back button).
var focus_fallback: Control = null

var _cards: Dictionary[StringName, PanelContainer] = {}
var _state: Dictionary = {}
var _scroll: ScrollContainer
var _intro: Label
var _hint: Label
var _empty: Label
var _list: VBoxContainer


func _ready() -> void:
	_build()
	set_meetings(_state)


## Shows [param state]: {meetings: [{id, project_label, opens, due, state, pending}],
## can_delegate, delegate_hint, opens, due}.
func set_meetings(state: Dictionary) -> void:
	_state = state
	if not is_node_ready():
		return
	var meetings: Array = state.get("meetings", [])
	var can_delegate: bool = state.get("can_delegate", false)
	_intro.text = "Las reuniones diarias abren a las %s y vencen a las %s. El reloj no se detiene." % [state.get("opens", Style.DASH), state.get("due", Style.DASH)]
	_hint.visible = state.get("delegate_hint", false)
	_empty.visible = meetings.is_empty()
	var alive: Dictionary[StringName, bool] = {}
	var lost_focus: bool = false
	for i in meetings.size():
		var id: StringName = meetings[i]["id"]
		alive[id] = true
		var card: PanelContainer = _cards.get(id, null)
		if card == null:
			card = MeetingCard.new()
			card.name = "Meeting_%s" % id
			card.attend_pressed.connect(func(m: StringName) -> void: attend_requested.emit(m))
			card.skip_pressed.connect(func(m: StringName) -> void: skip_requested.emit(m))
			card.delegate_pressed.connect(func(m: StringName) -> void: delegate_requested.emit(m))
			_list.add_child(card)
			_cards[id] = card
		card.show_entry(meetings[i], can_delegate)
		if card.get_index() != i:
			_list.move_child(card, i)
	for id in _cards.keys():
		if alive.has(id):
			continue
		var card: PanelContainer = _cards[id]
		var owner_control: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		lost_focus = lost_focus or (owner_control != null and card.is_ancestor_of(owner_control))
		_cards.erase(id)
		_list.remove_child(card)
		card.queue_free()
	if lost_focus:
		focus_first()


## Card of a meeting (kind `&"meeting"`), or null.
func get_card(kind: StringName, id: StringName) -> Control:
	return _cards.get(id, null) if kind == &"meeting" else null


func handle_back() -> bool:
	return false


func scroll_to_top() -> void:
	_scroll.scroll_vertical = 0


## One short line for the host: pending meetings and when they expire.
static func summary_text(state: Dictionary) -> String:
	var pending: int = 0
	for meeting in state.get("meetings", []):
		if meeting["state"] == &"pending":
			pending += 1
	if pending == 0:
		return "Nada pendiente"
	return "%d %s · vencen %s" % [pending, "pendiente" if pending == 1 else "pendientes", state.get("due", Style.DASH)]


func focus_first() -> void:
	if not is_visible_in_tree():
		return
	for card in _list.get_children():
		var button: Button = card.get_first_button()
		if button != null:
			button.grab_focus()
			return
	if is_instance_valid(focus_fallback) and focus_fallback.is_visible_in_tree():
		focus_fallback.grab_focus()


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "MeetingsScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_top = UiTokens.SPACE_2   # a gap under the header: cards never scroll flush with it (#178)
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_4)
	_scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	margin.add_child(column)
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override(&"panel", Style.box(Style.CARD_SOFT, UiTokens.BORDER, Color(Style.ACCENT, 0.6), UiTokens.RADIUS_M, UiTokens.SPACE_2, UiTokens.SPACE_3))
	column.add_child(strip)
	_intro = Style.wrapped("", 17, Style.INK, true)
	_intro.name = "Intro"
	strip.add_child(_intro)
	_hint = Style.wrapped("Para delegar necesitas a alguien de coordinación en la nómina.", 17, Style.MUTED, false)
	_hint.name = "DelegateHint"
	column.add_child(_hint)
	_empty = Style.wrapped("Sin reuniones hoy. Disfruta el silencio.", 19, Style.MUTED, false)
	_empty.name = "NoMeetings"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_empty)
	_list = VBoxContainer.new()
	_list.name = "Meetings"
	_list.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(_list)
