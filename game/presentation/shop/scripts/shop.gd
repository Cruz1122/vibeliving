extends Control
## Physical purchase: a small floating label next to an item on display, a small yes/no
## confirmation and a short notice with the answer. It paints the data it receives and
## emits intents. It never decides prices, never compares price and balance and never
## changes the balance. Team decision of 1/12: buying is physical (walk to the item and
## buy it); R5 records the change against table 30 of the GDD.
## Public API: docs/contracts/presentation_shop.md.

const ShopRow = preload("res://game/presentation/shop/scripts/shop_row.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The player answered "Sí" to buy [param item_id].
signal purchase_requested(item_id: StringName)
## The confirmation of [param item_id] closed without buying (No, Esc, hiding the scene,
## or its data changed). Every confirmation ends in exactly one of the two signals.
signal purchase_cancelled(item_id: StringName)

const STATE_AVAILABLE := &"available"
const STATE_LOCKED := &"locked"
const STATE_INSUFFICIENT := &"insufficient_balance"
const CLOSE_ACTIONS: Array[StringName] = [&"ui_cancel", &"ui_back", &"pause"]
## Display names of the stages of #146. Unknown stages get a generic text.
const STAGE_NAMES: Dictionary[StringName, String] = {
	&"freelancer": "Freelancer",
	&"startup": "Startup",
	&"enterprise": "Enterprise",
}
const NOTICE_OK := Color(0.224, 0.545, 0.278)
const NOTICE_ERROR := Color(0.694, 0.137, 0.169)
const LOCK_COLOR := Palette.STRESS                    # amber, with a padlock
const SHORT_COLOR := Color(1.0, 0.478, 0.478)        # light red, with a warning sign

## Input action whose key is printed on the label ("E · Comprar").
@export var interact_action: StringName = &"interact"
## Space between the label and the point of the object, in pixels.
@export var prompt_gap: float = 18.0
## The label, the confirmation and the notice never come closer to the edge than this.
@export var screen_margin: float = 24.0
## Seconds the answer stays on screen; 0 keeps it until the next one.
@export var notice_seconds: float = 3.0  # PROVISIONAL (R5: duración del aviso de compra)

var _prompt_id: StringName = &""   # empty while no label is asked for
var _prompt_raw: Dictionary = {}   # data as received, to notice changes
var _prompt_entry: Dictionary = {} # data after validation (`locked` filled in)
var _anchor := Vector2.ZERO        # point of the object, local coordinates
var _confirm_id: StringName = &""  # empty while there is no open confirmation
var _confirm_raw: Dictionary = {}
var _confirm_anchor := Vector2.ZERO
var _titles: Dictionary[StringName, String] = {}  # last name seen per id, for the notices
var _notice_text: String = ""
var _notice_error: bool = false
var _notice_anchor := Vector2.ZERO
var _motion_off: bool = false

@onready var _prompt: PanelContainer = %Prompt
@onready var _pointer: Control = %PromptPointer
@onready var _name: Label = %PromptName
@onready var _tag: Label = %PromptTag
@onready var _price: Label = %PromptPrice
@onready var _status: Control = %PromptStatus
@onready var _status_icon: Control = %PromptStatusIcon
@onready var _status_text: Label = %PromptStatusText
@onready var _action: Control = %PromptAction
@onready var _key: Label = %PromptKey
@onready var _confirm: PanelContainer = %Confirm
@onready var _confirm_text: Label = %ConfirmText
@onready var _confirm_yes: Button = %ConfirmYes
@onready var _confirm_no: Button = %ConfirmNo
@onready var _notice: PanelContainer = %Notice
@onready var _notice_icon: Control = %NoticeIcon
@onready var _notice_label: Label = %NoticeText
@onready var _notice_timer: Timer = %NoticeTimer


func _ready() -> void:
	_confirm_yes.pressed.connect(_on_confirmed)
	_confirm_no.pressed.connect(_close_confirm.bind(true))
	_notice_timer.timeout.connect(_set_notice.bind("", false))
	# Two buttons, and the focus never leaves them while the confirmation is open.
	for pair in [[_confirm_yes, _confirm_no], [_confirm_no, _confirm_yes]]:
		var other: NodePath = pair[0].get_path_to(pair[1])
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			pair[0].set_focus_neighbor(side, other)
		pair[0].focus_next = other
		pair[0].focus_previous = other
	for box: Control in [_prompt, _confirm, _notice]:
		box.resized.connect(_place_all)
		# Wrapped text measures itself after the first layout: shrink back to fit it.
		box.minimum_size_changed.connect(box.reset_size)
	resized.connect(_place_all)
	visibility_changed.connect(_on_visibility_changed)
	_key.text = _interact_key_text()
	_refresh_prompt()
	_refresh_notice()
	set_reduce_motion(_motion_off)


## Shows the label of [param item_id] next to [param screen_position], the point of the
## object on screen in the coordinates of the canvas this scene is drawn on (for example
## `Camera3D.unproject_position`). Call it again every frame to follow the object: the same
## id and data only move it. Fields: `display_name`, `price` (int lucas), `locked`, and the
## optional `min_stage`, `lock_reason`, `level`, `affordable` (computed by R1/R2).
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
	_prompt_id = item_id
	_prompt_raw = data.duplicate(true)
	_prompt_entry = entry
	_anchor = anchor
	_titles[item_id] = _title_of(entry, item_id)
	if _confirm_id == item_id and data != _confirm_raw:
		_close_confirm(true)  # its price or its lock changed while the player was deciding
	if is_node_ready():
		_refresh_prompt()
		if is_new:
			_pop(_prompt)


## Hides the label. An open confirmation stays open: R1 may lock the player (which
## unfocuses the object) while the player answers.
func hide_item_prompt() -> void:
	_prompt_id = &""
	_prompt_raw = {}
	_prompt_entry = {}
	if is_node_ready():
		_refresh_prompt()


## The player pressed the interact key on the label. Opens the yes/no confirmation and
## returns true, or returns false and changes nothing when there is no label, the item is
## locked or the data says the balance is not enough. True also when one is already open.
func open_purchase_confirm() -> bool:
	if is_confirm_open():
		return true
	if _prompt_id == &"" or not is_visible_in_tree():
		return false
	if get_prompt_state() != STATE_AVAILABLE:
		_flash(_status)
		return false
	_confirm_id = _prompt_id
	_confirm_raw = _prompt_raw
	_confirm_anchor = _anchor
	_confirm_text.text = "¿Comprar %s por %s?" % [_titles[_confirm_id], ShopRow.format_lucas(_prompt_entry["price"])]
	_set_notice("", false)
	_confirm.show()
	_confirm.reset_size()
	_refresh_prompt()
	_pop(_confirm)
	_confirm_yes.grab_focus()
	return true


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
	else:
		_set_notice("No se pudo comprar%s." % (" " + title if named else ""), true)


## Turns the pop-in, fades and button animations off or on.
func set_reduce_motion(enabled: bool) -> void:
	_motion_off = enabled
	if is_node_ready():
		_confirm_yes.reduce_motion = enabled
		_confirm_no.reduce_motion = enabled


## Id of the item whose label is asked for; empty when hidden.
func get_prompt_item_id() -> StringName:
	return _prompt_id


func is_prompt_visible() -> bool:
	return _prompt_id != &""


## &"available", &"locked", &"insufficient_balance", or empty without a label.
func get_prompt_state() -> StringName:
	if _prompt_id == &"":
		return &""
	if _prompt_entry["locked"]:
		return STATE_LOCKED
	if not _prompt_entry.get("affordable", true):
		return STATE_INSUFFICIENT
	return STATE_AVAILABLE


## What the action line reads, for example "E · Comprar".
func get_action_text() -> String:
	return "%s · Comprar" % _interact_key_text()


func is_confirm_open() -> bool:
	return _confirm_id != &""


## Id being confirmed; empty when there is no confirmation.
func get_confirm_item_id() -> StringName:
	return _confirm_id


## Text of the visible notice; empty when there is none.
func get_notice() -> String:
	return _notice_text


func is_notice_error() -> bool:
	return _notice_error


## _input instead of _unhandled_input: with a confirmation open, Esc must be consumed
## before any pause handler. With only the label, Esc is left alone and pauses the game.
func _input(event: InputEvent) -> void:
	if not is_confirm_open() or not is_visible_in_tree() or not event.is_pressed() or not _is_close_event(event):
		return
	get_viewport().set_input_as_handled()
	if not event.is_echo():
		_close_confirm(true)


func _is_close_event(event: InputEvent) -> bool:
	for action in CLOSE_ACTIONS:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


func _validate(item_id: StringName, data: Dictionary) -> Dictionary:
	var warn: bool = item_id != _prompt_id or data != _prompt_raw  # once, not every frame
	var price: Variant = data.get("price")
	if item_id == &"":
		if warn:
			push_warning("Shop.show_item_prompt: empty item_id; nothing shown.")
		return {}
	if typeof(price) != TYPE_INT or price < 0:
		if warn:
			push_warning("Shop.show_item_prompt: '%s' needs a non-negative integer price; nothing shown." % item_id)
		return {}
	var entry: Dictionary = data.duplicate(true)
	if not entry.has("locked"):
		if warn:
			push_warning("Shop.show_item_prompt: '%s' has no `locked`; it shows locked." % item_id)
		entry["locked"] = true
	return entry


func _refresh_prompt() -> void:
	var showing: bool = _prompt_id != &""
	_prompt.visible = showing and not is_confirm_open()
	if showing:
		var entry: Dictionary = _prompt_entry
		var state: StringName = get_prompt_state()
		_name.text = _titles[_prompt_id]
		_tag.text = "Nivel %s" % entry["level"] if entry.has("level") else ""
		_tag.visible = entry.has("level")
		_price.text = ShopRow.format_lucas(entry["price"])
		_price.add_theme_color_override(&"font_color", Palette.BRAND_YELLOW if state == STATE_AVAILABLE else Palette.TEXT_MUTED)
		_status.visible = state != STATE_AVAILABLE
		_action.visible = state == STATE_AVAILABLE
		if state == STATE_LOCKED:
			_status_text.text = _lock_text_of(entry)
			_status_icon.kind = &"lock"
		else:
			_status_text.text = "Saldo insuficiente"
			_status_icon.kind = &"warning"
		var color: Color = LOCK_COLOR if state == STATE_LOCKED else SHORT_COLOR
		_status_text.add_theme_color_override(&"font_color", color)
		_status_icon.color = color
		_prompt.reset_size()
	_place_all()


func _lock_text_of(entry: Dictionary) -> String:
	if entry.has("lock_reason"):
		return str(entry["lock_reason"])
	var stage := StringName(str(entry.get("min_stage", "")))
	if STAGE_NAMES.has(stage):
		return "Disponible desde la etapa %s" % STAGE_NAMES[stage]
	return "Aún no disponible"


func _title_of(entry: Dictionary, id: StringName) -> String:
	return str(entry.get("display_name", id))


func _on_confirmed() -> void:
	var id: StringName = _confirm_id
	_close_confirm(false)
	if id != &"":
		purchase_requested.emit(id)


## Closes the confirmation; [param cancelled] emits purchase_cancelled.
func _close_confirm(cancelled: bool) -> void:
	if not is_confirm_open():
		return
	var id: StringName = _confirm_id
	_notice_anchor = _confirm_anchor
	_confirm_id = &""
	_confirm_raw = {}
	var focus: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focus != null and _confirm.is_ancestor_of(focus):
		focus.release_focus()  # the keys go back to the world
	_confirm.hide()
	_refresh_prompt()
	if cancelled:
		purchase_cancelled.emit(id)


## The box being shown sits over its object (or under it near the top edge), with the
## pointer between them. The notice sits on the far side of that box.
func _place_all() -> void:
	if not is_node_ready():
		return
	var box: Control = _confirm if is_confirm_open() else (_prompt if _prompt.visible else null)
	var anchor: Vector2 = _confirm_anchor if is_confirm_open() else _anchor
	_pointer.visible = false
	if box != null:
		_notice_anchor = anchor
		var above: bool = _place(box, anchor, prompt_gap, true)
		_place_pointer(box, anchor, above)
		if _notice.visible:
			var rect := Rect2(box.position, box.size)
			var edge := Vector2(rect.get_center().x, rect.position.y if above else rect.end.y)
			var notice_above: bool = _place(_notice, edge, 12.0, above)
			if notice_above != above or Rect2(_notice.position, _notice.size).intersects(rect):
				_place(_notice, Vector2(rect.get_center().x, rect.end.y if above else rect.position.y), 12.0, not above)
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
	box.pivot_offset = Vector2(clampf(anchor.x - pos.x, 0.0, box_size.x), box_size.y if above else 0.0)
	return above


func _place_pointer(box: Control, anchor: Vector2, above: bool) -> void:
	var rect := Rect2(box.position, box.size)
	var pointer_size: Vector2 = _pointer.size
	var inset: float = 24.0  # keeps the pointer off the rounded corners
	var x: float = anchor.x - pointer_size.x / 2.0
	var fits: bool = x >= rect.position.x + inset and x + pointer_size.x <= rect.end.x - inset
	var y: float = rect.end.y - 2.0 if above else rect.position.y - pointer_size.y + 2.0
	var reaches: bool = (anchor.y >= y + pointer_size.y) if above else (anchor.y <= y)
	_pointer.visible = fits and reaches
	_pointer.kind = &"caret_down" if above else &"caret_up"
	_pointer.position = Vector2(x, y)
	_pointer.modulate.a = box.modulate.a


func _set_notice(text: String, is_error: bool) -> void:
	_notice_text = text
	_notice_error = is_error
	if is_node_ready():
		_refresh_notice()
		if not text.is_empty():
			_pop(_notice)


func _refresh_notice() -> void:
	_notice_label.text = _notice_text
	_notice.visible = not _notice_text.is_empty()
	_notice_icon.kind = &"warning" if _notice_error else &"check"  # never by color alone
	_notice.self_modulate = NOTICE_ERROR if _notice_error else NOTICE_OK
	_notice_timer.stop()
	if _notice.visible:
		_notice.reset_size()
		if notice_seconds > 0.0 and is_inside_tree():
			_notice_timer.start(notice_seconds)
	_place_all()


## Short scale-and-fade entrance, from the side that points at the object.
func _pop(box: Control) -> void:
	if _motion_off or not box.visible:
		box.scale = Vector2.ONE
		box.modulate.a = 1.0
		return
	box.scale = Vector2(0.9, 0.9)
	box.modulate.a = 0.0
	var tween := box.create_tween().set_parallel(true)
	tween.tween_property(box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(box, "modulate:a", 1.0, 0.12)
	if box != _notice:
		tween.tween_method(func(a: float) -> void: _pointer.modulate.a = a, 0.0, 1.0, 0.12)


## Brightens the warning line for a moment: E was pressed on a locked or unaffordable item.
func _flash(line: Control) -> void:
	if _motion_off or not line.is_visible_in_tree():
		return
	line.modulate = Color(1.8, 1.8, 1.8)
	line.create_tween().tween_property(line, "modulate", Color.WHITE, 0.35)


func _interact_key_text() -> String:
	if InputMap.has_action(interact_action):
		for event in InputMap.action_get_events(interact_action):
			if event is InputEventKey:
				var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
				if code != KEY_NONE:
					return OS.get_keycode_string(code)
	return "E"


func _to_local(screen_position: Vector2) -> Vector2:
	if not is_inside_tree():
		return screen_position
	return get_global_transform_with_canvas().affine_inverse() * screen_position


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_close_confirm(true)
