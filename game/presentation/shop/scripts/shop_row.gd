extends PanelContainer
## One line of the shop list: name, effect, price and a hold-to-confirm button. It only
## paints what it receives. Internal to the shop feature.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## The player held the button until it was full (never emitted while locked).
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
@onready var _action: Control = %Action


func _ready() -> void:
	_apply_tokens()
	_action.completed.connect(func() -> void:
		if not _locked:
			action_pressed.emit())
	_action.selected.connect(func() -> void:
		_set_highlighted(true)
		selected.emit())
	_action.focus_exited.connect(_set_highlighted.bind(false))
	_set_highlighted(false)


## Amount formatted with CurrencyFormat ("200 lucas", "9 palos").
static func format_currency(amount: int) -> String:
	return CurrencyFormat.format(amount)


## Key cap of [param action]: the first keyboard binding in the InputMap, or "E" when there
## is none. The shop label and the sell rows share it, so both follow a rebinding.
static func key_text_of(action: StringName) -> String:
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
				if code != KEY_NONE:
					return OS.get_keycode_string(code)
	return "E"


## Paints the row. An empty [param tag], [param effect] or [param lock_text] is hidden.
## The button reads "Mantén [param key] [param action_text]" ("Mantén E para vender").
func show_entry(title: String, effect: String, tag: String, price: int, key: String, action_text: String, locked: bool, lock_text: String) -> void:
	_locked = locked
	_name.text = title
	_effect.text = effect
	_effect.visible = not effect.is_empty()
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	_lock.text = lock_text
	_lock_line.visible = locked and not lock_text.is_empty()
	_price.text = CurrencyFormat.format(price)
	_action.set_texts("Mantén", key, action_text)
	_action.set_enabled(not locked)
	_name.add_theme_color_override(&"font_color", Palette.TEXT_MUTED if locked else Palette.TEXT)
	_price.add_theme_color_override(&"font_color", Palette.TEXT_MUTED if locked else Palette.TEXT)


## Gives the keyboard focus to the action button (also when locked, to read it).
func focus_action() -> void:
	_action.grab_focus()


func has_action_focus() -> bool:
	return _action.has_focus()


## Lets go of a hold in progress, without emitting.
func cancel_hold() -> void:
	_action.cancel_hold()


func is_holding() -> bool:
	return _action.is_holding()


func get_hold_progress() -> float:
	return _action.get_progress()


## Seconds the button must be held. # PROVISIONAL (R5)
func set_hold_seconds(seconds: float) -> void:
	_action.hold_seconds = seconds


func is_highlighted() -> bool:
	return get_theme_stylebox(&"panel") == highlighted_style


## Nothing moves in a row except the fill, which is the progress itself.
func set_reduce_motion(_enabled: bool) -> void:
	pass


func _set_highlighted(on: bool) -> void:
	add_theme_stylebox_override(&"panel", highlighted_style if on else normal_style)


## Design guide (#178): one padding, one radius, the spacing scale and the type sizes. Price
## and button sit at the top of the line, next to the name, so every row aligns them the
## same way whatever the length of the effect text.
func _apply_tokens() -> void:
	for style: StyleBox in [normal_style, highlighted_style]:
		var flat := style as StyleBoxFlat
		if flat == null:
			continue
		flat.set_corner_radius_all(UiTokens.RADIUS_L)
		flat.set_border_width_all(UiTokens.BORDER)
		flat.content_margin_left = UiTokens.SPACE_5
		flat.content_margin_right = UiTokens.SPACE_4
		flat.content_margin_top = UiTokens.SPACE_3
		flat.content_margin_bottom = UiTokens.SPACE_3
	$Line.add_theme_constant_override(&"separation", UiTokens.SPACE_5)
	for box: Control in [$Line/Texts, $Line/Numbers]:
		box.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	$Line/Texts/LockLine.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_name.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	_price.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	for box: Control in [$Line/Numbers, _action]:
		box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# The price is centred on the button's height, so both share one baseline row.
	$Line/Numbers.custom_minimum_size.y = _action.custom_minimum_size.y
	$Line/Numbers.alignment = BoxContainer.ALIGNMENT_CENTER
