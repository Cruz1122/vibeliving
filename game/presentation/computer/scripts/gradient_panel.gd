extends PanelContainer
## Container filled with one color or a gradient, with rounded corners. StyleBoxFlat
## cannot hold a gradient and StyleBoxTexture cannot round its corners, so the shape
## is drawn here. Children are laid out as in any PanelContainer.

const ARC_STEPS := 6

## Radius of the top corners and of the bottom corners, in pixels.
@export var radius_top: float = 0.0:
	set(value):
		radius_top = value
		queue_redraw()
@export var radius_bottom: float = 0.0:
	set(value):
		radius_bottom = value
		queue_redraw()

var _colors: PackedColorArray = [Color.WHITE]
var _texture: GradientTexture2D


func _init() -> void:
	set_content_margins(0, 0, 0, 0)
	resized.connect(queue_redraw)


## One stop paints a plain color. [param fill_to] is the end of the gradient, from the
## top left corner, in 0-1 of the size.
func set_fill(colors: PackedColorArray, fill_to: Vector2 = Vector2(1, 0)) -> void:
	_colors = colors if not colors.is_empty() else PackedColorArray([Color.WHITE])
	if _colors.size() > 1:
		var gradient := Gradient.new()
		var offsets := PackedFloat32Array()
		for i in _colors.size():
			offsets.append(float(i) / float(_colors.size() - 1))
		gradient.offsets = offsets
		gradient.colors = _colors
		if _texture == null:
			_texture = GradientTexture2D.new()
			_texture.width = 128
			_texture.height = 128
			_texture.changed.connect(queue_redraw)
		_texture.gradient = gradient
		_texture.fill_from = Vector2.ZERO
		_texture.fill_to = fill_to
	queue_redraw()


func get_fill() -> PackedColorArray:
	return _colors


func set_content_margins(left: float, top: float, right: float, bottom: float) -> void:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = left
	box.content_margin_top = top
	box.content_margin_right = right
	box.content_margin_bottom = bottom
	add_theme_stylebox_override(&"panel", box)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var points: PackedVector2Array = _outline()
	if _colors.size() == 1 or _texture == null:
		draw_colored_polygon(points, _colors[0])
		return
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(point / size)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, _texture)


func _outline() -> PackedVector2Array:
	var top: float = minf(radius_top, minf(size.x, size.y) * 0.5)
	var bottom: float = minf(radius_bottom, minf(size.x, size.y) * 0.5)
	var points := PackedVector2Array()
	# Clockwise from the top left corner: centers and start angles of the arcs.
	var corners: Array = [
		[Vector2(top, top), top, PI],
		[Vector2(size.x - top, top), top, PI * 1.5],
		[Vector2(size.x - bottom, size.y - bottom), bottom, 0.0],
		[Vector2(bottom, size.y - bottom), bottom, PI * 0.5],
	]
	for corner: Array in corners:
		var r: float = corner[1]
		if r <= 0.5:
			points.append(corner[0])
			continue
		for step in ARC_STEPS + 1:
			var angle: float = corner[2] + PI * 0.5 * float(step) / float(ARC_STEPS)
			points.append(corner[0] + Vector2(cos(angle), sin(angle)) * r)
	return points
