extends PanelContainer
## Balance and clock at the top right. Both use the quick access glass hexagon
## with a white icon and an outlined label. Internal to hud.tscn.

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
## Glass tint while the balance is zero or positive. # PROVISIONAL (R5: bill color)
const BILL_TINT := Color(0.298, 0.765, 0.353)
const OUTLINE_SIZE: int = 4

var _balance: int = 0
var _has_balance: bool = false
var _time_text: String = "--:--"
var _style: HudStyle

@onready var _label: Label = $Row/Value
@onready var _time: Label = $Row/Time
@onready var _shape: QuickShape = $Row/Shape
@onready var _clock: QuickShape = $Row/Clock


func _ready() -> void:
	for shape: QuickShape in [_shape, _clock]:
		shape.border_width = UiTokens.BORDER
		shape.resized.connect(_layout_icon.bind(shape))
		_layout_icon(shape)
	for label: Label in [_label, _time]:
		label.add_theme_color_override(&"font_outline_color", Palette.TRACK)
		label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	_clock.tint = BILL_TINT
	_time.add_theme_color_override(&"font_color", Palette.TEXT)
	_time.text = _time_text
	_refresh()


func apply_style(style: HudStyle) -> void:
	_style = style
	_refresh()


func show_balance(balance: int) -> void:
	_balance = balance
	_has_balance = true
	_refresh()


func get_balance() -> int:
	return _balance


func show_time(hour: int, minute: int) -> void:
	_time_text = "%02d:%02d" % [hour, minute]
	if is_node_ready():
		_time.text = _time_text


func get_time_text() -> String:
	return _time_text


func _refresh() -> void:
	if not is_node_ready():
		return
	_label.text = CurrencyFormat.format(_balance) if _has_balance else CurrencyFormat.UNKNOWN
	var debt_color: Color = _style.debt_color if _style != null else Palette.TEXT
	var in_debt: bool = _balance < 0
	_label.add_theme_color_override(&"font_color", debt_color if in_debt else Palette.TEXT)
	_shape.tint = debt_color if in_debt else BILL_TINT
	for shape: QuickShape in [_shape, _clock]:
		shape.motion_source = _style
		shape.reduce_motion = _style != null and _style.reduce_motion


func _layout_icon(shape: QuickShape) -> void:
	var icon: Control = shape.get_node("Icon")
	var content: Rect2 = shape.get_content_rect()
	icon.position = content.position
	icon.size = content.size
