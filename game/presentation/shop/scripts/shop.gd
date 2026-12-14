extends Control
## Physical purchase: text floating next to an item on display (name, the price in
## words (CurrencyFormat, no "$" badge) and a "Mantén E para comprar" button), with no panel behind it. Holding the key fills the button
## and, when it is full, emits the purchase intent; letting go earlier cancels without
## emitting. A short line of text gives the answer. It paints the data it receives and
## emits intents. It never decides prices, never compares price and balance and never
## changes the balance. Team decision of 1/12: buying is physical (walk to the item and
## buy it); R5 records the change against table 30 of the GDD.
## Public API: docs/contracts/presentation_shop.md.

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const ShopRow = preload("res://game/presentation/shop/scripts/shop_row.gd")

## The player held the button until it was full: buy [param item_id].
signal purchase_requested(item_id: StringName)

const STATE_AVAILABLE := &"available"
const STATE_LOCKED := &"locked"
const STATE_INSUFFICIENT := &"insufficient_balance"
const STATE_OWNED := &"owned"

## Input action whose key is printed on the button and whose release cancels the hold.
@export var interact_action: StringName = &"interact"
## Seconds the key must stay down to buy. # PROVISIONAL (R5: tiempo de mantener para comprar)
@export var hold_seconds: float = 0.8:
	set(value):
		hold_seconds = value
		if is_node_ready():
			_action.hold_seconds = value
## Space between the label and the point of the object, in pixels.
@export var prompt_gap: float = 18.0
## The label and the notice never come closer to the edge than this.
@export var screen_margin: float = 24.0
## Seconds the answer stays on screen; 0 keeps it until the next one.
@export var notice_seconds: float = 3.0  # PROVISIONAL (R5: duración del aviso de compra)

var _prompt_id: StringName = &""   # empty while no label is asked for
var _prompt_raw: Dictionary = {}   # data as received, to notice changes
var _prompt_entry: Dictionary = {} # data after validation (`locked` filled in)
var _anchor := Vector2.ZERO        # point of the object, local coordinates
var _titles: Dictionary[StringName, String] = {}  # last name seen per id, for the notices
var _notice_text: String = ""
var _notice_error: bool = false
var _notice_anchor := Vector2.ZERO
var _motion_off: bool = false
var _invalid_id: StringName = &""  # last invalid item and its data: the same input warns once
var _invalid_raw: Dictionary = {}
var _warnings: int = 0

@onready var _prompt: Control = %Prompt
@onready var _name: Label = %PromptName
@onready var _price: Label = %PromptPrice
@onready var _status: Label = %PromptStatus
@onready var _action: Control = %PromptAction
@onready var _notice: Label = %Notice
@onready var _notice_timer: Timer = %NoticeTimer


func _ready() -> void:
	_apply_tokens()
	_action.hold_seconds = hold_seconds
	_action.completed.connect(_on_hold_completed)
	_notice_timer.timeout.connect(_set_notice.bind("", false))
	for box: Control in [_prompt, _notice]:
		box.resized.connect(_place_all)
		# Wrapped text measures itself after the first layout: shrink back to fit it.
		box.minimum_size_changed.connect(box.reset_size)
	resized.connect(_place_all)
	visibility_changed.connect(_on_visibility_changed)
	_action.set_texts("Mantén", _interact_key_text(), "para comprar")
	_refresh_prompt()
	_refresh_notice()


## Shows the label of [param item_id] next to [param screen_position], the point of the
## object on screen in the coordinates of the canvas this scene is drawn on (for example
## `Camera3D.unproject_position`). Call it again every frame to follow the object: the same
## id and data only move it. Fields: `display_name`, `price` (int lucas, shown in words
## with CurrencyFormat), `locked` (dims the button, writes no line) and the optional
## `affordable` (computed by R1/R2; false writes "Saldo insuficiente").
func show_item_prompt(item_id: StringName, data: Dictionary, screen_position: Vector2) -> void:
	var anchor: Vector2 = _to_local(screen_position)
	if item_id == _prompt_id and item_id != &"" and data == _prompt_raw:
		_anchor = anchor
		if is_node_ready():
			_place_all()
		return
	var entry: Dictionary = _validate(item_id, data)
	if entry.is_empty():
		hide_item_prompt()
		return
	var is_new: bool = item_id != _prompt_id
	stop_purchase_hold()  # another item, or its price or its lock changed while holding
	_prompt_id = item_id
	_prompt_raw = data.duplicate(true)
	_prompt_entry = entry
	_anchor = anchor
	_titles[item_id] = _title_of(entry, item_id)
	if is_node_ready():
		_refresh_prompt()
		if is_new:
			_fade_in(_prompt)


## Hides the label. A hold in progress is cancelled without buying.
func hide_item_prompt() -> void:
	stop_purchase_hold()
	_prompt_id = &""
	_prompt_raw = {}
	_prompt_entry = {}
	if is_node_ready():
		_refresh_prompt()


## The player pressed the interact key on the label: the button starts filling and keeps
## filling while [member interact_action] is held. When it is full, [signal purchase_requested]
## is emitted; if the key is let go first (or [method stop_purchase_hold] is called), nothing
## is emitted. Returns false and changes nothing when there is no label, the scene is hidden,
## or the state is not `available`. True also when it was already filling.
func start_purchase_hold() -> bool:
	if _prompt_id == &"" or not is_node_ready() or not is_visible_in_tree():
		return false
	if get_prompt_state() != STATE_AVAILABLE:
		return false
	return _action.begin_hold(interact_action)


## Lets go of the button: an unfinished hold empties and nothing is emitted.
func stop_purchase_hold() -> void:
	if is_node_ready():
		_action.cancel_hold()


func is_holding() -> bool:
	return is_node_ready() and _action.is_holding()


## How full the button is, 0 to 1.
func get_hold_progress() -> float:
	return _action.get_progress() if is_node_ready() else 0.0


## Announces the answer to [signal purchase_requested] next to the label. It changes
## nothing else. [param reason] when rejected: &"insufficient_balance", &"stage_locked"
## or any other id.
func show_purchase_result(item_id: StringName, accepted: bool, reason: StringName = &"") -> void:
	var title: String = _titles.get(item_id, "")
	var named: bool = not title.is_empty()
	if accepted:
		_set_notice("Compraste %s." % title if named else "Listo.", false)
	elif reason == &"insufficient_balance":
		_set_notice("Saldo insuficiente para %s." % title if named else "Saldo insuficiente.", true)
	elif reason == &"stage_locked":
		_set_notice("%s aún no está disponible en tu etapa." % title if named else "Aún no está disponible en tu etapa.", true)
	elif reason == &"already_owned":
		_set_notice("Ya tienes %s." % title if named else "Ya tienes uno.", true)
	else:
		_set_notice("No se pudo comprar%s." % (" " + title if named else ""), true)


## Turns the fades off or on. The fill of the button always shows: it is the progress.
func set_reduce_motion(enabled: bool) -> void:
	_motion_off = enabled


## Id of the item whose label is asked for; empty when hidden.
func get_prompt_item_id() -> StringName:
	return _prompt_id


func is_prompt_visible() -> bool:
	return _prompt_id != &""


## &"available", &"locked", &"insufficient_balance", &"owned", or empty without a label.
func get_prompt_state() -> StringName:
	if _prompt_id == &"":
		return &""
	if _prompt_entry.get("owned", false):
		return STATE_OWNED
	if _prompt_entry["locked"]:
		return STATE_LOCKED
	if not _prompt_entry.get("affordable", true):
		return STATE_INSUFFICIENT
	return STATE_AVAILABLE


## What the button reads, for example "Mantén E para comprar".
func get_action_text() -> String:
	return "Mantén %s para comprar" % _interact_key_text()


## Text of the visible notice; empty when there is none.
func get_notice() -> String:
	return _notice_text


func is_notice_error() -> bool:
	return _notice_error


func _validate(item_id: StringName, data: Dictionary) -> Dictionary:
	# Once per change: neither the item on screen nor the last rejected input warns again.
	var warn: bool = (item_id != _prompt_id or data != _prompt_raw) and (item_id != _invalid_id or data != _invalid_raw)
	var price: Variant = data.get("price")
	if item_id == &"":
		_remember_invalid(item_id, data)
		if warn:
			_warn("Shop.show_item_prompt: empty item_id; nothing shown.")
		return {}
	if typeof(price) != TYPE_INT or price < 0:
		_remember_invalid(item_id, data)
		if warn:
			_warn("Shop.show_item_prompt: '%s' needs a non-negative integer price; nothing shown." % item_id)
		return {}
	_remember_invalid(&"", {})
	var entry: Dictionary = data.duplicate(true)
	if not entry.has("locked"):
		if warn:
			_warn("Shop.show_item_prompt: '%s' has no `locked`; it shows locked." % item_id)
		entry["locked"] = true
	return entry


func _remember_invalid(item_id: StringName, data: Dictionary) -> void:
	_invalid_id = item_id
	_invalid_raw = data.duplicate(true)


func _warn(message: String) -> void:
	_warnings += 1
	push_warning(message)


## Warnings pushed so far (tests).
func get_warning_count() -> int:
	return _warnings


func _refresh_prompt() -> void:
	var showing: bool = _prompt_id != &""
	_prompt.visible = showing
	if showing:
		var state: StringName = get_prompt_state()
		_name.text = _titles[_prompt_id]
		_price.text = CurrencyFormat.format(_prompt_entry["price"])
		# A locked item writes no line (team review of 2/12): only its button is dimmed.
		# An owned item keeps the status line: it explains why the button is dimmed.
		_status.visible = state == STATE_INSUFFICIENT or state == STATE_OWNED
		_status.text = "Ya lo tienes" if state == STATE_OWNED else "Saldo insuficiente"
		_action.set_enabled(state == STATE_AVAILABLE)
		_prompt.reset_size()
	_place_all()


func _title_of(entry: Dictionary, id: StringName) -> String:
	return str(entry.get("display_name", id))


func _on_hold_completed() -> void:
	if _prompt_id != &"" and get_prompt_state() == STATE_AVAILABLE:
		purchase_requested.emit(_prompt_id)


## The label sits over its object (or under it near the top edge). The notice sits on the
## far side of the label, or where the label was.
func _place_all() -> void:
	if not is_node_ready():
		return
	if _prompt.visible:
		_notice_anchor = _anchor
		var above: bool = _place(_prompt, _anchor, prompt_gap, true)
		if _notice.visible:
			var rect := Rect2(_prompt.position, _prompt.size)
			var edge := Vector2(rect.get_center().x, rect.position.y if above else rect.end.y)
			var notice_above: bool = _place(_notice, edge, 6.0, above)
			if notice_above != above or Rect2(_notice.position, _notice.size).intersects(rect):
				_place(_notice, Vector2(rect.get_center().x, rect.end.y if above else rect.position.y), 6.0, not above)
	elif _notice.visible:
		_place(_notice, _notice_anchor, prompt_gap, true)


## Puts [param box] centered over [param anchor] (or under it), clamped inside the screen.
## Returns true when it ended above.
func _place(box: Control, anchor: Vector2, gap: float, above_first: bool) -> bool:
	var area := Rect2(Vector2.ZERO, size).grow(-screen_margin)
	var box_size: Vector2 = box.size
	var above_y: float = anchor.y - gap - box_size.y
	var below_y: float = anchor.y + gap
	var above: bool = above_first
	if above_first and above_y < area.position.y:
		above = false
	elif not above_first and below_y + box_size.y > area.end.y:
		above = true
	var pos := Vector2(anchor.x - box_size.x / 2.0, above_y if above else below_y)
	pos.x = clampf(pos.x, area.position.x, maxf(area.position.x, area.end.x - box_size.x))
	pos.y = clampf(pos.y, area.position.y, maxf(area.position.y, area.end.y - box_size.y))
	box.position = pos
	return above


func _set_notice(text: String, is_error: bool) -> void:
	_notice_text = text
	_notice_error = is_error
	if is_node_ready():
		_refresh_notice()
		if not text.is_empty():
			_fade_in(_notice)


func _refresh_notice() -> void:
	_notice.text = _notice_text
	_notice.visible = not _notice_text.is_empty()
	_notice_timer.stop()
	if _notice.visible:
		_notice.reset_size()
		if notice_seconds > 0.0 and is_inside_tree():
			_notice_timer.start(notice_seconds)
	_place_all()


## Short fade, no bounce.
func _fade_in(box: Control) -> void:
	if _motion_off or not box.visible:
		box.modulate.a = 1.0
		return
	box.modulate.a = 0.0
	box.create_tween().tween_property(box, "modulate:a", 1.0, 0.15)


func _interact_key_text() -> String:
	return ShopRow.key_text_of(interact_action)


func _to_local(screen_position: Vector2) -> Vector2:
	if not is_inside_tree():
		return screen_position
	return get_global_transform_with_canvas().affine_inverse() * screen_position


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		stop_purchase_hold()


## Design guide (#178): name, price, status and button one SPACE_2 apart, sizes from the
## type scale, no box behind them.
func _apply_tokens() -> void:
	_prompt.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_prompt.get_node("Gap").hide()
	_prompt.get_node("PriceLine").add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_name.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	_price.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_notice.add_theme_font_size_override(&"font_size", UiTokens.BODY)
