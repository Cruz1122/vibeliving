extends Control
## Placeholder app shown until each real app lands (Crews #14, LinkedOut #15,
## ScrollTok / Stopify #16). Shows the app header and which card will fill it.

const PENDING_CARD: Dictionary[StringName, String] = {
	&"crews": "#14",
	&"linkedout": "#15",
	&"scrolltok": "#16",
	&"stopify": "#16",
}
const AppButton = preload("res://game/presentation/phone/scripts/phone_app_button.gd")

var app_id: StringName = &""

@onready var _title: Label = %AppTitle
@onready var _body: Label = %AppBody
@onready var _header: Panel = $Header


func configure(id: StringName, display_name: String) -> void:
	app_id = id
	if not is_node_ready():
		await ready
	_title.text = display_name
	_body.text = "Esta app llega en la tarjeta %s." % PENDING_CARD.get(id, "?")
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.357, 0.373, 0.78) if id == &"crews" else AppButton.TILE_COLORS.get(id, Color.DIM_GRAY)
	_header.add_theme_stylebox_override(&"panel", box)
