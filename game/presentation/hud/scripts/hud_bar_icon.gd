extends Control
## Placeholder vector icons drawn in code, shaped after the GCD mockup:
## brain (dopamine), "Zz" (sleep), lightning (stress), thought cloud (rumination).
## PROVISIONAL (R5: bar icons) — replace with final icon art when it exists.

enum Kind { BRAIN, SLEEP, LIGHTNING, CLOUD, STAR }  # STAR: employee experience (#189)

@export var kind: Kind = Kind.BRAIN:
	set(value):
		kind = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var o: Vector2 = (size - Vector2(s, s)) * 0.5
	match kind:
		Kind.BRAIN:
			_draw_brain(o, s)
		Kind.SLEEP:
			_draw_sleep(o, s)
		Kind.LIGHTNING:
			_draw_lightning(o, s)
		Kind.CLOUD:
			_draw_cloud(o, s)
		Kind.STAR:
			_draw_star(o, s)


func _draw_star(o: Vector2, s: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r: float = 0.48 if i % 2 == 0 else 0.2
		var a: float = -PI * 0.5 + i * PI / 5.0
		points.append(o + (Vector2(0.5, 0.52) + Vector2(cos(a), sin(a)) * r) * s)
	draw_colored_polygon(points, color)


func _draw_brain(o: Vector2, s: float) -> void:
	var lobes: Array[Vector3] = [
		Vector3(0.30, 0.42, 0.22), Vector3(0.50, 0.32, 0.24), Vector3(0.70, 0.42, 0.22),
		Vector3(0.36, 0.62, 0.22), Vector3(0.64, 0.62, 0.22), Vector3(0.50, 0.55, 0.22),
	]
	for lobe in lobes:
		draw_circle(o + Vector2(lobe.x, lobe.y) * s, lobe.z * s, color)
	var line_color: Color = color.darkened(0.35)
	draw_line(o + Vector2(0.5, 0.2) * s, o + Vector2(0.5, 0.78) * s, line_color, maxf(1.5, s * 0.05))
	draw_arc(o + Vector2(0.32, 0.45) * s, s * 0.1, PI * 0.2, PI * 1.2, 8, line_color, maxf(1.0, s * 0.04))
	draw_arc(o + Vector2(0.68, 0.45) * s, s * 0.1, -PI * 0.2, PI * 0.8, 8, line_color, maxf(1.0, s * 0.04))


func _draw_sleep(o: Vector2, s: float) -> void:
	_draw_z(o + Vector2(0.05, 0.12) * s, s * 0.55, maxf(2.0, s * 0.12))
	_draw_z(o + Vector2(0.55, 0.5) * s, s * 0.38, maxf(1.5, s * 0.1))


func _draw_z(top_left: Vector2, w: float, thickness: float) -> void:
	var a: Vector2 = top_left
	var b: Vector2 = top_left + Vector2(w, 0)
	var c: Vector2 = top_left + Vector2(0, w)
	var d: Vector2 = top_left + Vector2(w, w)
	draw_polyline(PackedVector2Array([a, b, c, d]), color, thickness, true)


func _draw_lightning(o: Vector2, s: float) -> void:
	var points := PackedVector2Array([
		Vector2(0.58, 0.04), Vector2(0.22, 0.56), Vector2(0.46, 0.56),
		Vector2(0.36, 0.96), Vector2(0.78, 0.40), Vector2(0.54, 0.40), Vector2(0.66, 0.04),
	])
	for i in points.size():
		points[i] = o + points[i] * s
	draw_colored_polygon(points, color)


func _draw_cloud(o: Vector2, s: float) -> void:
	var puffs: Array[Vector3] = [
		Vector3(0.30, 0.50, 0.20), Vector3(0.50, 0.38, 0.25), Vector3(0.72, 0.48, 0.20),
		Vector3(0.48, 0.58, 0.22), Vector3(0.66, 0.60, 0.16),
	]
	for puff in puffs:
		draw_circle(o + Vector2(puff.x, puff.y) * s, puff.z * s, color)
	draw_circle(o + Vector2(0.20, 0.84) * s, 0.07 * s, color)
	draw_circle(o + Vector2(0.10, 0.96) * s, 0.04 * s, color)
