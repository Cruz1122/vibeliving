extends PanelContainer
## One HUD row (dark pill): icon, name, pill bar and percentage. Internal to
## hud.tscn; the HUD root is the only public API (docs/contracts/presentation_hud.md).

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")
const BarIcon = preload("res://game/presentation/hud/scripts/hud_bar_icon.gd")

@export var display_name: String = ""
@export var icon_kind: BarIcon.Kind = BarIcon.Kind.BRAIN
@export var fill_color: Color = Color.WHITE
## Fill with the dopamine rainbow instead of [member fill_color].
@export var use_rainbow: bool = false
## Fill color while the row is critical (transparent = no change).
@export var critical_color: Color = Color(0, 0, 0, 0)

var _shown: float = 0.0
var _critical: bool = false
var _tween: Tween
var _material: ShaderMaterial

@onready var _icon: Control = $Row/Icon
@onready var _name_label: Label = $Row/Name
@onready var _bar: ColorRect = $Row/Bar
@onready var _percent_label: Label = $Row/Percent


func _ready() -> void:
	_name_label.text = display_name
	_icon.kind = icon_kind
	_icon.color = fill_color
	_material = ShaderMaterial.new()
	_material.shader = PillBarShader
	_material.set_shader_parameter(&"track_color", Palette.TRACK)
	_material.set_shader_parameter(&"border_color", Palette.BAR_BORDER)
	if use_rainbow:
		_material.set_shader_parameter(&"use_gradient", true)
		_material.set_shader_parameter(&"fill_gradient", _make_rainbow())
	_bar.material = _material
	_bar.resized.connect(_on_bar_resized)
	_on_bar_resized()
	_refresh_fill_color()
	_apply(_shown)


## Moves the shown value to [param target] over [param duration] seconds (0 = instant).
func show_value(target: float, duration: float) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	if duration <= 0.0 or not is_inside_tree():
		_apply(target)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, _shown, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_critical(critical: bool) -> void:
	_critical = critical and critical_color.a > 0.0
	_refresh_fill_color()


func is_critical() -> bool:
	return _critical


func get_shown_value() -> float:
	return _shown


func get_percent_text() -> String:
	return _percent_label.text


func _apply(value: float) -> void:
	_shown = value
	if not is_node_ready():
		return
	_material.set_shader_parameter(&"value", value)
	_percent_label.text = "%d%%" % roundi(value * 100.0)


func _refresh_fill_color() -> void:
	if _material == null:
		return
	var color: Color = critical_color if _critical else fill_color
	_material.set_shader_parameter(&"fill_color", color)
	_material.set_shader_parameter(&"use_gradient", use_rainbow and not _critical)


func _on_bar_resized() -> void:
	_material.set_shader_parameter(&"rect_size", _bar.size)


func _make_rainbow() -> GradientTexture1D:
	var gradient := Gradient.new()
	var stops: Array[Color] = Palette.DOPAMINE_GRADIENT
	var offsets := PackedFloat32Array()
	for i in stops.size():
		offsets.append(float(i) / float(stops.size() - 1))
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(stops)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
