extends Container
## The four title tiles sit on a tighter upward arch than the wordmark and hang
## down toward it. A straight row left them flat and high above the word.

const SEPARATION := 26.0
## Total bend of the row. Steeper than title_logo.arc_degrees so the tiles read as an arch.
const ARC_DEGREES := 64.0
## How far the row overlaps the wordmark control, closing the empty gap under the tiles.
const SINK := 80.0


func _get_minimum_size() -> Vector2:
	var tiles := _tiles()
	if tiles.is_empty():
		return Vector2.ZERO
	return _layout(tiles)["size"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var tiles := _tiles()
		if tiles.is_empty():
			return
		var laid: Dictionary = _layout(tiles)
		var shift: float = laid["shift"]
		for item: Dictionary in laid["items"]:
			var tile: Control = item["tile"]
			var tile_size: Vector2 = item["size"]
			var along: float = item["along"]
			fit_child_in_rect(tile, Rect2(size.x * 0.5 + along - tile_size.x * 0.5, item["top"] + shift, tile_size.x, tile_size.y))
			tile.pivot_offset = tile.size * 0.5
			tile.rotation = item["theta"]


## Places each tile on a circular arch: center high, ends lower, tilted to the tangent.
func _layout(tiles: Array[Control]) -> Dictionary:
	var arc: float = deg_to_rad(ARC_DEGREES)
	var span := _span(tiles)
	var radius := span / maxf(arc, 0.001)
	var items: Array[Dictionary] = []
	var cursor := 0.0
	var min_top := 0.0
	var max_bottom := 0.0
	var max_extent := 0.0
	for tile in tiles:
		var tile_size := tile.get_combined_minimum_size()
		var center_x := cursor + tile_size.x * 0.5
		var theta := (center_x / span - 0.5) * arc
		var along := radius * sin(theta)
		var drop := radius * (1.0 - cos(theta))
		var half := _rotated_half(tile_size, theta)
		var center_y := drop + tile_size.y * 0.5
		min_top = minf(min_top, center_y - half.y)
		max_bottom = maxf(max_bottom, center_y + half.y)
		max_extent = maxf(max_extent, absf(along) + half.x)
		items.append({"tile": tile, "size": tile_size, "along": along, "top": drop, "theta": theta})
		cursor += tile_size.x + SEPARATION
	var shift := -min_top
	# The tiles draw past this rect, into the wordmark's empty top, so the row sits lower.
	var height := maxf(max_bottom + shift - SINK, 1.0)
	return {"items": items, "shift": shift, "size": Vector2(max_extent * 2.0, height)}


func _tiles() -> Array[Control]:
	var tiles: Array[Control] = []
	for child in get_children():
		if child is Control and (child as Control).visible:
			tiles.append(child)
	return tiles


func _span(tiles: Array[Control]) -> float:
	var span := 0.0
	for tile in tiles:
		span += tile.get_combined_minimum_size().x
	if tiles.size() > 1:
		span += SEPARATION * (tiles.size() - 1)
	return maxf(span, 1.0)


func _rotated_half(tile_size: Vector2, theta: float) -> Vector2:
	var c := absf(cos(theta))
	var s := absf(sin(theta))
	return Vector2(tile_size.x * 0.5 * c + tile_size.y * 0.5 * s, tile_size.x * 0.5 * s + tile_size.y * 0.5 * c)
