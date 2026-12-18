extends SceneTree
## Headless test for the shaped quick access slots (redesign of the team, 12/12): the
## figure depends on the distance to the selected slot (circle, heptagon, hexagon,
## pentagon, rhombus) and morphs when it changes, the glass is tinted with the item's
## colour and turns very slowly (not with reduce_motion), the icon or model stays inside
## it, the name goes below it, the key (a keycap) and the units are badges on its edge,
## and the selected figure grows to 120 % from its center without moving the others or
## overlapping anything (docs/contracts/presentation_hud.md).
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_quick_shapes.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]
const K = QuickShape.Kind
const SELECTED_SCALE: float = 1.2

var _failures: int = 0


func _initialize() -> void:
	await _test_glass_center()
	await _test_shapes()
	await _test_shapes_by_distance()
	await _test_tint_and_spin()
	await _test_cached_geometry_and_redraws()
	await _test_single_surface_glass()
	await _test_layout_inside_slot()
	await _test_badges()
	await _test_growth()
	await _test_growth_tween_and_reduce_motion()
	await _test_selection_before_ready()
	await _test_idle_spin_does_not_redraw()
	for ui_scale: float in [0.6, 1.0, 1.25]:
		await _test_no_overlap(ui_scale)
	if _failures == 0:
		print("PASS test_hud_quick_shapes")
	quit(1 if _failures > 0 else 0)


func _test_glass_center() -> void:
	var shape := QuickShape.new()
	shape.reduce_motion = true
	shape.size = Vector2(88, 88)
	root.add_child.call_deferred(shape)
	await process_frame
	var glass := shape.get_node("Glass") as Node2D
	_check(glass.position.is_equal_approx(shape.get_content_rect().get_center()),
		"the glass is centered when the slot was sized before entering the tree")
	shape.spin_angle = PI / 3.0
	shape.size *= 1.2
	_check(glass.position.is_equal_approx(shape.get_content_rect().get_center()),
		"the glass stays centered after rotating and resizing")
	shape.free()


func _test_shapes() -> void:
	var hud: Control = await _make_hud()
	hud.style.reduce_motion = true
	for selected in [&"phone", &"speedmin"]:
		hud.set_selected_quick_slot(selected)
		for slot_id in SLOT_IDS:
			_check_figure(hud, slot_id)
	hud.free()


func _check_figure(hud: Control, slot_id: StringName) -> void:
	var shape: Control = _slot(hud, slot_id).get_shape_node()
	var outline: PackedVector2Array = shape.get_outline()
	_check(outline.size() >= 12, "%s: the figure has a smooth outline (%d points)" % [slot_id, outline.size()])
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	_check(Rect2(Vector2.ZERO, shape.size).encloses(bounds), "%s: the outline stays inside its control" % slot_id)
	_check(maxf(bounds.size.x, bounds.size.y) > shape.size.x * 0.85 and minf(bounds.size.x, bounds.size.y) > shape.size.x * 0.7, "%s: the figure fills its box (%s)" % [slot_id, bounds.size])
	var content: Rect2 = shape.get_content_rect()
	_check(Geometry2D.is_point_in_polygon(content.get_center(), outline), "%s: the icon center is inside the figure" % slot_id)
	var inner := content.grow(-content.size.x * 0.2)
	var inside := true
	for corner: Vector2 in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
		inside = inside and Geometry2D.is_point_in_polygon(corner, outline)
	_check(inside, "%s: the icon area lies inside the figure" % slot_id)


func _kinds(hud: Control) -> Array[int]:
	var kinds: Array[int] = []
	for slot_id in SLOT_IDS:
		kinds.append(_slot(hud, slot_id).get_shape_kind())
	return kinds


func _test_shapes_by_distance() -> void:
	var hud: Control = await _make_hud()
	_check(_kinds(hud) == [K.HEXAGON, K.HEXAGON, K.HEXAGON, K.HEXAGON], "no selection: every figure is the neutral hexagon (%s)" % [_kinds(hud)])
	var expected: Dictionary = {
		&"phone": [K.CIRCLE, K.HEPTAGON, K.HEXAGON, K.PENTAGON],
		&"vaper": [K.HEPTAGON, K.CIRCLE, K.HEPTAGON, K.HEXAGON],
		&"papas": [K.HEXAGON, K.HEPTAGON, K.CIRCLE, K.HEPTAGON],
		&"speedmin": [K.PENTAGON, K.HEXAGON, K.HEPTAGON, K.CIRCLE],
	}
	for selected: StringName in expected:
		hud.set_selected_quick_slot(selected)
		_check(_kinds(hud) == expected[selected], "%s selected: figures by distance %s (got %s)" % [selected, expected[selected], _kinds(hud)])
	var shape: Control = _slot(hud, &"phone").get_shape_node()
	hud.set_selected_quick_slot(&"phone")
	await create_timer(0.5).timeout
	var circle: PackedVector2Array = shape.get_outline()
	hud.set_selected_quick_slot(&"speedmin")
	await process_frame
	await process_frame
	_check(shape.get_morph() > 0.0 and shape.get_morph() < 1.0, "the figure morphs into its new type (%.2f)" % shape.get_morph())
	await create_timer(0.5).timeout
	_check(shape.get_morph() == 1.0 and _slot(hud, &"phone").get_shape_kind() == K.PENTAGON, "the morph ends on the pentagon")
	var radius_spread: float = 0.0
	var center: Vector2 = shape.size * 0.5
	var pentagon: PackedVector2Array = shape.get_outline()
	for i in pentagon.size():
		radius_spread = maxf(radius_spread, absf(pentagon[i].distance_to(center) - circle[i].distance_to(center)))
	_check(radius_spread > shape.size.x * 0.05, "the pentagon is not the circle (spread %.1f px)" % radius_spread)
	hud.style.reduce_motion = true
	hud.set_selected_quick_slot(&"papas")
	_check(shape.get_morph() == 1.0 and _slot(hud, &"phone").get_shape_kind() == K.HEXAGON, "reduce_motion changes the figure at once")
	hud.free()


func _test_tint_and_spin() -> void:
	var hud: Control = await _make_hud()
	var papas: Control = _slot(hud, &"papas")
	var tint: Color = papas.get_tint()
	_check(tint.is_equal_approx(QuickShape.NEUTRAL), "a slot without a 3D model stays neutral glass (%s)" % tint)
	_check(papas.get_fill_color().a <= 0.35, "the glass is see-through (fill alpha %.2f)" % papas.get_fill_color().a)
	var mesh := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.1, 0.8, 0.2)
	mesh.material = material
	hud.set_slot_preview(&"papas", mesh)
	var model_tint: Color = papas.get_tint()
	_check(model_tint.g > model_tint.r and model_tint.g > model_tint.b, "a model tints the glass with its main material (%s)" % model_tint)
	hud.set_quick_slot_color(&"papas", Color(0.9, 0.2, 0.9))
	_check(hud.get_quick_slot_color(&"papas").is_equal_approx(Color(0.9, 0.2, 0.9)), "set_quick_slot_color forces the tint")
	hud.set_quick_slot_color(&"papas", Color(0, 0, 0, 0))
	_check(papas.get_tint().is_equal_approx(model_tint), "a transparent colour goes back to the automatic tint")
	var shape: Control = papas.get_shape_node()
	var vaper_shape: Control = _slot(hud, &"vaper").get_shape_node()
	var before: float = shape.spin_angle
	var vaper_before: float = vaper_shape.spin_angle
	await create_timer(0.5).timeout
	var turned: float = angle_difference(before, shape.spin_angle)
	_check(turned != 0.0 and absf(turned) < TAU * 0.5 / 50.0, "the figure turns extremely slowly (%.4f rad in 0.5 s)" % turned)
	_check(signf(angle_difference(vaper_before, vaper_shape.spin_angle)) == -signf(turned), "neighbouring figures turn in opposite directions")
	hud.style = hud.style.duplicate()
	hud.style.reduce_motion = true
	before = shape.spin_angle
	await create_timer(0.3).timeout
	_check(shape.spin_angle == before, "reduce_motion stops the turn")
	hud.free()


## T-202 (P01-007): the idle spin turns the drawn glass instead of redrawing it, so a
## settled figure costs no tessellation per frame.
func _test_idle_spin_does_not_redraw() -> void:
	var hud: Control = await _make_hud()
	hud.style.reduce_motion = false
	hud.set_selected_quick_slot(&"vaper")
	await create_timer(0.6).timeout  # let the grow tween and the morph settle
	var counter: Array[int] = [0]
	var angles: Array[float] = []
	for slot_id in SLOT_IDS:
		var shape: Control = _slot(hud, slot_id).get_shape_node()
		angles.append(shape.spin_angle)
		for node: CanvasItem in [shape] + shape.find_children("*", "CanvasItem", true, false):
			if node is TextureRect:
				continue  # the model preview is content, not glass
			node.draw.connect(func() -> void: counter[0] += 1)
	for _i in 30:
		await process_frame
	_check(counter[0] == 0, "idle quick access figures redraw nothing over 30 frames (%d draws)" % counter[0])
	for i in SLOT_IDS.size():
		var shape: Control = _slot(hud, SLOT_IDS[i]).get_shape_node()
		_check(shape.spin_angle != angles[i], "%s: the figure still turns" % SLOT_IDS[i])
		var glass: Node2D = shape.get_node_or_null("Glass")
		_check(glass != null and is_equal_approx(glass.rotation, shape.spin_angle), "%s: the drawn glass turns with spin_angle" % SLOT_IDS[i])
		var preview: Control = shape.get_node("Preview")
		_check(is_zero_approx(preview.rotation) and is_zero_approx(shape.rotation), "%s: the content never turns" % SLOT_IDS[i])
	hud.free()


## T-203 (P01-009): settled quick-access and balance figures draw from cached meshes
## without rebuilding AA polylines or running Geometry2D per frame, and skip unnecessary
## redraws on a spinning figure, the selected circle, and in reduce_motion.
func _test_cached_geometry_and_redraws() -> void:
	var hud: Control = await _make_hud()
	hud.set_balance(-80)
	hud.set_selected_quick_slot(&"phone")
	# Wait for morph + selection growth tweens to settle.
	await create_timer(0.45).timeout
	await process_frame
	await process_frame
	var selected_shape: Control = _slot(hud, &"phone").get_shape_node()
	var spinning_shape: Control = _slot(hud, &"papas").get_shape_node()
	var balance_shape: Control = hud.get_node("BalancePill/Row/Shape")
	var builds_selected_before: int = selected_shape.get_geometry_build_count()
	var builds_spinning_before: int = spinning_shape.get_geometry_build_count()
	var builds_balance_before: int = balance_shape.get_geometry_build_count()
	var redraws_selected_before: int = selected_shape.get_redraw_count()
	var redraws_spinning_before: int = spinning_shape.get_redraw_count()
	for i in 20:
		await process_frame
	_check(selected_shape.get_polyline_draw_count() == 0 and spinning_shape.get_polyline_draw_count() == 0 and balance_shape.get_polyline_draw_count() == 0,
		"settled quick-access and balance shapes emit 0 draw_polyline calls")
	_check(selected_shape.get_geometry_build_count() == builds_selected_before,
		"settled selected circle does 0 geometry rebuilds across 20 frames")
	_check(spinning_shape.get_geometry_build_count() == builds_spinning_before,
		"settled spinning quick slot does 0 geometry rebuilds across 20 frames")
	_check(balance_shape.get_geometry_build_count() == builds_balance_before,
		"settled balance hexagon does 0 geometry rebuilds across 20 frames")
	_check(selected_shape.get_redraw_count() == redraws_selected_before,
		"settled selected circle performs 0 spin redraws (got %d)" % (selected_shape.get_redraw_count() - redraws_selected_before))
	_check(spinning_shape.get_redraw_count() == redraws_spinning_before,
		"spinning hexagon turns by transform without redraws (got %d)" % (spinning_shape.get_redraw_count() - redraws_spinning_before))
	hud.style.reduce_motion = true
	await process_frame
	await process_frame
	var rm_spinning_before: int = spinning_shape.get_redraw_count()
	var rm_balance_before: int = balance_shape.get_redraw_count()
	for i in 12:
		await process_frame
	_check(spinning_shape.get_redraw_count() == rm_spinning_before and balance_shape.get_redraw_count() == rm_balance_before,
		"reduce_motion performs 0 redraws across 12 frames")
	hud.free()


func _test_single_surface_glass() -> void:
	var hud: Control = await _make_hud()
	hud.set_selected_quick_slot(&"phone")
	await create_timer(0.45).timeout
	for slot_id in SLOT_IDS:
		var shape: Control = _slot(hud, slot_id).get_shape_node()
		_check(shape.get_glass_surface_count() == 1,
			"%s: settled glass layers share one mesh surface (got %d)" % [slot_id, shape.get_glass_surface_count()])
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
		_check(not shape.has_node("Icon") and shape.is_ancestor_of(shape.get_node("Preview")), "%s: the model stays inside the figure and no 2D icon node exists" % slot_id)
		var number: Control = slot.get_node("Number")
		_check(number.visible and number.glyph == slot.get_number_text() and number.glyph == str(SLOT_IDS.find(slot_id) + 1), "%s: the key keycap is shown" % slot_id)
		var resting: Vector2 = shape.position + shape.size * 0.5 + Vector2(-1, -1).normalized() * shape.size.x * 0.5 * 0.86
		var edge: Vector2 = slot.get_global_transform() * resting
		_check(number.get_global_rect().grow(0.5).has_point(edge), "%s: the key keycap sits on the resting edge of the figure" % slot_id)
		var count: Label = slot.get_node("Count")
		var consumable: bool = slot_id in [&"papas", &"speedmin"]
		_check(count.visible == consumable, "%s: the units badge only for consumables" % slot_id)
		for label: Control in [number, count, name_label]:
			_check(label.size.x + 0.5 >= label.get_minimum_size().x and label.size.y + 0.5 >= label.get_minimum_size().y, "%s: '%s' is not cut" % [slot_id, label.name])
		_check(Rect2(Vector2.ZERO, slot.size).encloses(Rect2(name_label.position, name_label.size)), "%s: the name fits in the cell" % slot_id)
	hud.free()


func _test_badges() -> void:
	var hud: Control = await _make_hud()
	hud.style.reduce_motion = true
	for slot_id in SLOT_IDS:
		hud.set_quick_slot_count(slot_id, 3)
	for selected in SLOT_IDS:
		hud.set_selected_quick_slot(selected)
		await process_frame
		for slot_id in SLOT_IDS:
			var slot: Control = _slot(hud, slot_id)
			var shape: Control = slot.get_shape_node()
			var number: Control = slot.get_node("Number")
			var center: Vector2 = shape.position + shape.size * 0.5
			var key_edge: Vector2 = slot.get_global_transform() * (center + Vector2(-1, -1).normalized() * shape.size.x * 0.5 * 0.86)
			_check(number.get_global_rect().grow(0.5).has_point(key_edge), "%s selected: %s key badge stays on the resting edge" % [selected, slot_id])
			var count: Label = slot.get_node("Count")
			if count.visible:
				var count_edge: Vector2 = slot.get_global_transform() * (center + Vector2(1, 1).normalized() * shape.size.x * 0.5 * 0.86)
				_check(count.get_global_rect().grow(0.5).has_point(count_edge), "%s selected: %s units badge stays on the resting edge" % [selected, slot_id])
			var box: StyleBoxFlat = count.get_theme_stylebox(&"normal") as StyleBoxFlat
			_check(box != null and box.corner_detail == 1 and box.corner_radius_top_left <= 8 and box.corner_radius_top_left >= 4,
				"%s: the units badge has straight cut corners (detail %d, radius %d)" % [slot_id, box.corner_detail, box.corner_radius_top_left])
	var number_rows: Array[float] = []
	var count_rows: Array[float] = []
	for slot_id in SLOT_IDS:
		var slot: Control = _slot(hud, slot_id)
		number_rows.append(slot.get_node("Number").get_global_rect().position.y)
		var count: Control = slot.get_node("Count")
		if count.visible:
			count_rows.append(count.get_global_rect().position.y)
	_check(_spread(number_rows) < 0.5, "the key badges share one row across slots (%s)" % [number_rows])
	_check(_spread(count_rows) < 0.5, "the units badges share one row across slots (%s)" % [count_rows])
	hud.free()


func _spread(values: Array[float]) -> float:
	var low: float = values[0]
	var high: float = values[0]
	for value in values:
		low = minf(low, value)
		high = maxf(high, value)
	return high - low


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
		for slot_id: StringName in [&"papas", &"speedmin"]:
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
