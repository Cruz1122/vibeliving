extends PanelContainer
## Balance in the top right corner (team decision of 1/12: it no longer sits next to the
## clock). Styled like a quick access slot: a glass hexagon (hud_quick_shape.gd, the same
## drawing code) tinted green with the white banknote line icon inside, and the amount
## beside it in the quick access label font. Internal to hud.tscn; the HUD root is the
## only public API (docs/contracts/presentation_hud.md).

const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
## Glass tint while the balance is zero or positive. # PROVISIONAL (R5: bill color)
const BILL_TINT := Color(0.298, 0.765, 0.353)
const OUTLINE_SIZE: int = 4
## A balance below zero also carries a down triangle and the word below, so the debt does
## not rest on the colour or the minus sign alone (A12-014, UIX-010).
const DEBT_WORD: String = "deuda"
const DEBT_MARK := Vector2(16, 14)
const DEBT_FONT_SIZE: int = 20

var _balance: int = 0
var _has_balance: bool = false
var _style: HudStyle
var _debt_fill_mesh: ArrayMesh
var _debt_rim_mesh: ArrayMesh

@onready var _label: Label = $Row/Value
@onready var _shape: Control = $Row/Shape
@onready var _bill: Control = $Row/Shape/Icon

var _debt_tag: HBoxContainer


func _ready() -> void:
	_shape.border_width = UiTokens.BORDER
	_shape.resized.connect(_layout_icon)
	# Dark outline: the amount has no plate behind it, so it must read over bright skies.
	_label.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	_label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	_build_debt_tag()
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
	_shape.motion_source = _style
	_shape.reduce_motion = _style != null and _style.reduce_motion
	_debt_tag.visible = _has_balance and in_debt


func is_debt_marked() -> bool:
	return _debt_tag != null and _debt_tag.visible


func _build_debt_tag() -> void:
	_debt_tag = HBoxContainer.new()
	_debt_tag.name = "DebtTag"
	_debt_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debt_tag.add_theme_constant_override(&"separation", 6)
	_debt_tag.visible = false
	var triangle := PackedVector2Array([Vector2(0, 0), Vector2(DEBT_MARK.x, 0), Vector2(DEBT_MARK.x * 0.5, DEBT_MARK.y)])
	_debt_fill_mesh = QuickShape.build_polygon_mesh(triangle)
	_debt_rim_mesh = QuickShape.build_aa_ribbon_mesh(triangle, 2.0, 0.8)
	var mark := Control.new()
	mark.name = "Mark"
	mark.custom_minimum_size = DEBT_MARK
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		if _debt_fill_mesh != null:
			mark.draw_mesh(_debt_fill_mesh, null, Transform2D.IDENTITY, Palette.TEXT)
		if _debt_rim_mesh != null:
			mark.draw_mesh(_debt_rim_mesh, null, Transform2D.IDENTITY, Palette.TRACK))
	_debt_tag.add_child(mark)
	var word := Label.new()
	word.name = "Word"
	word.text = DEBT_WORD
	word.theme_type_variation = &"BoldLabel"
	word.add_theme_font_size_override(&"font_size", DEBT_FONT_SIZE)
	word.add_theme_color_override(&"font_outline_color", Palette.TRACK)
	word.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debt_tag.add_child(word)
	$Row.add_child(_debt_tag)


func _layout_icon() -> void:
	var content: Rect2 = _shape.get_content_rect()
	_bill.position = content.position
	_bill.size = content.size
