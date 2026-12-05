extends Button
## Pop-up notification banner at the top of the phone screen (Crews message or
## offer). It slides down, stays [member duration] seconds and slides back up.
## Pressing it emits [signal opened] with the app it belongs to (Crews or Mensajes, id &"chateo");
## the phone then opens that app (navigation only).
## No audio here: the phone plays its optional `notification_sound` (#25).

## The player pressed the banner.
signal opened(app_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const CREWS := Color(0.357, 0.373, 0.78)  # 5B5FC7, the Crews icon violet
const CHATEO := Color(0.13, 0.72, 0.79)   # 22B8C9, the Mensajes icon
const HEIGHT := 96.0
const MARGIN := 12.0

## Seconds on screen. # PROVISIONAL (R5: banner duration)
@export var duration: float = 3.0
## Seconds of the slide in / out.
@export var slide_time: float = 0.22
## Turns off the slide (the banner just appears and disappears).
@export var reduce_motion: bool = false

var _title: Label
var _body: Label
var _tween: Tween
var _app_id: StringName = &"crews"
var _icon_box: StyleBoxFlat
var _letter: Label


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	clip_text = true
	text = ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := _box(Color(Palette.PANEL, 0.97))
	add_theme_stylebox_override(&"normal", normal)
	add_theme_stylebox_override(&"hover", _box(Color(0.16, 0.16, 0.21, 0.98)))
	add_theme_stylebox_override(&"pressed", _box(Color(0.08, 0.08, 0.1, 0.98)))
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var icon := PanelContainer.new()
	icon.custom_minimum_size = Vector2(52, 52)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_box := StyleBoxFlat.new()
	_icon_box = icon_box
	icon_box.bg_color = CREWS
	icon_box.set_corner_radius_all(UiTokens.RADIUS_L)
	icon_box.set_border_width_all(UiTokens.BORDER)
	icon_box.border_color = Palette.OUTLINE
	icon.add_theme_stylebox_override(&"panel", icon_box)
	var letter := Label.new()
	_letter = letter
	letter.text = "C"
	letter.theme_type_variation = &"BoldLabel"
	letter.add_theme_font_size_override(&"font_size", UiTokens.SUBTITLE)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_child(letter)
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	_title = Label.new()
	_title.theme_type_variation = &"BoldLabel"
	_title.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_title)
	_body = Label.new()
	_body.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	_body.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_body)
	pressed.connect(_on_pressed)
	var parent := get_parent() as Control
	if parent != null:
		parent.resized.connect(_fit_width)  # The screen may still be 0 wide on the first frame.
	hide()


## Shows (or refreshes) the banner with [param title] and [param body].
func notify(title: String, body: String, app_id: StringName = &"crews") -> void:
	_app_id = app_id
	_icon_box.bg_color = CHATEO if app_id == &"chateo" else CREWS
	_letter.text = "M" if app_id == &"chateo" else "C"   # M: Mensajes (#176)
	_title.text = title
	_body.text = body.replace("\n", " ")
	if _tween != null:
		_tween.kill()
	show()
	_fit_width()
	var shown_y: float = MARGIN
	var hidden_y: float = -HEIGHT - MARGIN
	if reduce_motion or slide_time <= 0.0 or not is_inside_tree():
		position.y = shown_y
		if is_inside_tree():
			_tween = create_tween()
			_tween.tween_interval(duration)
			_tween.tween_callback(dismiss)
		return
	position.y = hidden_y
	_tween = create_tween()
	_tween.tween_property(self, "position:y", shown_y, slide_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(duration)
	_tween.tween_property(self, "position:y", hidden_y, slide_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)


## Hides the banner right away.
func dismiss() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	hide()


## Spans the parent width minus the margins (set by hand: the tween moves position).
func _fit_width() -> void:
	var parent := get_parent() as Control
	if parent == null:
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position.x = MARGIN
	size = Vector2(parent.size.x - MARGIN * 2.0, HEIGHT)


func get_app_id() -> StringName:
	return _app_id if visible else &""


func get_title() -> String:
	return _title.text


func _on_pressed() -> void:
	dismiss()
	opened.emit(_app_id)


func _box(bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(UiTokens.RADIUS_L)
	# Shared palette of 2/12: panel border, no yellow, a soft shadow.
	box.set_border_width_all(UiTokens.BORDER)
	box.border_color = Palette.PANEL_BORDER
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 4)
	return box
