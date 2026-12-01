extends Control
## Playground of the shop: wires the intents to a balance stub the way R1 would and logs
## them. With the shop closed, Esc counts as a pause. Not used by the public scene.

const MAX_LOG_LINES := 10

var _log_lines: PackedStringArray = []
var _pauses: int = 0

@onready var _shop: Control = %Shop
@onready var _stub: Node = %Stub
@onready var _log: Label = %Log


func _ready() -> void:
	_shop.purchase_requested.connect(_on_purchase_requested)
	_shop.sale_requested.connect(_on_sale_requested)
	_shop.close_requested.connect(func() -> void:
		_log_line("close_requested()")
		_shop.hide())
	_stub.changed.connect(_refresh)
	%OpenD2.pressed.connect(open_shop.bind(&"d2"))
	%OpenNtronix.pressed.connect(open_shop.bind(&"ntronix"))
	%NextStage.pressed.connect(_on_next_stage)
	%Poor.pressed.connect(func() -> void: _stub.set_balance(10))
	%Rich.pressed.connect(func() -> void: _stub.set_balance(10000))
	open_shop(&"d2")


## What R1 would do when the player talks to a seller.
func open_shop(shop_id: StringName) -> void:
	_shop.configure_shop(shop_id, "D2" if shop_id == &"d2" else "Ntronix", shop_id == &"ntronix")
	_refresh()
	_shop.show()


func get_pause_count() -> int:
	return _pauses


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_pauses += 1
		_log_line("(juego) pausa")


func _refresh() -> void:
	_shop.set_products(_stub.get_products(_shop.get_shop_id()))
	_shop.set_assets(_stub.get_assets())
	_shop.set_balance(_stub.balance)
	%NextStage.text = "Etapa: %s" % _stub.stage


func _on_purchase_requested(item_id: StringName) -> void:
	_log_line("purchase_requested(&\"%s\")" % item_id)
	var reason: StringName = _stub.try_purchase(_shop.get_shop_id(), item_id)
	_shop.show_purchase_result(item_id, reason == &"", reason)


func _on_sale_requested(asset_id: StringName) -> void:
	_log_line("sale_requested(&\"%s\")" % asset_id)
	var reason: StringName = _stub.try_sale(asset_id)
	_shop.show_sale_result(asset_id, reason == &"", reason)


func _on_next_stage() -> void:
	_stub.set_stage(_stub.STAGES[(_stub.STAGES.find(_stub.stage) + 1) % _stub.STAGES.size()])


func _log_line(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
