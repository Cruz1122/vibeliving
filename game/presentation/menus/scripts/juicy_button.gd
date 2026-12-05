extends Button
## Menu card with feedback: the selected card uses the lighter "selected" fill and
## a short light bar at its left edge, plus the crisp 2 px focus ring from
## menu_style.gd. It never grows on focus. Mouse and keyboard share ONE selection:
## hovering a card gives it the focus, and moving the focus with the keyboard
## un-highlights the card under the mouse. Pressing squashes it slightly and a
## light sweep crosses it; neither plays when the card is merely selected again
## (for example coming back from a submenu).

const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/button_shine.gdshader")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Scale while pressed. # PROVISIONAL (R5: menu feel)
@export var press_scale: float = 0.97
## Turns off the squash and the light sweep.
@export var reduce_motion: bool = false

var _scale_tween: Tween
var _shine_tween: Tween
var _shine: ColorRect
var _bar: ColorRect
var _hot: bool = false
var _normal_box: StyleBox
var _selected_box: StyleBox


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bar = ColorRect.new()
	_bar.name = "SelectionBar"
	_bar.color = Color(Palette.TEXT, 0.92)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	add_child(_bar, false, Node.INTERNAL_MODE_FRONT)
	_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_bar.offset_left = 8.0
	_bar.offset_right = 12.0
	_bar.offset_top = 14.0
	_bar.offset_bottom = -14.0
	_shine = ColorRect.new()
	_shine.name = "Shine"
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHINE_SHADER
	mat.set_shader_parameter(&"progress", -1.0)
	mat.set_shader_parameter(&"corner_radius", 16.0)
	_shine.material = mat
	add_child(_shine, false, Node.INTERNAL_MODE_FRONT)
	_shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_on_resized)
	var boxes: Array[StyleBox] = MenuStyle.soften_button(self)
	# The theme's hover look would highlight a second button; selection = focus.
	_normal_box = boxes[0]
	_selected_box = boxes[1]
	add_theme_stylebox_override(&"hover", _normal_box)
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_set_hot.bind(true))
	focus_exited.connect(_set_hot.bind(false))
	button_down.connect(_on_button_down)
	button_up.connect(func() -> void: _scale_to(1.0, 0.16))
	_on_resized()


## True while the button is the selected one (it has the focus).
func is_hot() -> bool:
	return _hot


## True while the light sweep crosses the button.
func is_shining() -> bool:
	return _shine_tween != null and _shine_tween.is_running()


func _on_mouse_entered() -> void:
	if focus_mode != Control.FOCUS_NONE and not disabled and is_visible_in_tree():
		grab_focus()  # steal the selection from the keyboard-focused button


func _on_button_down() -> void:
	_scale_to(press_scale, 0.06)
	_sweep()


func _set_hot(hot: bool) -> void:
	if hot == _hot:
		_bar.visible = hot
		return
	_hot = hot
	# The selected card uses the lighter fill; the rest look normal.
	add_theme_stylebox_override(&"normal", _selected_box if hot else _normal_box)
	add_theme_stylebox_override(&"hover", _selected_box if hot else _normal_box)
	_bar.visible = hot
	if hot:
		_stop_sweep()  # a sweep left over from the press that opened a submenu


func _scale_to(target: float, duration: float) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	if reduce_motion or not is_inside_tree():
		scale = Vector2.ONE
		return
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sweep() -> void:
	if reduce_motion or not is_inside_tree():
		return
	_stop_sweep()
	var mat := _shine.material as ShaderMaterial
	_shine_tween = create_tween()
	_shine_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), -0.25, 1.25, 0.45)
	_shine_tween.tween_callback(mat.set_shader_parameter.bind(&"progress", -1.0))


func _stop_sweep() -> void:
	if _shine_tween != null:
		_shine_tween.kill()
		_shine_tween = null
	(_shine.material as ShaderMaterial).set_shader_parameter(&"progress", -1.0)


func _on_resized() -> void:
	pivot_offset = size * 0.5
	(_shine.material as ShaderMaterial).set_shader_parameter(&"rect_size", size)
