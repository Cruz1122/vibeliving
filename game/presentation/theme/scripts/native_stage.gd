extends SubViewportContainer
## Full-area container of a 3D stage, drawn with one pixel per real screen pixel.
##
## The interface is laid out at 1920x1080 and stretched to the window, and a plain
## container gives its SubViewport the size in those units: on a 1440p or 4K screen the
## stage was drawn at 1080p and blown up, softer than the game behind it, and on a small
## window it drew pixels nobody saw. Here the container takes the size in real pixels and
## is scaled back, so the picture matches the window on any PC.


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(fit)
	var parent := get_parent() as Control
	if parent != null:
		parent.resized.connect(fit)
	fit()


## Real pixels per interface unit.
func get_pixel_scale() -> float:
	return get_viewport().get_stretch_transform().get_scale().x


func fit() -> void:
	if not is_inside_tree():
		return  # the parent also resizes while the scene is being taken down
	var area := get_parent_area_size()
	var pixels := (area * get_pixel_scale()).round()
	if pixels.x < 1.0 or pixels.y < 1.0:
		return  # minimized
	position = Vector2.ZERO
	size = pixels
	scale = area / pixels
