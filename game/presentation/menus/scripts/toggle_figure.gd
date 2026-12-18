extends Control
## State switch of an options row (W2, 8/12): a small glass track with a sliding knob
## that is a quick access figure on the right side of the button. Off is a dark track
## and a grey rhombus on the left; on is a calm green track and a white circle on the
## right, and the knob morphs between the two while it slides. It
## reads the button itself every frame, so the setters that use set_pressed_no_signal
## (presets, MSAA, R1's set_*) keep it in sync too.
## Only the five on/off rows carry a switch; the segmented choice buttons show their
## state with the selected glass cell instead.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")

const TRACK_W: float = 54.0
const TRACK_H: float = 30.0
const KNOB: float = 22.0
const INSET: float = 4.0
const MOVE_TIME: float = 0.22
## Share of TEXT_MUTED in the "on" green: calm, like the glass buttons.
const ON_CALM: float = 0.25
## Knob colour when off: a quiet grey rhombus.
const KNOB_OFF := Color(0.62, 0.588, 0.678)

var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if value:
			_move = 1.0 if _on else 0.0
			queue_redraw()

var _button: BaseButton
var _on: bool = false
var _move: float = 0.0
var _tween: Tween


## Puts a switch of [param width] x [param height] px on the right side of
## [param button], [param right_inset] px from its right edge, vertically centered.
static func attach(button: BaseButton, width: float = TRACK_W, height: float = TRACK_H,
		right_inset: float = 20.0) -> Control:
	var figure: Control = (load("res://game/presentation/menus/scripts/toggle_figure.gd") as GDScript).new()
	figure.name = "StateFigure"
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.anchor_left = 1.0
	figure.anchor_right = 1.0
	figure.anchor_top = 0.5
	figure.anchor_bottom = 0.5
	figure.offset_left = -right_inset - width
	figure.offset_right = -right_inset
	figure.offset_top = -height * 0.5
	figure.offset_bottom = height * 0.5
	button.add_child(figure)
	return figure


## True when the switch shows the "on" state.
func is_on() -> bool:
	# The figure is only polled while visible; the button always holds the real state.
	return _button.button_pressed if _button != null else _on


func _ready() -> void:
	_button = get_parent() as BaseButton
	_on = _button != null and _button.button_pressed
	_move = 1.0 if _on else 0.0
	queue_redraw()


func _notification(what: int) -> void:
	# While hidden the figure is not polled, so the button may have changed: show the
	# current state at once instead of sliding when the menu opens.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		var visible_now: bool = is_visible_in_tree()
		if visible_now and not is_processing() and _button != null and _button.button_pressed != _on:
			_snap_to_button()
		set_process(visible_now)


func _snap_to_button() -> void:
	if _tween != null:
		_tween.kill()
	_on = _button.button_pressed
	_move = 1.0 if _on else 0.0
	queue_redraw()


func _process(_delta: float) -> void:
	if _button == null:
		return
	var on: bool = _button.button_pressed
	if on != _on:
		_on = on
		_slide()


func _slide() -> void:
	if _tween != null:
		_tween.kill()
	if reduce_motion or not is_inside_tree():
		_move = 1.0 if _on else 0.0
		queue_redraw()
		return
	# A small overshoot: the knob lands with a little bounce, like the mockup W2.
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_move, _move, 1.0 if _on else 0.0, MOVE_TIME)


func _set_move(value: float) -> void:
	_move = value
	queue_redraw()


func _draw() -> void:
	var w: float = TRACK_W
	var h: float = TRACK_H
	# The control is anchored to its own default size; draw from its center so a
	# button of any height keeps the switch centered.
	var origin: Vector2 = (size - Vector2(w, h)) * 0.5
	var track := Rect2(origin, Vector2(w, h))
	var hot: bool = _button != null and _button.has_method(&"is_hot") and bool(_button.call(&"is_hot"))
	var on_tint: Color = Palette.BUTTON.lerp(Palette.BUTTON_HOVER, 0.35 if hot else 0.0).lerp(Palette.TEXT_MUTED, ON_CALM)
	var move: float = clampf(_move, 0.0, 1.0)
	var bg: Color = Color(Palette.TRACK, 0.9).lerp(Color(on_tint, 0.8), move)
	var rim: Color = Color(Palette.TEXT_MUTED, 0.3).lerp(Color(on_tint.lightened(0.3), 1.0), move)
	draw_style_box(_pill(bg, rim), track)
	# The knob is a quick bar figure: a grey rhombus when off that rounds into a white
	# circle when on. _move can overshoot (bounce); only the position follows it.
	var radius: float = KNOB * 0.5
	var x0: float = origin.x + INSET + radius
	var x1: float = origin.x + w - INSET - radius
	var center := Vector2(lerpf(x0, x1, _move), origin.y + h * 0.5)
	var knob: PackedVector2Array = QuickShape.morph_outline(QuickShape.Kind.RHOMBUS, QuickShape.Kind.CIRCLE, move, center, radius)
	var shadow := knob.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(0.0, 1.0)
	draw_colored_polygon(shadow, Color(Palette.OUTLINE, 0.45))
	draw_colored_polygon(knob, KNOB_OFF.lerp(Palette.TEXT, move))


func _pill(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(int(TRACK_H * 0.5))
	box.corner_detail = 8
	box.set_border_width_all(2)
	box.border_color = border
	box.anti_aliasing = true
	return box
