extends Node
## Shared motion of the glass buttons (team, 7/12): the selected button (hover or focus,
## one selection) lifts to HOT_SCALE with a soft overshoot, a press squashes it to
## PRESS_SCALE and the release springs back with a short flash of light. Add it as a
## child of any Button: `ButtonMotion.attach(button)`. It only touches the button's
## scale, pivot and self_modulate, so layout and hit areas stay put. With
## [member reduce_motion] the button keeps scale 1 and no flash.

const HOT_SCALE := 1.05
const PRESS_SCALE := 0.93
const HOT_TIME := 0.16
const PRESS_TIME := 0.06
const RELEASE_TIME := 0.32
## Brightness of the flash on release, fading back to 1 in FLASH_TIME.
const FLASH := 1.3
const FLASH_TIME := 0.28

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value and _button != null:
			_kill()
			_button.scale = Vector2.ONE
			_button.self_modulate = Color.WHITE

## When true the pointer takes the focus on hover and only the focused button is
## lifted: keys and mouse share one selection, as in the menus (juicy_button.gd).
## Without it a hovered button stayed lifted while the keys moved on.
var follow_focus: bool = false

var _button: Button
var _scale_tween: Tween
var _flash_tween: Tween
var _hot: bool = false


## Adds the motion to [param button] and returns it.
static func attach(button: Button, reduce: bool = false) -> Node:
	var motion: Node = load("res://game/presentation/theme/scripts/button_motion.gd").new()
	motion.name = "Motion"
	motion.reduce_motion = reduce
	button.add_child(motion, false, Node.INTERNAL_MODE_BACK)
	return motion


func _ready() -> void:
	_button = get_parent() as Button
	if _button == null:
		push_warning("ButtonMotion: the parent is not a Button; no motion.")
		return
	_button.resized.connect(_center_pivot)
	_button.mouse_entered.connect(_on_mouse_entered)
	_button.mouse_exited.connect(_on_mouse_exited)
	_button.focus_entered.connect(_set_hot.bind(true))
	_button.focus_exited.connect(_on_focus_exited)
	_button.button_down.connect(_on_down)
	_button.button_up.connect(_on_up)
	_center_pivot()


## True while the button is lifted (hover or focus).
func is_hot() -> bool:
	return _hot


func _center_pivot() -> void:
	_button.pivot_offset = _button.size * 0.5


func _on_mouse_entered() -> void:
	if not follow_focus or _button.focus_mode == Control.FOCUS_NONE:
		_set_hot(true)
	elif not _button.disabled and _button.is_visible_in_tree():
		_button.grab_focus()


func _on_mouse_exited() -> void:
	if not _button.has_focus():
		_set_hot(false)


func _on_focus_exited() -> void:
	if follow_focus or not _button.is_hovered():
		_set_hot(false)


func _set_hot(hot: bool) -> void:
	if hot and _button.disabled:
		hot = false
	if hot == _hot:
		return
	_hot = hot
	_scale_to(HOT_SCALE if hot else 1.0, HOT_TIME, Tween.TRANS_BACK)


func _on_down() -> void:
	_scale_to(PRESS_SCALE, PRESS_TIME, Tween.TRANS_QUAD)


func _on_up() -> void:
	_scale_to(HOT_SCALE if _hot else 1.0, RELEASE_TIME, Tween.TRANS_ELASTIC)
	if reduce_motion or not _button.is_inside_tree():
		return
	if _flash_tween != null:
		_flash_tween.kill()
	_button.self_modulate = Color(FLASH, FLASH, FLASH)
	_flash_tween = _button.create_tween()
	_flash_tween.tween_property(_button, "self_modulate", Color.WHITE, FLASH_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _scale_to(target: float, time: float, trans: Tween.TransitionType) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	if reduce_motion or not _button.is_inside_tree():
		_button.scale = Vector2.ONE
		return
	_scale_tween = _button.create_tween()
	_scale_tween.tween_property(_button, "scale", Vector2.ONE * target, time).set_trans(trans).set_ease(Tween.EASE_OUT)


func _kill() -> void:
	for tween: Tween in [_scale_tween, _flash_tween]:
		if tween != null:
			tween.kill()
