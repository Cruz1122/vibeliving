extends Control
## The creator's «Controles»: the options' remapping list (keyboard and gamepad) in
## the options' glass panel, over a dimmed creator. It only relays the list's
## intents; whoever composes the creator applies and saves them and sends the
## bindings back ([method set_input_bindings]). Esc, the close button or a click
## outside closes it, except while a binding listens for its new key.

signal binding_change_requested(action: StringName, event: InputEvent)
signal reset_requested
signal closed

const ControlsRemap := preload("res://game/presentation/menus/scripts/controls_remap.gd")
const GlassButton := preload("res://game/presentation/character_creator/scripts/creator_glass_button.gd")
const QuickShape := preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const Palette := preload("res://game/presentation/theme/scripts/palette.gd")
const MENU_PANEL: StyleBox = preload("res://game/presentation/menus/assets/styles/menu_panel.tres")
const TITLE := "Controles"
const SUBTITLE := "Toca una tecla o un botón del mando para cambiarlo."
## The panel's size, kept inside the screen with this margin.
const PANEL_SIZE := Vector2(1040, 760)
const SCREEN_MARGIN := 48.0

var reduce_motion := false

var _panel: PanelContainer
var _scroll: ScrollContainer
var _remap: Control
var _close: Button
var _tween: Tween


func _init() -> void:
	name = "ControlsPanel"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(Palette.BACKGROUND, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	var box := MENU_PANEL.duplicate() as StyleBoxFlat
	if box != null:
		box.set_corner_radius_all(20)
		box.corner_detail = 16
		box.anti_aliasing = true
		_panel.add_theme_stylebox_override(&"panel", box)
	add_child(_panel)
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 32)
	_panel.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 18)
	margin.add_child(stack)

	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 16)
	stack.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override(&"separation", 2)
	header.add_child(titles)
	var title := Label.new()
	title.name = "Title"
	title.text = TITLE
	title.theme_type_variation = &"BoldLabel"
	title.add_theme_font_size_override(&"font_size", 36)
	title.add_theme_color_override(&"font_color", Palette.TEXT)
	titles.add_child(title)
	var subtitle := Label.new()
	subtitle.text = SUBTITLE
	subtitle.add_theme_font_size_override(&"font_size", 18)
	subtitle.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	titles.add_child(subtitle)
	_close = GlassButton.new()
	_close.name = "CloseButton"
	_close.custom_minimum_size = Vector2(56, 56)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.tooltip_text = "Cerrar"
	_close.idle_tint = QuickShape.NEUTRAL
	_close.idle_kind = QuickShape.Kind.HEXAGON
	_close.active_kind = QuickShape.Kind.CIRCLE
	_close.pressed.connect(close)
	header.add_child(_close)
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.draw.connect(func() -> void:
		var mid := cross.size * 0.5
		for k in 2:
			var arm := Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * 9.0
			cross.draw_line(mid - arm, mid + arm, Color(1, 1, 1, 0.95), 3.0, true))
	_close.add_child(cross)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(_scroll)
	var inner := MarginContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override(&"margin_right", 14)
	_scroll.add_child(inner)
	_remap = ControlsRemap.new()
	_remap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remap.binding_change_requested.connect(binding_change_requested.emit)
	_remap.reset_requested.connect(reset_requested.emit)
	inner.add_child(_remap)
	resized.connect(_place)


func _ready() -> void:
	_place()


## Remappable actions ([action id, Spanish label] pairs) and their bindings, as the
## options menu receives them.
func set_input_bindings(labels: Array, bindings: Dictionary) -> void:
	_remap.set_actions(labels)
	_remap.set_bindings(bindings)


func get_remap() -> Control:
	return _remap


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	_place()
	_focus_first.call_deferred()
	if _tween != null:
		_tween.kill()
	_panel.scale = Vector2.ONE
	_panel.modulate.a = 1.0
	modulate.a = 1.0
	if reduce_motion:
		return
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.86, 0.86)
	_panel.modulate.a = 0.0
	modulate.a = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.16)
	_tween.tween_property(_panel, ^"scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, ^"modulate:a", 1.0, 0.18)


func close() -> void:
	if not visible:
		return
	if _remap.is_listening():
		return
	if _tween != null:
		_tween.kill()
	visible = false
	closed.emit()


func _focus_first() -> void:
	if not visible:
		return
	for node in _remap.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus()
			return
	_close.grab_focus()


## Centres the panel and keeps it on screen.
func _place() -> void:
	var side := Vector2(minf(PANEL_SIZE.x, size.x - SCREEN_MARGIN * 2.0), minf(PANEL_SIZE.y, size.y - SCREEN_MARGIN * 2.0))
	_panel.custom_minimum_size = side.max(Vector2(320, 240))
	_panel.size = _panel.custom_minimum_size
	_panel.position = ((size - _panel.size) * 0.5).max(Vector2.ZERO)
	_panel.pivot_offset = _panel.size * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and not Rect2(_panel.position, _panel.size).has_point((event as InputEventMouseButton).position):
		close()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()
