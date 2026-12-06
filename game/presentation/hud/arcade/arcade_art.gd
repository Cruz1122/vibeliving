extends RefCounted
## Shared renderer for the code-drawn arcade art (`arcade_cabinet.gd` primitives).
##
## Keeping the painter in one place means the catalog icons, the cabinet murals and
## the tests all read the same recipe. Every primitive is convex or a stroked line,
## because Godot does not promise concave polygon filling.

static func draw_parts(host: CanvasItem, parts: Array[Dictionary], origin: Vector2, scale: float) -> void:
	for part in parts:
		var kind: StringName = part.kind
		var color: Color = part.color
		match kind:
			&"poly":
				host.draw_colored_polygon(_points(part.points, origin, scale), color)
			&"line":
				host.draw_polyline(_points(part.points, origin, scale), color, maxf(float(part.get("width", 3.0)) * scale, 1.0), true)
			&"rect":
				var rect: Rect2 = part.rect
				if bool(part.filled):
					host.draw_rect(Rect2(origin + rect.position * scale, rect.size * scale), color)
				else:
					host.draw_rect(Rect2(origin + rect.position * scale, rect.size * scale), color, false,
						maxf(float(part.width) * scale, 1.0), true)
			&"circle":
				if bool(part.filled):
					host.draw_circle(origin + (part.center as Vector2) * scale, float(part.radius) * scale, color,
						true, -1.0, true)
				else:
					host.draw_circle(origin + (part.center as Vector2) * scale, float(part.radius) * scale, color,
						false, maxf(float(part.width) * scale, 1.0), true)
			&"arc":
				host.draw_arc(origin + (part.center as Vector2) * scale, float(part.radius) * scale,
					float(part.start), float(part.end), 32, color, maxf(float(part.width) * scale, 1.0), true)


static func _points(points: Array, origin: Vector2, scale: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(points.size())
	for i in points.size():
		result[i] = origin + (points[i] as Vector2) * scale
	return result


## Points of an ellipse, useful for drawn frames and rings.
static func ellipse_points(center: Vector2, radius_x: float, radius_y: float, steps: int = 48) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(steps)
	for i in steps:
		var angle := TAU * float(i) / float(steps)
		result[i] = center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y)
	return result


## A soft vertical gradient built from thin rectangles (no shader needed).
static func vertical_gradient(host: CanvasItem, rect: Rect2, top: Color, bottom: Color, steps: int = 24) -> void:
	var slice := rect.size.y / float(steps)
	for i in steps:
		var color := top.lerp(bottom, float(i) / float(maxi(steps - 1, 1)))
		host.draw_rect(Rect2(rect.position + Vector2(0, slice * i), Vector2(rect.size.x, slice + 1.0)), color)


## A soft horizontal band, used by the fog cabinet.
static func horizontal_band(host: CanvasItem, rect: Rect2, color: Color, steps: int = 16) -> void:
	var slice := rect.size.y / float(steps)
	for i in steps:
		var fade := 1.0 - absf(float(i) / float(maxi(steps - 1, 1)) * 2.0 - 1.0)
		host.draw_rect(Rect2(rect.position + Vector2(0, slice * i), Vector2(rect.size.x, slice + 1.0)),
			Color(color, color.a * fade))


static func star_points(center: Vector2, radius: float, points: int = 4) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(points * 2)
	for i in points * 2:
		var angle := -PI * 0.5 + PI * float(i) / float(points)
		var r := radius if i % 2 == 0 else radius * 0.42
		result[i] = center + Vector2(cos(angle) * r, sin(angle) * r)
	return result
