extends Control
## Loading look «La chispa salta»: loading_spark_logo.gd in its own 3D viewport.
##
## Site contract (loading_screen.gd): set_built, get_built, get_piece_count,
## get_lit_count, is_settled, reduce_motion.

const SparkLogo = preload("res://game/presentation/menus/scripts/loading_spark_logo.gd")

const NativeStage = preload("res://game/presentation/theme/scripts/native_stage.gd")

const PIECES := 10

var reduce_motion := false:
	set(value):
		reduce_motion = value
		if _logo != null and _logo.reduce_motion != value:
			_logo.reduce_motion = value
			if _logo.is_node_ready():
				_logo.reset()
				_logo.set_target(_built)

var _logo: Control
var _built := 0


func _init() -> void:
	custom_minimum_size = Vector2(1400, 560)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var container := NativeStage.new()
	container.name = "View"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.transparent_bg = true
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	container.add_child(viewport)
	_logo = SparkLogo.new()
	_logo.name = "Logo"
	viewport.add_child(_logo)


func set_built(count: int, _hurry: bool = false) -> void:
	var next := clampi(count, 0, PIECES)
	if next < _built:
		_logo.reset()
	_built = next
	_logo.set_target(_built)


func get_built() -> int:
	return _built


func get_piece_count() -> int:
	return PIECES


func get_lit_count() -> int:
	return _logo.get_lit_count()


func is_settled() -> bool:
	return _logo.is_idle()
