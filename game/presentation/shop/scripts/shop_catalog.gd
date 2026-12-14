extends Control
## Retired shop catalog (D2, Ntronix). Created by R1 in #249; the user decided (5/12) that the
## shops have no purchase menu: every purchase is physical, walking to the item and holding E
## on the label of shop.tscn. The scene and its public API stay so R1's session_flow.gd and
## main.tscn keep working: configure() only shows a short notice in the style of the
## interaction prompt ("Entra a D2 y acércate a un producto para comprarlo") and, after
## NOTICE_SECONDS, emits close_requested so the player goes back to the world. It takes no
## input (mouse ignored, no focus). The other methods only keep the data they receive.

signal purchase_requested(item_id: StringName)
signal sale_requested(asset_id: StringName)
signal close_requested

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const NOTICE_SECONDS := 2.5

var _shop_id: StringName = &""
var _display_name: String = ""
var _products: Array[Dictionary] = []
var _assets: Array[Dictionary] = []
var _balance: int = 0
var _timer: Timer
var _notice_pending := false  # configure() ran before _ready: show the notice then

@onready var _notice: Label = %Notice


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.add_theme_color_override(&"font_color", Palette.TEXT)
	_notice.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = NOTICE_SECONDS
	_timer.timeout.connect(_finish)
	add_child(_timer)
	if _notice_pending:
		_present()


func configure(id: StringName, display_name: String, products: Array[Dictionary]) -> void:
	_shop_id = id
	_display_name = display_name
	set_products(products)
	if is_node_ready():
		_present()
	else:
		_notice_pending = true


func _present() -> void:
	_notice_pending = false
	_notice.text = notice_text(_display_name)
	_notice.show()
	_timer.start(NOTICE_SECONDS)


static func notice_text(display_name: String) -> String:
	return "Entra a %s y acércate a un producto para comprarlo" % display_name


func set_products(products: Array[Dictionary]) -> void:
	_products = products.duplicate()


func set_assets(assets: Array[Dictionary], balance: int) -> void:
	_assets = assets.duplicate()
	_balance = balance


func show_purchase_result(_item_id: StringName, _result: StringName) -> void:
	pass


func show_sale_result(_asset_id: StringName, _result: StringName) -> void:
	pass


func get_notice_text() -> String:
	return _notice.text if _notice.visible else ""


func _finish() -> void:
	_notice.hide()
	close_requested.emit()
