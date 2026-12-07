extends VBoxContainer
## Chips under the clock, one per unexpected event still going on (#189): icon and
## "<title> · en curso" (plus the domain's detail). Text, not only color. Display only.
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const EventNotice = preload("res://game/presentation/hud/scripts/hud_event_notice.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 8)


## [param events]: Array of {id, title, detail}, in start order.
func show_events(events: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for event in events:
		add_child(_chip(event))
	visible = not events.is_empty()


func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for chip in get_children():
		texts.append((chip.find_child("Text", true, false) as Label).text)
	return texts


func _chip(event: Dictionary) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "Event_%s" % event["id"]
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# As wide as the bars, never wider: a long detail wraps instead of widening the column
	# (a wider column would stretch the bars toward the notices at the top center).
	chip.size_flags_horizontal = Control.SIZE_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.PANEL, 0.85)
	style.set_border_width_all(2)
	style.border_color = Palette.PANEL_BORDER   # no orange (shared palette of 2/12)
	style.set_corner_radius_all(UiTokens.RADIUS_M)
	style.content_margin_left = UiTokens.SPACE_3
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_2
	style.content_margin_bottom = UiTokens.SPACE_2
	chip.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	chip.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kind: StringName = event["id"]
	icon.draw.connect(func() -> void: EventNotice.draw_event_icon(icon, kind, Rect2(Vector2.ZERO, icon.size), EventNotice.START_COLOR))
	row.add_child(icon)
	var text := Label.new()
	text.name = "Text"
	text.theme_type_variation = &"BoldLabel"
	text.add_theme_font_size_override(&"font_size", 22)
	text.add_theme_color_override(&"font_color", Palette.TEXT)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var detail: String = event.get("detail", "")
	text.text = "%s · en curso%s" % [event["title"], (" · " + detail) if not detail.is_empty() else ""]
	row.add_child(text)
	return chip
