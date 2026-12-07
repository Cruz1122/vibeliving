extends Control
## The silhouette of one quick access slot, drawn in code so it stays crisp at any
## resolution, ui scale and selection growth: a filled polygon with a thin antialiased
## outline and softly rounded corners. Each slot has its own shape (sketch of the user,
## 7/12): diamond, hexagon, circle, triangle and, for the fifth slot, a pentagon, the
## same family of regular figures. Internal to hud_quick_slot.tscn.

enum Kind { DIAMOND, HEXAGON, CIRCLE, TRIANGLE, PENTAGON }

## Corner rounding, as a share of the shape side.
const CORNER: float = 0.07
const CORNER_STEPS: int = 6
const CIRCLE_POINTS: int = 72
## Vertices of each figure in a 0-1 box (y down).
const POLYGONS: Dictionary = {
	Kind.DIAMOND: [Vector2(0.5, 0.0), Vector2(1.0, 0.5), Vector2(0.5, 1.0), Vector2(0.0, 0.5)],
	Kind.HEXAGON: [Vector2(0.25, 0.05), Vector2(0.75, 0.05), Vector2(1.0, 0.5), Vector2(0.75, 0.95), Vector2(0.25, 0.95), Vector2(0.0, 0.5)],
	Kind.TRIANGLE: [Vector2(0.5, 0.02), Vector2(1.0, 0.95), Vector2(0.0, 0.95)],
	Kind.PENTAGON: [Vector2(0.5, 0.03), Vector2(0.976, 0.376), Vector2(0.794, 0.935), Vector2(0.206, 0.935), Vector2(0.024, 0.376)],
}
## Square that holds the icon or the 3D model inside each figure: center and side in the
## 0-1 box. The triangle and the pentagon keep their content low, where they are widest.
const CONTENT: Dictionary = {
	Kind.DIAMOND: [Vector2(0.5, 0.5), 0.66],
	Kind.HEXAGON: [Vector2(0.5, 0.5), 0.72],
	Kind.CIRCLE: [Vector2(0.5, 0.5), 0.72],
	Kind.TRIANGLE: [Vector2(0.5, 0.64), 0.54],
	Kind.PENTAGON: [Vector2(0.5, 0.56), 0.64],
}

@export var kind: Kind = Kind.DIAMOND:
	set(value):
		kind = value
		queue_redraw()
var fill_color: Color = Color.BLACK:
	set(value):
		fill_color = value
		queue_redraw()
var border_color: Color = Color.WHITE:
	set(value):
		border_color = value
		queue_redraw()
## Outline width in screen pixels: it does not grow with the selection scale.
var border_width: float = 2.0:
	set(value):
		border_width = value
		queue_redraw()


func _draw() -> void:
	var outline: PackedVector2Array = get_outline()
	if outline.size() < 3:
		return
	draw_colored_polygon(outline, fill_color)
	var closed := outline.duplicate()
	closed.append(outline[0])
	var width: float = border_width / maxf(scale.x, 0.01)
	draw_polyline(closed, border_color, width, true)


## Outline of the figure in local coordinates, inset by half the border so the line
## stays inside the control.
func get_outline() -> PackedVector2Array:
	var inset: float = border_width * 0.5 + 0.5
	var box := Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0)
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return PackedVector2Array()
	if kind == Kind.CIRCLE:
		var points := PackedVector2Array()
		var radius: Vector2 = box.size * 0.5
		for i in CIRCLE_POINTS:
			var angle: float = TAU * i / CIRCLE_POINTS
			points.append(box.get_center() + Vector2(cos(angle), sin(angle)) * radius)
		return points
	var corners := PackedVector2Array()
	for unit: Vector2 in POLYGONS[kind]:
		corners.append(box.position + unit * box.size)
	return _rounded(corners, CORNER * minf(box.size.x, box.size.y))


## Square, in local coordinates, where the icon or the model goes.
func get_content_rect() -> Rect2:
	var data: Array = CONTENT[kind]
	var side: float = (data[1] as float) * minf(size.x, size.y)
	var center: Vector2 = (data[0] as Vector2) * size
	return Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)


## Point of the outline hit by a ray from the content center towards [param direction],
## in local coordinates (where the key and count badges sit on the edge).
func get_edge_point(direction: Vector2) -> Vector2:
	var origin: Vector2 = get_content_rect().get_center()
	var outline: PackedVector2Array = get_outline()
	var best: float = INF
	for i in outline.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(origin, origin + direction.normalized() * size.length(), outline[i], outline[(i + 1) % outline.size()])
		if hit != null:
			best = minf(best, origin.distance_to(hit))
	return origin if best == INF else origin + direction.normalized() * best


## Replaces each corner with a short curve tangent to both edges.
static func _rounded(corners: PackedVector2Array, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count: int = corners.size()
	for i in count:
		var corner: Vector2 = corners[i]
		var prev: Vector2 = corners[(i - 1 + count) % count]
		var next: Vector2 = corners[(i + 1) % count]
		var cut_in: float = minf(radius, corner.distance_to(prev) * 0.45)
		var cut_out: float = minf(radius, corner.distance_to(next) * 0.45)
		var start: Vector2 = corner + (prev - corner).normalized() * cut_in
		var end: Vector2 = corner + (next - corner).normalized() * cut_out
		for step in CORNER_STEPS + 1:
			var t: float = float(step) / CORNER_STEPS
			points.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
	return points
