extends PanelContainer
## Hold-to-confirm button of the shop: a thin outline with the key and the text, and a faint
## fill of the action green that grows while the key or the mouse is held. Letting go before
## it is full empties it and nothing happens. It only paints and reports; internal to the
## shop feature.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## The fill reached the end. The fill is already empty again when this is emitted.
signal completed()
## The button got the keyboard focus (interactive buttons only).
signal selected()

## Seconds the key or the mouse must stay down to complete. # PROVISIONAL (R5: tiempo de mantener)
@export var hold_seconds: float = 0.8
## True: it takes the mouse, the focus and the keys (Enter, the interact button) itself. False: it only paints,
## and its owner starts and stops the hold.
@export var interactive: bool = false
## Strength of the green fill. Kept low on purpose: the fill is a hint, not a highlight.
@export_range(0.0, 1.0) var fill_alpha: float = 0.3
## Alpha of the outline while the button is not focused.
@export_range(0.0, 1.0) var idle_border_alpha: float = 0.5

## Keys that hold an interactive button (besides the left mouse button).
const HOLD_ACTIONS: Array[StringName] = [&"ui_accept", &"interact"]
const DISABLED_ALPHA := UiTokens.DISABLED_ALPHA

var _progress: float = 0.0
var _holding: bool = false
var _watch_action: StringName = &""  # released when Input says this action is up
var _enabled: bool = true
var _fill := StyleBoxFlat.new()
var _track := StyleBoxFlat.new()
var _cap := UiTokens.chip_style()  # the key: a chip with the same outline as the button

@onready var _before: Label = $Line/Before
@onready var _key_cap: Control = $Line/KeyCap
@onready var _key: Label = $Line/KeyCap/Key
@onready var _after: Label = $Line/After


func _ready() -> void:
	for box: StyleBoxFlat in [_track, _fill]:
		box.set_corner_radius_all(UiTokens.RADIUS_L)
	# No background (the label floats next to the object): only the outline and the fill.
	_track.draw_center = false
	_track.set_border_width_all(UiTokens.BORDER)
	_track.content_margin_left = UiTokens.SPACE_4
	_track.content_margin_right = UiTokens.SPACE_4
	_track.content_margin_top = UiTokens.SPACE_1
	_track.content_margin_bottom = UiTokens.SPACE_1
	_cap.draw_center = false
	_cap.content_margin_left = UiTokens.SPACE_2
	_cap.content_margin_right = UiTokens.SPACE_2
	_cap.content_margin_top = 0
	_cap.content_margin_bottom = 0
	_key_cap.add_theme_stylebox_override(&"panel", _cap)
	($Line as HBoxContainer).add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_fill.bg_color = Color(Palette.ACCENT, fill_alpha)
	add_theme_stylebox_override(&"panel", _track)
	focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW
	focus_entered.connect(func() -> void:
		_refresh_border()
		selected.emit())
	focus_exited.connect(func() -> void:
		cancel_hold()
		_refresh_border())
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			cancel_hold())
	set_process(false)
	_refresh_border()


## Texts of the button: [param before] the key, the [param key] itself (empty hides the
## key cap) and [param after] it. "Mantén", "Clic derecho", "para comprar".
func set_texts(before: String, key: String, after: String) -> void:
	_before.text = before
	_before.visible = not before.is_empty()
	_key.text = key
	_key_cap.visible = not key.is_empty()
	_after.text = after
	_after.visible = not after.is_empty()


## A disabled button looks dimmed and never fills.
func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	modulate.a = 1.0 if enabled else DISABLED_ALPHA
	if not enabled:
		cancel_hold()


func is_enabled() -> bool:
	return _enabled


## Starts filling. With [param watch_action], it stops by itself as soon as that action is
## no longer held (Input). Returns false when disabled; true also when it was already filling.
func begin_hold(watch_action: StringName = &"") -> bool:
	if not _enabled or not is_visible_in_tree():
		return false
	if _holding:
		return true
	_holding = true
	_watch_action = watch_action if InputMap.has_action(watch_action) else &""
	_progress = 0.0
	set_process(true)
	queue_redraw()
	return true


## Let go: an unfinished fill empties and nothing is emitted.
func cancel_hold() -> void:
	if not _holding and _progress == 0.0:
		return
	_holding = false
	_watch_action = &""
	_progress = 0.0
	set_process(false)
	queue_redraw()


func is_holding() -> bool:
	return _holding


## 0 to 1.
func get_progress() -> float:
	return _progress


## Visible text, for example "Mantén E para comprar".
func get_text() -> String:
	var parts: PackedStringArray = []
	for text: String in [_before.text, _key.text, _after.text]:
		if not text.is_empty():
			parts.append(text)
	return " ".join(parts)


func _process(delta: float) -> void:
	if not _holding:
		set_process(false)
		return
	if _watch_action != &"" and not Input.is_action_pressed(_watch_action):
		cancel_hold()
		return
	_progress = minf(_progress + delta / maxf(hold_seconds, 0.01), 1.0)
	queue_redraw()
	if _progress >= 1.0:
		_holding = false
		_watch_action = &""
		_progress = 0.0
		set_process(false)
		completed.emit()


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton:
		var is_interact_mouse: bool = event.button_index == MOUSE_BUTTON_RIGHT and event.is_action(&"interact")
		if event.button_index != MOUSE_BUTTON_LEFT and not is_interact_mouse:
			return
		accept_event()
		if event.pressed:
			if focus_mode != Control.FOCUS_NONE:
				grab_focus()
			begin_hold()
		else:
			cancel_hold()
		return
	if not _is_hold_key(event):
		return
	accept_event()
	if event.is_echo():
		return
	if event.is_pressed():
		begin_hold()
	else:
		cancel_hold()


func _is_hold_key(event: InputEvent) -> bool:
	if event is InputEventMouse:
		return false
	for action in HOLD_ACTIONS:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


## The fill sits inside the outline and grows from the left.
func _draw() -> void:
	if _progress <= 0.0:
		return
	var inner := Rect2(Vector2.ZERO, size).grow(-2.0)
	inner.size.x *= _progress
	if inner.size.x >= 1.0:
		draw_style_box(_fill, inner)


func _refresh_border() -> void:
	var focused: bool = interactive and has_focus()
	_track.border_color = Color(Palette.TEXT_MUTED, 1.0 if focused else idle_border_alpha)
	_cap.border_color = _track.border_color
