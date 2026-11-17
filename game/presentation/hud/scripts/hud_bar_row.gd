extends HBoxContainer
## One HUD row: icon, name, bar and percentage. Internal to hud.tscn; the HUD
## root is the only public API (docs/contracts/presentation_hud.md).

@export var display_name: String = ""
## Placeholder icon color until icon art exists. PROVISIONAL (R5: bar icons).
@export var icon_color: Color = Color.WHITE
@export var bar_variation: StringName = &""
## Variation used while the row is critical (empty = no change).
@export var critical_variation: StringName = &""

var _shown: float = 0.0
var _tween: Tween

@onready var _icon: ColorRect = $Icon
@onready var _name_label: Label = $Name
@onready var _bar: ProgressBar = $Bar
@onready var _percent_label: Label = $Percent


func _ready() -> void:
	_name_label.text = display_name
	_icon.color = icon_color
	_bar.theme_type_variation = bar_variation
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
	var use_critical: bool = critical and critical_variation != &""
	_bar.theme_type_variation = critical_variation if use_critical else bar_variation


func _apply(value: float) -> void:
	_shown = value
	if not is_node_ready():
		return
	_bar.value = value
	_percent_label.text = "%d%%" % roundi(value * 100.0)
