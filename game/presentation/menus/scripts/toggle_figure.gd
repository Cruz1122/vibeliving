extends "res://game/presentation/hud/scripts/hud_quick_shape.gd"
## State mark of an options toggle (user, 7/12 redesign): a small glass figure inside
## the button, left of its text. Off is a muted rhombus; on morphs into a green
## hexagon. It reads the button itself every frame, so the setters that use
## set_pressed_no_signal (presets, MSAA, R1's set_*) keep it in sync too. In a group
## of choices (ButtonGroup) the buttons not chosen are dimmed, so the choice reads at
## a glance without changing the shared glass boxes.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const ON_TINT := Palette.BUTTON_HOVER
const OFF_TINT := Palette.TEXT_MUTED
const UNCHOSEN := Color(0.72, 0.72, 0.78)

var _button: BaseButton
var _shown: int = -1


## Puts a figure of [param side] px inside [param button], [param inset] px from its
## left edge, vertically centered. Returns it.
static func attach(button: BaseButton, side: float, inset: float) -> Control:
	var figure: Control = (load("res://game/presentation/menus/scripts/toggle_figure.gd") as GDScript).new()
	figure.name = "StateFigure"
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.anchor_top = 0.5
	figure.anchor_bottom = 0.5
	figure.offset_left = inset
	figure.offset_right = inset + side
	figure.offset_top = -side * 0.5
	figure.offset_bottom = side * 0.5
	figure.border_width = 1.5
	button.add_child(figure)
	return figure


## True when the figure shows the "on" state.
func is_on() -> bool:
	return _shown == 1


func _ready() -> void:
	_button = get_parent() as BaseButton
	_sync(false)


func _process(delta: float) -> void:
	if _button != null and int(_button.button_pressed) != _shown:
		_sync(true)
	super._process(delta)


func _sync(animate: bool) -> void:
	var on: bool = _button != null and _button.button_pressed
	_shown = int(on)
	tint = ON_TINT if on else OFF_TINT
	selected = on
	set_kind(Kind.HEXAGON if on else Kind.RHOMBUS, animate)
	if _button != null and _button.button_group != null:
		_button.modulate = Color.WHITE if on else UNCHOSEN
