extends RefCounted
## The advance hint of a fullscreen cinematic and its hold-to-skip state, shared by
## ending_sequence.gd and story_cinematic.gd (T-150 / A13-012). The owner scene has the
## nodes AdvanceHint (with HoldClip > HoldWipe > HoldFill and LabelMargin > Label >
## DarkClip > LabelDark) and SubtitlePanel / Subtitle as unique names; the owner decides
## what a tap and a completed hold do, this only tracks the key, draws the fill and
## pauses the owner while the window is out of focus.

const Palette := preload("res://game/presentation/theme/scripts/palette.gd")

## Actions that advance a cinematic (the keyboard also has Esc, the mouse its left button).
const ADVANCE_ACTIONS: Array[StringName] = [&"ui_confirm", &"ui_accept", &"ui_cancel"]
## Milliseconds after the window gets its focus back during which a mouse click is not an
## advance: it is the click that refocused the window, not a decision about the story.
const FOCUS_CLICK_GUARD_MSEC: int = 300
## Keys shown in the hint, in order, with the Spanish name of the ones that differ.
const KEY_NAMES: Dictionary = {KEY_SPACE: "Espacio", KEY_ESCAPE: "Esc", KEY_ENTER: "Enter"}

var _hint: Control
var _clip: Control
var _wipe: Control
var _fill: Panel
var _label: Label
var _dark_clip: Control
var _dark_label: Label
var _down: bool = false
var _held_for: float = 0.0
var _focus_paused: bool = false
var _focus_returned_msec: int = -FOCUS_CLICK_GUARD_MSEC
var _mode_before: Node.ProcessMode = Node.PROCESS_MODE_INHERIT


## Finds the hint nodes under [param owner] (all optional except the hint itself).
func bind(owner: Control) -> void:
	_hint = owner.get_node("%AdvanceHint")
	_clip = owner.get_node_or_null("%HoldClip")
	_wipe = owner.get_node_or_null("%HoldWipe")
	_fill = owner.get_node_or_null("%HoldFill") as Panel
	_label = owner.get_node_or_null("%AdvanceHint/LabelMargin/Label") as Label
	_dark_clip = owner.get_node_or_null("%DarkClip")
	_dark_label = owner.get_node_or_null("%LabelDark") as Label
	set_hint_text(binding_text())


## Colors of the subtitle panel, the hint panel and the hold fill from the shared palette
## at runtime, so a theme change reaches them without editing the scenes.
func apply_palette(subtitle_panel: Control, subtitle: Label) -> void:
	for panel: Control in [subtitle_panel, _hint]:
		var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		if box == null:
			continue
		box = box.duplicate() as StyleBoxFlat
		box.bg_color = Color(Palette.PANEL, box.bg_color.a)
		box.border_color = Palette.PANEL_BORDER
		# The hold fill is a child of this panel. Padding here would shrink it
		# into an inset bar; the label keeps its own margin.
		if panel == _hint:
			box.content_margin_left = 0
			box.content_margin_top = 0
			box.content_margin_right = 0
			box.content_margin_bottom = 0
		panel.add_theme_stylebox_override(&"panel", box)
	subtitle.add_theme_color_override(&"font_color", Palette.TEXT)
	_style_fill()


## True for the events that advance a cinematic: the advance actions and the left mouse
## button.
static func is_advance_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	for action: StringName in ADVANCE_ACTIONS:
		if InputMap.has_action(action) and event.is_action(action):
			return true
	return false


## "Clic / Enter / Espacio / Esc: siguiente. Mantener: saltar", with the keys the
## advance actions have in the InputMap right now.
static func binding_text() -> String:
	var names: PackedStringArray = ["Clic"]
	for action: StringName in ADVANCE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		for event: InputEvent in InputMap.action_get_events(action):
			if not event is InputEventKey:
				continue
			var key := event as InputEventKey
			var code: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
			if code == KEY_NONE or code == KEY_KP_ENTER:
				continue
			var key_name: String = KEY_NAMES.get(code, OS.get_keycode_string(code))
			if not names.has(key_name):
				names.append(key_name)
	return "%s: siguiente. Mantener: saltar" % " / ".join(names)


func set_hint_text(text: String) -> void:
	if _label != null:
		_label.text = text
	_sync_covered_text(_wipe.size.x if _wipe != null else 0.0)


## Freezes [param owner] (its timers, its stage and its input) while the window has no
## focus and gives it back when the focus returns, so a player who tabs out does not
## miss the story (T-331, A13-009). A disabled owner never sees the release of a key that
## was held when the focus left, so the hold is released here: it must not complete after
## the refocus with no key down. The click that refocuses the window is ignored for
## [constant FOCUS_CLICK_GUARD_MSEC] (see [method is_refocus_click]).
func set_focus_paused(owner: Node, paused: bool) -> void:
	if paused == _focus_paused:
		return
	_focus_paused = paused
	if paused:
		release()
		_mode_before = owner.process_mode
		owner.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		owner.process_mode = _mode_before
		_focus_returned_msec = Time.get_ticks_msec()


func is_focus_paused() -> bool:
	return _focus_paused


## True for a mouse click that arrives right after the focus came back: the beat timer
## stood still while the window was out, so the guard of the beat no longer protects
## against it.
func is_refocus_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton \
		and Time.get_ticks_msec() - _focus_returned_msec < FOCUS_CLICK_GUARD_MSEC


func press() -> void:
	_down = true
	_held_for = 0.0


func release() -> void:
	_down = false
	_held_for = 0.0
	set_fill(0.0)


func is_down() -> bool:
	return _down


## Advances the hold by [param delta]; true once it reached [param seconds] (the hold
## is released then). Nothing happens while the key is up or [param seconds] is 0.
func tick(delta: float, seconds: float) -> bool:
	if not _down or seconds <= 0.0:
		return false
	_held_for += delta
	set_fill(_held_for / seconds)
	if _held_for >= seconds:
		release()
		return true
	return false


## Width of the lighter fill across the whole advance hint, 0 to 1.
func get_fill_ratio() -> float:
	if _clip == null or _wipe == null or _clip.size.x <= 1.0:
		return 0.0
	return clampf(_wipe.size.x / _clip.size.x, 0.0, 1.0)


func set_fill(ratio: float) -> void:
	if _clip == null or _wipe == null or _fill == null:
		return
	var full := _clip.size
	var width := full.x * clampf(ratio, 0.0, 1.0)
	_wipe.position = Vector2.ZERO
	_wipe.size = Vector2(width, full.y)
	_fill.position = Vector2.ZERO
	_fill.size = full
	_wipe.visible = width >= 1.0
	_sync_covered_text(width)


func _style_fill() -> void:
	var source := _hint.get_theme_stylebox(&"panel") as StyleBoxFlat
	if source == null or _fill == null:
		return
	var box := StyleBoxFlat.new()
	var radius := maxi(source.get_corner_radius(CORNER_TOP_LEFT) - source.border_width_left, 0)
	box.set_corner_radius_all(radius)
	box.bg_color = Palette.TEXT_MUTED
	_fill.add_theme_stylebox_override(&"panel", box)
	if _dark_label != null:
		_dark_label.add_theme_color_override(&"font_color", Color(source.bg_color.r, source.bg_color.g, source.bg_color.b))


## The part of the label the fill already covers is drawn again in the dark color.
func _sync_covered_text(fill_width: float) -> void:
	if _dark_clip == null or _dark_label == null or _label == null or _clip == null:
		return
	_dark_label.text = _label.text
	_dark_label.position = Vector2.ZERO
	_dark_label.size = _label.size
	var text_origin := _label.global_position.x - _clip.global_position.x
	var covered := clampf(fill_width - text_origin, 0.0, _label.size.x)
	_dark_clip.position = Vector2.ZERO
	_dark_clip.size = Vector2(covered, _label.size.y)
