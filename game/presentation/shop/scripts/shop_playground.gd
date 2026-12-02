extends Control
## Playground of the physical shop: four colored rectangles stand for the items on display
## and a fifth for the resale counter. It plays R1 (shows the label of the exhibitor under
## the cursor or picked with 1-4, opens the confirmation with E, opens the sell panel with
## 5) and wires everything to a balance stub. With nothing open, Esc counts as a pause.
## Not used by the public scenes.

const SHOP_ID := &"ntronix"
const SHOP_NAME := "Ntronix"
## Item on each exhibitor, in order (keys 1-4). Test data of the stub.
const EXHIBITS: Array[StringName] = [&"silla", &"celular", &"mesa", &"torre"]
const NUMBER_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
const MAX_LOG_LINES := 3

var _log_lines: PackedStringArray = []
var _pauses: int = 0
var _selected: int = 0  # 1-4, or 0 when no exhibitor is close

@onready var _shop: Control = %Shop
@onready var _sell: Control = %SellPanel
@onready var _stub: Node = %Stub
@onready var _log: Label = %Log


func _ready() -> void:
	_shop.purchase_requested.connect(_on_purchase_requested)
	_shop.purchase_cancelled.connect(func(id: StringName) -> void: _log_line("purchase_cancelled(&\"%s\")" % id))
	_sell.sale_requested.connect(_on_sale_requested)
	_sell.close_requested.connect(func() -> void:
		_log_line("close_requested()")
		_sell.hide())
	_stub.changed.connect(_refresh_sell)
	for i in EXHIBITS.size():
		var stand: Control = get_node("%%Exhibitor%d" % (i + 1))
		stand.mouse_entered.connect(select_exhibitor.bind(i + 1))
		stand.mouse_exited.connect(_on_stand_exited.bind(i + 1))
		stand.gui_input.connect(_on_stand_input.bind(i + 1))
	%Counter.gui_input.connect(func(event: InputEvent) -> void:
		if _is_click(event):
			open_counter())
	%NextStage.pressed.connect(_on_next_stage)
	%Poor.pressed.connect(func() -> void: _stub.set_balance(10))
	%Rich.pressed.connect(func() -> void: _stub.set_balance(10000))
	_refresh_sell()


## What R1 does while the player looks at an exhibitor (0 = none).
func select_exhibitor(index: int) -> void:
	if not _sell.visible:
		_selected = index
		_update_prompt()


## What R1 does when the player uses the resale counter.
func open_counter() -> void:
	_selected = 0
	_shop.hide_item_prompt()
	_sell.configure_shop(SHOP_ID, SHOP_NAME)
	_refresh_sell()
	_sell.show()


func get_pause_count() -> int:
	return _pauses


## R1 calls show_item_prompt every frame with the point of the object, so the label
## follows it and picks up any change of the data (balance, stage).
func _process(_delta: float) -> void:
	_update_prompt()


func _update_prompt() -> void:
	if _selected == 0 or _sell.visible:
		if _shop.is_prompt_visible():
			_shop.hide_item_prompt()
		return
	var stand: Control = get_node("%%Exhibitor%d" % _selected)
	var top: Vector2 = stand.get_global_transform_with_canvas() * Vector2(stand.size.x / 2.0, 0.0)
	var item: StringName = EXHIBITS[_selected - 1]
	_shop.show_item_prompt(item, _stub.get_product(SHOP_ID, item), top)


func _unhandled_input(event: InputEvent) -> void:
	if _sell.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = NUMBER_KEYS.find(event.physical_keycode)
		if index >= 0:
			select_exhibitor(index + 1)
		elif event.physical_keycode == KEY_5:
			open_counter()
		elif event.is_action(&"interact"):
			_interact()
	if event.is_action_pressed(&"pause"):
		_pauses += 1
		_log_line("(juego) pausa")


func _interact() -> void:
	if _selected == 0:
		return
	var opened: bool = _shop.open_purchase_confirm()
	if not opened:
		_log_line("E: %s" % _shop.get_prompt_state())


func _on_stand_exited(index: int) -> void:
	if _selected == index:
		_selected = 0
		_update_prompt()


func _on_stand_input(event: InputEvent, index: int) -> void:
	if _is_click(event):
		select_exhibitor(index)
		_interact()


func _is_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _refresh_sell() -> void:
	_sell.set_assets(_stub.get_assets())
	_sell.set_balance(_stub.balance)
	%NextStage.text = "Etapa: %s" % _stub.stage
	%BalanceText.text = "Saldo: %d lucas" % _stub.balance


func _on_purchase_requested(item_id: StringName) -> void:
	_log_line("purchase_requested(&\"%s\")" % item_id)
	var reason: StringName = _stub.try_purchase(SHOP_ID, item_id)
	_shop.show_purchase_result(item_id, reason == &"", reason)


func _on_sale_requested(asset_id: StringName) -> void:
	_log_line("sale_requested(&\"%s\")" % asset_id)
	var reason: StringName = _stub.try_sale(asset_id)
	_sell.show_sale_result(asset_id, reason == &"", reason)


func _on_next_stage() -> void:
	_stub.set_stage(_stub.STAGES[(_stub.STAGES.find(_stub.stage) + 1) % _stub.STAGES.size()])


func _log_line(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
