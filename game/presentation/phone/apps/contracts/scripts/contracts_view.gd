extends Control
## Reusable list of contract offers and projects (#135, UIX-005). It does not know
## which app hosts it: today Mensajes (id &"chateo"); R5 decides between Crews and Mensajes in #144.
## The host gives it the state with [method set_entries] and forwards its intents.
## Nothing is decided here: no payments, no state changes.

signal accept_requested(offer_id: StringName)
signal reject_requested(offer_id: StringName)
signal delivery_requested(contract_id: StringName)
## The player pressed "Pedir recuperación" on a late project with its work done.
signal recovery_requested(contract_id: StringName)
## Only after the player confirmed it.
signal cancel_requested(contract_id: StringName)

const CardScript = preload("res://game/presentation/phone/apps/contracts/scripts/contract_card.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## Color of the section titles, to match the host app's background.
@export var ink: Color = Color.WHITE

## Control that takes the focus when the focused card goes away and no other button
## is left (the host's back button).
var focus_fallback: Control = null

var _cards: Dictionary[String, PanelContainer] = {}   # "kind:id" -> card
var _projects_title: Label
var _offers_title: Label
var _projects: VBoxContainer
var _offers: VBoxContainer
var _empty: Label
var _scroll: ScrollContainer
var _pending_entries: Array = []


func _ready() -> void:
	_build()
	if not _pending_entries.is_empty():
		set_entries(_pending_entries[0], _pending_entries[1])


## Shows [param offers] and [param contracts] (the phone's get_contract_offers() and
## get_contracts() lists), each in the order received. Existing cards are updated in
## place.
func set_entries(offers: Array, contracts: Array) -> void:
	if not is_node_ready():
		_pending_entries = [offers, contracts]
		return
	var alive: Dictionary[String, bool] = {}
	_update_section(CardScript.CONTRACT, contracts, _projects, alive)
	_update_section(CardScript.OFFER, offers, _offers, alive)
	var lost_focus: bool = false
	for key in _cards.keys():
		if alive.has(key):
			continue
		var card: PanelContainer = _cards[key]
		lost_focus = lost_focus or _has_focus_inside(card)
		_cards.erase(key)
		card.get_parent().remove_child(card)
		card.queue_free()
	_projects_title.text = "Proyectos (%d)" % contracts.size()
	_projects_title.visible = not contracts.is_empty()
	_projects.visible = not contracts.is_empty()
	_offers_title.text = "Ofertas (%d)" % offers.size()
	_offers_title.visible = not offers.is_empty()
	_offers.visible = not offers.is_empty()
	_empty.visible = offers.is_empty() and contracts.is_empty()
	if lost_focus:
		focus_first()


## Card of an offer (kind `&"offer"`) or project (`&"contract"`), or null.
func get_card(kind: StringName, id: StringName) -> Control:
	return _cards.get("%s:%s" % [kind, id], null)


## Back inside the view: closes an open "cancel?" question. false if there is none.
func handle_back() -> bool:
	for card in _cards.values():
		if card.is_confirming():
			card.dismiss_confirmation()
			return true
	return false


func scroll_to_top() -> void:
	_scroll.scroll_vertical = 0


## Scrolls to a card and focuses its first button (a project chosen in Mensajes, #176).
func show_card(kind: StringName, id: StringName) -> void:
	var card: Control = get_card(kind, id)
	if card != null:
		_reveal.call_deferred(card)


func _reveal(card: Variant) -> void:   # untyped: it may be freed by now
	if not is_instance_valid(card) or not (card as Control).is_visible_in_tree():
		return
	_scroll.ensure_control_visible(card)
	var button: Button = card.get_first_button()
	if button != null:
		button.grab_focus()


## Focuses the first button that can be pressed, or [member focus_fallback].
func focus_first() -> void:
	if not is_visible_in_tree():
		return
	for column in [_projects, _offers]:
		for card in column.get_children():
			var button: Button = card.get_first_button()
			if button != null:
				button.grab_focus()
				return
	if is_instance_valid(focus_fallback) and focus_fallback.is_visible_in_tree():
		focus_fallback.grab_focus()


func _update_section(kind: StringName, entries: Array, column: VBoxContainer, alive: Dictionary[String, bool]) -> void:
	for i in entries.size():
		var key: String = "%s:%s" % [kind, entries[i]["id"]]
		alive[key] = true
		var card: PanelContainer = _cards.get(key, null)
		if card == null:
			card = CardScript.new()
			card.name = "Entry_%s_%s" % [kind, entries[i]["id"]]
			card.accept_pressed.connect(func(id: StringName) -> void: accept_requested.emit(id))
			card.reject_pressed.connect(func(id: StringName) -> void: reject_requested.emit(id))
			card.deliver_pressed.connect(func(id: StringName) -> void: delivery_requested.emit(id))
			card.recover_pressed.connect(func(id: StringName) -> void: recovery_requested.emit(id))
			card.cancel_confirmed.connect(func(id: StringName) -> void: cancel_requested.emit(id))
			column.add_child(card)
			_cards[key] = card
		card.show_entry(kind, entries[i])
		if card.get_index() != i:
			column.move_child(card, i)


func _has_focus_inside(card: Control) -> bool:
	var owner_control: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return owner_control != null and card.is_ancestor_of(owner_control)


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "ContractsScroll"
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
	_empty = _label("Sin contratos por ahora. Los clientes escriben por aquí.", UiTokens.BODY)
	_empty.name = "NoContracts"
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.custom_minimum_size = Vector2(0, 120)
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_empty)
	_projects_title = _label("", UiTokens.BODY)
	column.add_child(_projects_title)
	_projects = _section("Projects", column)
	_offers_title = _label("", UiTokens.BODY)
	column.add_child(_offers_title)
	_offers = _section("Offers", column)
	for node in [_projects_title, _projects, _offers_title, _offers]:
		node.hide()


func _section(node_name: String, parent: Control) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = node_name
	section.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	parent.add_child(section)
	return section


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel"
	label.add_theme_font_size_override(&"font_size", FontSizes.bold(font_size))
	label.add_theme_color_override(&"font_color", ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label
