extends Button
## Menu button with feedback: grows and gets a light sweep on hover/focus, squashes
## when pressed and shows the yellow pointer cursor. Same feel as the title button.

const SHINE_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/button_shine.gdshader")

## Scale while hovered or focused. # PROVISIONAL (R5: menu feel)
@export var hover_scale: float = 1.06
## Scale while pressed. # PROVISIONAL (R5: menu feel)
@export var press_scale: float = 0.94
## Turns off scaling and the light sweep.
@export var reduce_motion: bool = false

var _scale_tween: Tween
var _shine_tween: Tween
var _shine: ColorRect
var _hot: bool = false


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
	mouse_entered.connect(_set_hot.bind(true))
	mouse_exited.connect(func() -> void: _set_hot(has_focus()))
	focus_entered.connect(_set_hot.bind(true))
	focus_exited.connect(func() -> void: _set_hot(is_hovered()))
	button_down.connect(func() -> void: _scale_to(press_scale, 0.06))
	button_up.connect(func() -> void: _scale_to(hover_scale if _hot else 1.0, 0.18))
	_on_resized()


## True while the button is hovered or focused (tests).
func is_hot() -> bool:
	return _hot


func _set_hot(hot: bool) -> void:
	if hot == _hot:
		return
	_hot = hot
	_scale_to(hover_scale if hot else 1.0, 0.18)
	if hot:
		_sweep()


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
	if _shine_tween != null:
		_shine_tween.kill()
	var mat := _shine.material as ShaderMaterial
	_shine_tween = create_tween()
	_shine_tween.tween_method(func(v: float) -> void: mat.set_shader_parameter(&"progress", v), -0.25, 1.25, 0.45)


func _on_resized() -> void:
	pivot_offset = size * 0.5
	(_shine.material as ShaderMaterial).set_shader_parameter(&"rect_size", size)
