extends Label
## The interaction prompt under the reticle. A text "keys · action" (keyboard or gamepad,
## see key_cap.gd) is shown as keycaps plus the action; any other text (notices like
## "Mando conectado") stays a plain label. Callers keep setting [member text].

const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const HudIcon = preload("res://game/presentation/hud/scripts/hud_icon.gd")
const HudBalance = preload("res://game/presentation/hud/scripts/hud_balance.gd")
const CAP_SIZE: int = 20

var _shown: String = ""
## Price shown after the prompt with the wallet's banknote icon, and the text it belongs
## to: any other text (a notice that replaced the prompt) shows no price.
var _price := 0
var _price_text := ""
var _shown_price := 0
var _line: Control
var _hold_progress := -1.0


func set_hold_progress(progress: float) -> void:
	_hold_progress = progress
	queue_redraw()


func _draw() -> void:
	if _hold_progress < 0.0:
		return
	var center := Vector2(size.x * 0.5, -24.0)
	draw_arc(center, 17.0, 0.0, TAU, 48, Color(0.04, 0.04, 0.05, 0.8), 5.0, true)
	draw_arc(center, 17.0, -PI / 2.0, -PI / 2.0 + TAU * _hold_progress, 48, Color.WHITE, 3.0, true)


## Shows [param price] (lukas, 0 for none) with the money icon while [member text] is
## [param for_text].
func set_price(for_text: String, price: int) -> void:
	_price_text = for_text
	_price = price


func _process(_delta: float) -> void:
	var price := _price if text == _price_text else 0
	if text == _shown and price == _shown_price:
		return
	_shown = text
	_shown_price = price
	if is_instance_valid(_line):
		_line.queue_free()
		_line = null
	var caps: bool = KeyCap.is_key_entry(text)
	self_modulate.a = 0.0 if caps else 1.0
	if not caps:
		return
	_line = KeyCap.line(text, CAP_SIZE)
	for row: Node in _line.get_children():
		for hint: Node in row.get_children():
			var label: Label = hint.get_node_or_null("Text")
			if label != null:
				label.add_theme_color_override(&"font_outline_color", get_theme_color(&"font_outline_color"))
				label.add_theme_constant_override(&"outline_size", get_theme_constant(&"outline_size"))
				if price > 0:
					_add_price(label, price)
	add_child(_line)
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Adds " — [icon] amount" after [param label], so the price reads like the HUD balance.
func _add_price(label: Label, amount: int) -> void:
	label.text += " —"
	var price: Label = label.duplicate()
	price.name = "Price"
	price.text = CurrencyFormat.format(amount)
	var icon: Control = HudIcon.new()
	icon.name = "MoneyIcon"
	icon.kind = HudIcon.Kind.BILL
	icon.color = HudBalance.BILL_TINT
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(CAP_SIZE, CAP_SIZE) * 1.3
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := label.get_parent()
	row.add_child(icon)
	row.add_child(price)


## The keycap line shown, or null when the prompt is plain text (tests).
func get_key_line() -> Control:
	return _line
