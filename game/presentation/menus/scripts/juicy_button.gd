extends Button
## Menu button with feedback: when pressed it squashes and a light sweep crosses
## it; that sweep only plays on a real press, never when the button is selected
## again (for example coming back from a submenu). Mouse and keyboard share ONE
## selection: hovering a button gives it the focus, and moving the focus with the
## keyboard un-highlights the button under the mouse. The selected button shows
## the lighter "hover" fill and the thin light ring (menu_style.gd) and lifts to
## HOT_SCALE with a soft overshoot (team, 7/12: animated glass buttons); the release
## springs back with a short flash of light. reduce_motion keeps scale 1 and no flash.

const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/button_shine.gdshader")
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")

## Scale while pressed. # PROVISIONAL (R5: menu feel)
@export var press_scale: float = 0.94
## Scale of the selected (hovered or focused) button. # PROVISIONAL (R5: menu feel)
@export var hot_scale: float = 1.05

const FLASH := 1.3
const FLASH_TIME := 0.28
## Turns off the squash and the light sweep.
@export var reduce_motion: bool = false
## Navigation and secondary actions use the menu's purple palette.
@export var secondary: bool = false
## Ring menus (menu_ring.gd, concept B of 7/12): no box of its own; the ring draws the
## glass segment and hides the button, which keeps the focus and the clicks.
@export var glass: bool = false

## Click and hover area in local coordinates (a ring segment, set by menu_ring.gd);
## empty = the whole rect.
var hit_polygon: PackedVector2Array = PackedVector2Array()

var _scale_tween: Tween
var _flash_tween: Tween
var _shine_tween: Tween
var _shine: ColorRect
var _hot: bool = false
var _normal_box: StyleBox
var _selected_box: StyleBox


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_shine = ColorRect.new()
	_shine.name = "Shine"
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHINE_SHADER
	mat.set_shader_parameter(&"progress", -1.0)
	mat.set_shader_parameter(&"corner_radius", 18.0)
	_shine.material = mat
	add_child(_shine, false, Node.INTERNAL_MODE_FRONT)
	_shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_on_resized)
	var boxes: Array[StyleBox] = MenuStyle.soften_button(self, secondary)
	# The theme's hover look would highlight a second button; selection = focus.
	_normal_box = boxes[0]
	_selected_box = boxes[1]
	if glass:
		var clear := StyleBoxFlat.new()  # no fill, no border: the glass figure is the button
		clear.draw_center = false
		clear.set_content_margin_all(8)
		_normal_box = clear
		_selected_box = clear
		for state: StringName in [&"normal", &"pressed", &"disabled", &"hover_pressed"]:
			add_theme_stylebox_override(state, _normal_box)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = MenuStyle.Palette.TEXT_MUTED
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(40)
		ring.shadow_size = 0
		add_theme_stylebox_override(&"focus", ring)
		mat.set_shader_parameter(&"corner_radius", 40.0)
	add_theme_stylebox_override(&"hover", _normal_box)
	_sync_toggle_boxes()
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_set_hot.bind(true))
	focus_exited.connect(_set_hot.bind(false))
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	_on_resized()


## True while the button is the selected one (it has the focus).
func is_hot() -> bool:
	return _hot


func _has_point(point: Vector2) -> bool:
	if hit_polygon.size() < 3:
		return Rect2(Vector2.ZERO, size).has_point(point)
	return Geometry2D.is_point_in_polygon(point, hit_polygon)


## True while the light sweep crosses the button.
func is_shining() -> bool:
	return _shine_tween != null and _shine_tween.is_running()


func _on_mouse_entered() -> void:
	if focus_mode != Control.FOCUS_NONE and not disabled and is_visible_in_tree():
		grab_focus()  # steal the selection from the keyboard-focused button


func _on_button_down() -> void:
	_scale_to(press_scale, 0.06)
	_sweep()


func _on_button_up() -> void:
	_scale_to(hot_scale if _hot else 1.0, 0.32, Tween.TRANS_ELASTIC)
	if reduce_motion or not is_inside_tree():
		return
	if _flash_tween != null:
		_flash_tween.kill()
	self_modulate = Color(FLASH, FLASH, FLASH)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "self_modulate", Color.WHITE, FLASH_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_hot(hot: bool) -> void:
	if hot == _hot:
		return
	_hot = hot
	_scale_to(hot_scale if hot else 1.0, 0.16)
	# The selected button uses the lighter "hover" color; the rest look normal.
	add_theme_stylebox_override(&"normal", _selected_box if hot else _normal_box)
	add_theme_stylebox_override(&"hover", _selected_box if hot else _normal_box)
	_sync_toggle_boxes()
	if hot:
		_stop_sweep()  # a sweep left over from the press that opened a submenu


func _scale_to(target: float, duration: float, trans: Tween.TransitionType = Tween.TRANS_BACK) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	if reduce_motion or not is_inside_tree():
		scale = Vector2.ONE
		return
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2(target, target), duration).set_trans(trans).set_ease(Tween.EASE_OUT)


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
	var mat := _shine.material as ShaderMaterial
	mat.set_shader_parameter(&"rect_size", size)
	# The sweep is masked to the button's own figure (cut corners for the glass look).
	var box := _normal_box as StyleBoxFlat
	if box != null:
		mat.set_shader_parameter(&"corner_radius", float(box.corner_radius_top_left))
		mat.set_shader_parameter(&"cut_corners", box.corner_detail == 1)


# Design guide (#178): a toggle shows its state in the text ("Sí"/"No"), not with the
# dark "pressed" green, so an on toggle looks like any other button (one green).
func _sync_toggle_boxes() -> void:
	if not toggle_mode:
		return
	var box: StyleBox = _selected_box if _hot else _normal_box
	add_theme_stylebox_override(&"pressed", box)
	add_theme_stylebox_override(&"hover_pressed", box)
