class_name MissionTaskRow
extends HBoxContainer
## One line of the mission tracker: status glyph, the task text with its green
## wipe, the InputMap keycaps that finish its phrase, and an optional numeric
## counter. No background.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const KeyCap = preload("res://game/presentation/theme/scripts/key_cap.gd")
const ControlsRemap = preload("res://game/presentation/menus/scripts/controls_remap.gd")
const FILL_SHADER = preload("res://game/presentation/missions/assets/mission_text_fill.gdshader")

var _glyph_provider: Callable = Callable()
var _task: MissionTaskData = null
var _indicator: Label
var _line: HBoxContainer
var _text: Label
var _counter: Label
var _material: ShaderMaterial
var _ui_scale := 1.0
var _reduce_motion := false
var _current := 0.0
var _target := 1.0
var _completed := false
var _built := false
var _compact := false
var _fill_tween: Tween


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_ensure_built()


## Assigns the task and rebuilds the row at [param scale].
func setup(task: MissionTaskData, scale: float = 1.0) -> void:
	_task = task
	_ui_scale = scale
	if is_node_ready():
		_rebuild()


func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	if is_node_ready():
		_rebuild()


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled


## Compact rows keep only the status glyph and the task text: no counter, no key caps.
func set_compact(compact: bool) -> void:
	_compact = compact
	if _built:
		_refresh()
		_apply_compact()


func set_progress(current: float, target: float, completed: bool = false) -> void:
	_current = current
	_target = maxf(target, 0.0001)
	_completed = completed or current >= _target - 0.0001
	_ensure_built()
	_refresh()


func set_active(active: bool) -> void:
	_ensure_built()
	if _completed:
		_indicator.text = "✓"
		_indicator.add_theme_color_override(&"font_color", Palette.BUTTON_HOVER)
	elif active:
		_indicator.text = "▸"
		_indicator.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	else:
		_indicator.text = ""
	_text.modulate.a = 1.0 if (active or _completed) else 0.72


func play_complete() -> void:
	if _completed:
		_refresh()


func get_task_id() -> StringName:
	return _task.id if _task != null else &""


func get_text_label() -> Label:
	_ensure_built()
	return _text


func get_counter_text() -> String:
	_ensure_built()
	return _counter.text


func get_key_glyphs() -> PackedStringArray:
	_ensure_built()
	var glyphs := PackedStringArray()
	for child in _line.get_children():
		if child is Control and child.has_method(&"get_glyph"):
			glyphs.append(String(child.call(&"get_glyph")))
	return glyphs


func get_fill() -> float:
	_ensure_built()
	return float(_material.get_shader_parameter(&"fill"))


## Re-applies the label's screen rectangle after the tracker moved or scaled.
func refresh_layout() -> void:
	_on_text_resized()


func _ensure_built() -> void:
	if _built or not is_node_ready():
		return
	_rebuild()


func _rebuild() -> void:
	_built = true
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	_indicator = Label.new()
	_indicator.name = "Indicator"
	_indicator.custom_minimum_size = Vector2(roundi(24.0 * _ui_scale), 0)
	_indicator.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_indicator)

	_line = HBoxContainer.new()
	_line.name = "Line"
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.add_theme_constant_override(&"separation", 6)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)

	_text = Label.new()
	_text.name = "Text"
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override(&"font_color", Palette.TEXT)
	_text.add_theme_color_override(&"font_outline_color", Color(Palette.OUTLINE, 0.95))
	_text.add_theme_constant_override(&"outline_size", 6)
	_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.45))
	_text.add_theme_constant_override(&"shadow_offset_x", 2)
	_text.add_theme_constant_override(&"shadow_offset_y", 2)
	_text.add_theme_constant_override(&"shadow_outline_size", 2)
	_text.text = _task.text if _task != null else ""
	_material = ShaderMaterial.new()
	_material.shader = FILL_SHADER
	_material.set_shader_parameter(&"fill", 0.0)
	_material.set_shader_parameter(&"text_width", 1.0)
	_material.set_shader_parameter(&"done_color", Palette.BUTTON_HOVER)
	_text.material = _material
	_line.add_child(_text)

	_counter = Label.new()
	_counter.name = "Counter"
	_counter.custom_minimum_size = Vector2(roundi(86.0 * _ui_scale), 0)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_counter.add_theme_color_override(&"font_outline_color", Color(Palette.OUTLINE, 0.95))
	_counter.add_theme_constant_override(&"outline_size", 4)
	_line.add_child(_counter)

	_apply_fonts()
	_rebuild_keys()
	_text.resized.connect(_on_text_resized)
	_refresh()


func _apply_fonts() -> void:
	var task_size := maxi(roundi(24.0 * _ui_scale), 12)
	var counter_size := maxi(roundi(18.0 * _ui_scale), 10)
	_indicator.add_theme_font_size_override(&"font_size", task_size)
	_text.add_theme_font_size_override(&"font_size", task_size)
	_counter.add_theme_font_size_override(&"font_size", counter_size)
	_indicator.add_theme_color_override(&"font_outline_color", Color(Palette.OUTLINE, 0.95))
	_indicator.add_theme_constant_override(&"outline_size", 5)


## Source of the key cap text, see [method MissionTracker.set_glyph_provider].
func set_glyph_provider(provider: Callable) -> void:
	_glyph_provider = provider


## Redraws the key caps with the current provider.
func rebuild_keys() -> void:
	if _built:
		_rebuild_keys()


func _rebuild_keys() -> void:
	for child in _line.get_children():
		if child != _text and child != _counter:
			_line.remove_child(child)
			child.free()
	var glyphs := _action_glyphs()
	var insert_at := _line.get_children().find(_text) + 1
	for glyph: String in glyphs:
		if glyph.is_empty():
			continue
		var cap := KeyCap.make(glyph, maxi(roundi(18.0 * _ui_scale), 11))
		_line.add_child(cap)
		_line.move_child(cap, insert_at)
		insert_at += 1
	_apply_compact()


func _action_glyphs() -> PackedStringArray:
	var glyphs := PackedStringArray()
	if _task == null:
		return glyphs
	for action: StringName in _task.key_actions:
		if _glyph_provider.is_valid():
			var glyph: String = _glyph_provider.call(action)
			if not glyph.is_empty():
				glyphs.append(glyph)
			continue
		if not InputMap.has_action(action):
			continue
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				glyphs.append(ControlsRemap.describe(event))
				break
	return glyphs


func _refresh() -> void:
	if not _built:
		return
	_text.text = _task.text if _task != null else ""
	var ratio := clampf(_current / _target, 0.0, 1.0)
	if _completed:
		ratio = 1.0
	_indicator.text = "✓" if _completed else ("▸" if ratio > 0.0 or _current > 0.0 else "")
	_indicator.add_theme_color_override(&"font_color",
		Palette.BUTTON_HOVER if _completed else Palette.TEXT_MUTED)
	if _task != null and (_target > 1.0 or not _task.unit.is_empty()):
		_counter.text = "(%s/%s%s)" % [
			_number(_current), _number(_target), (" " + _task.unit) if not _task.unit.is_empty() else "",
		]
		_counter.visible = not _compact
	else:
		_counter.text = ""
		_counter.visible = false
	_counter.add_theme_color_override(&"font_color",
		Palette.BUTTON_HOVER if _completed else Palette.TEXT_MUTED)
	_text.modulate.a = 1.0 if (_completed or _current > 0.0) else 0.72
	if _material != null:
		_tween_fill(ratio)
	_on_text_resized()


func _apply_compact() -> void:
	for child in _line.get_children():
		if child != _text and child != _counter and child is Control:
			(child as Control).visible = not _compact


func _tween_fill(value: float) -> void:
	if not is_inside_tree() or _reduce_motion:
		_material.set_shader_parameter(&"fill", value)
		return
	if _fill_tween != null:
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.tween_method(
		func(v: float) -> void: _material.set_shader_parameter(&"fill", v),
		float(_material.get_shader_parameter(&"fill")), value, 0.15)


func _on_text_resized() -> void:
	if _material != null and _text != null:
		_material.set_shader_parameter(&"rect_position", _text.get_global_rect().position)
		_material.set_shader_parameter(&"rect_width", maxf(_text.size.x, 1.0))


func _number(value: float) -> String:
	if _task != null and _task.unit == "lucas":
		return _thousands(roundi(value))
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return "%.1f" % value


static func _thousands(value: int) -> String:
	var text := str(absi(value))
	var out := ""
	while text.length() > 3:
		out = "." + text.right(3) + out
		text = text.left(text.length() - 3)
	return ("-" if value < 0 else "") + text + out
