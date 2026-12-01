extends PanelContainer
## One line of the shop list: name, effect, price and the action button. It only
## paints what it receives. Internal to the shop feature.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## The player pressed the action button (never emitted while locked).
signal action_pressed()
## The row got the keyboard focus.
signal selected()

@export var normal_style: StyleBox
@export var highlighted_style: StyleBox

var _locked: bool = false

@onready var _name: Label = %Name
@onready var _tag: Label = %Tag
@onready var _effect: Label = %Effect
@onready var _lock: Label = %Lock
@onready var _lock_line: Control = %LockLine
@onready var _price: Label = %Price
@onready var _action: Button = %Action


func _ready() -> void:
	_action.pressed.connect(func() -> void:
		if not _locked:
			action_pressed.emit())
	_action.focus_entered.connect(func() -> void:
		_set_highlighted(true)
		selected.emit())
	_action.focus_exited.connect(_set_highlighted.bind(false))
	_set_highlighted(false)


## Amount with a dot for thousands and the currency name ("9.000 lucas").
static func format_lucas(amount: int) -> String:
	var digits: String = str(absi(amount))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = "." + digits.right(3) + grouped
		digits = digits.left(-3)
	return "%s%s%s lucas" % ["−" if amount < 0 else "", digits, grouped]


## Paints the row. An empty [param tag], [param effect] or [param lock_text] is hidden.
func show_entry(title: String, effect: String, tag: String, price: int, action_text: String, locked: bool, lock_text: String) -> void:
	_locked = locked
	_name.text = title
	_effect.text = effect
	_effect.visible = not effect.is_empty()
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	_lock.text = lock_text
	_lock_line.visible = locked and not lock_text.is_empty()
	_price.text = format_lucas(price)
	_action.text = action_text
	_action.disabled = locked
	_action.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	_name.add_theme_color_override(&"font_color", Palette.TEXT_MUTED if locked else Palette.TEXT)
	_price.add_theme_color_override(&"font_color", Palette.TEXT_MUTED if locked else Palette.BRAND_YELLOW)


## Gives the keyboard focus to the action button (also when locked, to read it).
func focus_action() -> void:
	_action.grab_focus()


func has_action_focus() -> bool:
	return _action.has_focus()


func is_highlighted() -> bool:
	return get_theme_stylebox(&"panel") == highlighted_style


func set_reduce_motion(enabled: bool) -> void:
	_action.reduce_motion = enabled


func _set_highlighted(on: bool) -> void:
	add_theme_stylebox_override(&"panel", highlighted_style if on else normal_style)
