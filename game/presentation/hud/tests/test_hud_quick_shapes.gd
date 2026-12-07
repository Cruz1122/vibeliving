extends SceneTree
## Headless test for the shaped quick access slots (design of the user, 7/12): each slot
## has its own figure (diamond, hexagon, circle, triangle, pentagon), the icon or model
## stays inside it, the name goes below it, the key and the units are badges on its edge,
## and the selected figure grows to 120 % from its center without moving the others or
## overlapping anything (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_quick_shapes.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin", &"human"]
const SHAPES: Array[int] = [QuickShape.Kind.DIAMOND, QuickShape.Kind.HEXAGON, QuickShape.Kind.CIRCLE, QuickShape.Kind.TRIANGLE, QuickShape.Kind.PENTAGON]
const SELECTED_SCALE: float = 1.2

var _failures: int = 0


func _initialize() -> void:
	await _test_shapes()
	await _test_layout_inside_slot()
	await _test_growth()
	await _test_growth_tween_and_reduce_motion()
	await _test_selection_before_ready()
	for ui_scale: float in [0.6, 1.0, 1.25]:
		await _test_no_overlap(ui_scale)
	if _failures == 0:
		print("PASS test_hud_quick_shapes")
	quit(1 if _failures > 0 else 0)


func _test_shapes() -> void:
	var hud: Control = await _make_hud()
	var kinds: Array[int] = []
	for slot_id in SLOT_IDS:
		kinds.append(_slot(hud, slot_id).get_shape_kind())
	_check(kinds == SHAPES, "keys 1-5 are diamond, hexagon, circle, triangle, pentagon (%s)" % [kinds])
	for slot_id in SLOT_IDS:
		var shape: Control = _slot(hud, slot_id).get_shape_node()
		var outline: PackedVector2Array = shape.get_outline()
		_check(outline.size() >= 12, "%s: the figure has a smooth outline (%d points)" % [slot_id, outline.size()])
		var bounds := Rect2(outline[0], Vector2.ZERO)
		for point in outline:
			bounds = bounds.expand(point)
		_check(Rect2(Vector2.ZERO, shape.size).encloses(bounds), "%s: the outline stays inside its control" % slot_id)
		_check(bounds.size.x > shape.size.x * 0.85 and bounds.size.y > shape.size.y * 0.85, "%s: the figure fills its box (%s)" % [slot_id, bounds.size])
		var content: Rect2 = shape.get_content_rect()
		_check(Geometry2D.is_point_in_polygon(content.get_center(), outline), "%s: the icon center is inside the figure" % slot_id)
		var inner := content.grow(-content.size.x * 0.2)
		var inside := true
		for corner: Vector2 in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
			inside = inside and Geometry2D.is_point_in_polygon(corner, outline)
		_check(inside, "%s: the icon area lies inside the figure" % slot_id)
	hud.free()


func _test_layout_inside_slot() -> void:
	var hud: Control = await _make_hud()
	for slot_id in SLOT_IDS:
		hud.set_quick_slot_count(slot_id, 7)
	for slot_id in SLOT_IDS:
		var slot: Control = _slot(hud, slot_id)
		var shape: Control = slot.get_shape_node()
		var name_label: Label = slot.get_node("Name")
		var shape_rect: Rect2 = _grown_rect(shape)
		_check(name_label.get_global_rect().position.y >= shape_rect.end.y - 0.5, "%s: the name sits below the grown figure" % slot_id)
		_check(name_label.text == slot.get_name_text() and not shape.is_ancestor_of(name_label), "%s: the name is not inside the figure" % slot_id)
		var icon: Control = shape.get_node("Icon")
		_check(shape.is_ancestor_of(icon) and shape.is_ancestor_of(shape.get_node("Preview")), "%s: icon and model stay inside the figure" % slot_id)
		var number: Label = slot.get_node("Number")
		_check(number.visible and number.text == slot.get_number_text(), "%s: the key badge is shown" % slot_id)
		var edge: Vector2 = shape.get_global_transform() * shape.get_edge_point(Vector2(-1, -1))
		_check(number.get_global_rect().grow(0.5).has_point(edge), "%s: the key badge sits on the edge of the figure" % slot_id)
		var count: Label = slot.get_node("Count")
		var consumable: bool = slot_id in [&"papas", &"speedmin", &"human"]
		_check(count.visible == consumable, "%s: the units badge only for consumables" % slot_id)
		for label: Label in [number, count, name_label]:
			_check(label.size.x + 0.5 >= label.get_minimum_size().x and label.size.y + 0.5 >= label.get_minimum_size().y, "%s: '%s' is not cut" % [slot_id, label.text])
		_check(Rect2(Vector2.ZERO, slot.size).encloses(Rect2(name_label.position, name_label.size)), "%s: the name fits in the cell" % slot_id)
	hud.free()


func _test_growth() -> void:
	var hud: Control = await _make_hud()
	hud.style.reduce_motion = true
	var before: Dictionary = {}
	for slot_id in SLOT_IDS:
		before[slot_id] = [_slot(hud, slot_id).get_global_rect(), _grown_rect(_slot(hud, slot_id).get_shape_node()), _slot(hud, slot_id).get_node("Name").get_global_rect()]
	for selected in SLOT_IDS:
		hud.set_selected_quick_slot(selected)
		await process_frame
		var slot: Control = _slot(hud, selected)
		var shape: Control = slot.get_shape_node()
		_check(is_equal_approx(slot.get_shape_scale(), SELECTED_SCALE) and shape.scale.is_equal_approx(Vector2.ONE * SELECTED_SCALE), "%s: the selected figure grows to 120 %%" % selected)
		var grown: Rect2 = _grown_rect(shape)
		var plain: Rect2 = before[selected][1]
		_check(grown.get_center().distance_to(plain.get_center()) < 0.5, "%s: it grows from its center" % selected)
		_check(grown.size.is_equal_approx(plain.size * SELECTED_SCALE), "%s: 120 %% of its size (%s vs %s)" % [selected, grown.size, plain.size])
		_check(is_equal_approx(slot.get_outline_width(), 2.0), "%s: the outline stays 2 px when grown" % selected)
		for other in SLOT_IDS:
			var other_slot: Control = _slot(hud, other)
			_check(other_slot.get_global_rect() == before[other][0] and other_slot.get_node("Name").get_global_rect() == before[other][2], "%s selected: %s does not move" % [selected, other])
			if other != selected:
				_check(is_equal_approx(other_slot.get_shape_scale(), 1.0), "%s selected: %s keeps its size" % [selected, other])
				_check(not grown.intersects(_grown_rect(other_slot.get_shape_node())), "%s selected: it does not overlap %s" % [selected, other])
		_check(slot.get_global_rect().encloses(grown), "%s: the grown figure stays in its own cell" % selected)
	hud.free()


func _test_growth_tween_and_reduce_motion() -> void:
	var hud: Control = await _make_hud()
	hud.set_selected_quick_slot(&"papas")
	var slot: Control = _slot(hud, &"papas")
	await process_frame
	var mid: float = slot.get_shape_scale()
	_check(mid > 1.0 and mid < SELECTED_SCALE, "the growth is a smooth tween (%.3f after one frame)" % mid)
	await create_timer(0.4).timeout
	_check(is_equal_approx(slot.get_shape_scale(), SELECTED_SCALE), "the tween ends at 120 %")
	hud.set_selected_quick_slot(&"phone")
	await create_timer(0.4).timeout
	_check(is_equal_approx(slot.get_shape_scale(), 1.0) and is_equal_approx(_slot(hud, &"phone").get_shape_scale(), SELECTED_SCALE), "the old slot shrinks back as the new one grows")
	hud.style.reduce_motion = true
	hud.set_selected_quick_slot(&"vaper")
	_check(is_equal_approx(_slot(hud, &"vaper").get_shape_scale(), SELECTED_SCALE) and is_equal_approx(_slot(hud, &"phone").get_shape_scale(), 1.0), "reduce_motion grows at once")
	hud.free()


func _test_selection_before_ready() -> void:
	var hud: Control = HudScene.instantiate()
	hud.set_selected_quick_slot(&"speedmin")
	root.add_child(hud)
	await process_frame
	_check(is_equal_approx(_slot(hud, &"speedmin").get_shape_scale(), SELECTED_SCALE), "a selection set before ready is shown grown")
	hud.free()


func _test_no_overlap(ui_scale: float) -> void:
	for container_size: Vector2 in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var box := Control.new()
		box.size = container_size
		root.add_child(box)
		var hud: Control = HudScene.instantiate()
		hud.style = hud.style.duplicate()
		hud.style.reduce_motion = true
		box.add_child(hud)
		for slot_id: StringName in [&"papas", &"speedmin", &"human"]:
			hud.set_quick_slot_count(slot_id, 99)
		hud.set_ui_scale(ui_scale)
		var tag := "%dx%d @ %.2f: " % [container_size.x, container_size.y, ui_scale]
		for selected in SLOT_IDS:
			hud.set_selected_quick_slot(selected)
			await process_frame
			var content: Rect2 = hud.get_node("QuickAccess").get_content_rect()
			var rects: Array[Rect2] = []
			for slot_id in SLOT_IDS:
				var slot: Control = _slot(hud, slot_id)
				var parts: Array[Rect2] = [_grown_rect(slot.get_shape_node()), slot.get_node("Name").get_global_rect()]
				for badge: String in ["Number", "Count"]:
					if slot.get_node(badge).visible:
						parts.append((slot.get_node(badge) as Control).get_global_rect())
				for part in parts:
					_check(content.grow(4.0 * ui_scale).encloses(part), tag + "%s selected: %s stays in the quick access" % [selected, slot_id])
				_check(not parts[0].intersects(parts[1]), tag + "%s selected: %s figure and name do not overlap" % [selected, slot_id])
				rects.append(parts[0].merge(parts[1]))
			for i in rects.size():
				for j in range(i + 1, rects.size()):
					_check(not _grown_rect(_slot(hud, SLOT_IDS[i]).get_shape_node()).intersects(_grown_rect(_slot(hud, SLOT_IDS[j]).get_shape_node())), tag + "%s selected: figures %d and %d do not overlap" % [selected, i + 1, j + 1])
		box.free()


## Global rect of a control including its scale.
func _grown_rect(control: Control) -> Rect2:
	var xform: Transform2D = control.get_global_transform()
	return Rect2(xform.origin, control.size * xform.get_scale())


func _make_hud() -> Control:
	var hud: Control = HudScene.instantiate()
	hud.style = hud.style.duplicate()
	root.add_child(hud)
	await process_frame
	return hud


func _slot(hud: Control, slot_id: StringName) -> Control:
	return hud.get_node("QuickAccess").get_slot(slot_id)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
