extends HBoxContainer
## Day, hour and balance row below the bars (wireframe: GDD figure 12).
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const MINUS: String = "−"          # U+2212, as in UIX-011
const UNKNOWN: String = "--"       # shown until a value is received
const UNKNOWN_TIME: String = "--:--"
const THOUSANDS: String = "."      # same grouping as the Chateo payments

var _day: int = 0
var _time_text: String = UNKNOWN_TIME
var _balance: int = 0
var _has_balance: bool = false
var _style: HudStyle

@onready var _day_label: Label = $Clock/Row/Day
@onready var _time_label: Label = $Clock/Row/Time
@onready var _balance_label: Label = $Balance/Row/Value
@onready var _coin: Control = $Balance/Row/Icon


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


func show_day(day: int) -> void:
	_day = day
	_refresh()


func get_day() -> int:
	return _day


func show_time(hour: int, minute: int) -> void:
	_time_text = "%02d:%02d" % [hour, minute]
	_refresh()


func get_time_text() -> String:
	return _time_text


func _refresh() -> void:
	if not is_node_ready():
		return
	# Format of GDD figure 12: "Día 04 · 13:20".
	_day_label.text = "Día %s ·" % ("%02d" % _day if _day > 0 else UNKNOWN)
	_time_label.text = _time_text
	_balance_label.text = "%s lucas" % (_format(_balance) if _has_balance else UNKNOWN)
	# The sign already tells a debt apart; the color only reinforces it.
	var debt_color: Color = _style.debt_color if _style != null else Palette.TEXT
	var color: Color = debt_color if _balance < 0 else Palette.TEXT
	_balance_label.add_theme_color_override(&"font_color", color)
	_coin.color = debt_color if _balance < 0 else Palette.BRAND_YELLOW


func _format(value: int) -> String:
	var digits: String = str(absi(value))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = THOUSANDS + digits.right(3) + grouped
		digits = digits.left(-3)
	return (MINUS if value < 0 else "") + digits + grouped
