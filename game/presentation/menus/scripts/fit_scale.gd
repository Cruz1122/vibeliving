extends Container
## Keeps a fixed size whatever its child needs: the child is laid out at its own
## minimum size (or this size, if larger) and scaled down to fit (concept B, 7/12: the
## options inside the round pause keep the size of the disc on every page).

@export var fixed_size: Vector2 = Vector2(480, 560)


func _get_minimum_size() -> Vector2:
	return fixed_size


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	for child in get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		var need: Vector2 = control.get_combined_minimum_size()
		var k: float = minf(1.0, minf(size.x / maxf(need.x, 1.0), size.y / maxf(need.y, 1.0)))
		var laid: Vector2 = (size / k).max(need)
		control.scale = Vector2.ONE * k
		control.position = (size - laid * k) * 0.5
		control.size = laid
