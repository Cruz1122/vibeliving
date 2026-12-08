extends PanelContainer
## Balance in the top right corner (team decision of 1/12: it no longer sits next to the
## clock). Styled like a quick access slot: a glass hexagon (hud_quick_shape.gd, the same
## drawing code) tinted green with the white banknote line icon inside, and the amount
## beside it in the quick access label font. Internal to hud.tscn; the HUD root is the
## only public API (docs/contracts/presentation_hud.md).

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
## Glass tint while the balance is zero or positive. # PROVISIONAL (R5: bill color)
const BILL_TINT := Color(0.298, 0.765, 0.353)
const OUTLINE_SIZE: int = 6

var _balance: int = 0
var _has_balance: bool = false
var _style: HudStyle

@onready var _label: Label = $Row/Value
@onready var _shape: Control = $Row/Shape
@onready var _bill: Control = $Row/Shape/Icon


func _ready() -> void:
	_shape.border_width = UiTokens.BORDER
	_shape.resized.connect(_layout_icon)
	# Dark outline: the amount has no plate behind it, so it must read over bright skies.
	_label.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	_label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	_layout_icon()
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


func _refresh() -> void:
	if not is_node_ready():
		return
	_label.text = CurrencyFormat.format(_balance) if _has_balance else CurrencyFormat.UNKNOWN
	# The sign already tells a debt apart; the color only reinforces it.
	var debt_color: Color = _style.debt_color if _style != null else Palette.TEXT
	var in_debt: bool = _balance < 0
	_label.add_theme_color_override(&"font_color", debt_color if in_debt else Palette.TEXT)
	_shape.tint = debt_color if in_debt else BILL_TINT
	_shape.reduce_motion = _style != null and _style.reduce_motion


func _layout_icon() -> void:
	var content: Rect2 = _shape.get_content_rect()
	_bill.position = content.position
	_bill.size = content.size
