extends HBoxContainer
## Clock pill below the bars. It shows only the hour (team decision of 1/12, against
## GDD figure 12: the day stays on the phone and the balance has its own pill).
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

const UNKNOWN_TIME: String = "--:--"   # shown until a value is received

var _day: int = 0
var _time_text: String = UNKNOWN_TIME

@onready var _time_label: Label = $Clock/Row/Time


func _ready() -> void:
	_refresh()


## The day is kept for get_day() and diagnostics, but not shown.
func show_day(day: int) -> void:
	_day = day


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
	_time_label.text = _time_text
