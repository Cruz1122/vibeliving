extends PanelContainer
## Balance pill in the top right corner, with a banknote icon (team decision of 1/12:
## it no longer sits next to the clock). Internal to hud.tscn; the HUD root is the only
## public API (docs/contracts/presentation_hud.md).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MINUS: String = "−"          # U+2212, as in UIX-011
const UNKNOWN: String = "--"       # shown until a value is received
const THOUSANDS: String = "."      # same grouping as the Chateo payments
## Banknote color while the balance is zero or positive. # PROVISIONAL (R5: bill color)
const BILL_COLOR: Color = Palette.BUTTON

var _balance: int = 0
var _has_balance: bool = false
var _style: HudStyle

@onready var _label: Label = $Row/Value
@onready var _bill: Control = $Row/Icon


func _ready() -> void:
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
	_label.text = "%s lucas" % (_format(_balance) if _has_balance else UNKNOWN)
	# The sign already tells a debt apart; the color only reinforces it.
	var debt_color: Color = _style.debt_color if _style != null else Palette.TEXT
	var in_debt: bool = _balance < 0
	_label.add_theme_color_override(&"font_color", debt_color if in_debt else Palette.TEXT)
	_bill.color = debt_color if in_debt else BILL_COLOR


func _format(value: int) -> String:
	var digits: String = str(absi(value))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = THOUSANDS + digits.right(3) + grouped
		digits = digits.left(-3)
	return (MINUS if value < 0 else "") + digits + grouped
