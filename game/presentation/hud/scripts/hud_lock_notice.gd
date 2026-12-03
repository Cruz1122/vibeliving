extends PanelContainer
## Notice shown while the day is locked (04:00, TIM-004): only sleeping resumes it.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

const TIME_KEY: String = "time"

var _locked: bool = false
var _time_text: String = ""
var _style: HudStyle
var _tween: Tween

@onready var _title: Label = $Row/Texts/Title
@onready var _body: Label = $Row/Texts/Body


func _ready() -> void:
	visible = _locked
	_refresh_text()


func apply_style(style: HudStyle) -> void:
	_style = style
	_refresh_text()


func show_time(time_text: String) -> void:
	_time_text = time_text
	_refresh_text()


func set_locked(locked: bool) -> void:
	if locked == _locked:
		return
	_locked = locked
	visible = locked
	if _tween != null:
		_tween.kill()
		_tween = null
	modulate.a = 1.0
	if not locked or not is_node_ready() or _style == null or _style.reduce_motion or _style.lock_notice_fade <= 0.0:
		return
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, _style.lock_notice_fade)


func is_locked() -> bool:
	return _locked


func get_text() -> String:
	return "%s\n%s" % [_title.text, _body.text] if is_node_ready() else ""


func _refresh_text() -> void:
	if not is_node_ready() or _style == null:
		return
	_title.text = _style.lock_notice_title.format({TIME_KEY: _time_text})
	_body.text = _style.lock_notice_body.format({TIME_KEY: _time_text})
