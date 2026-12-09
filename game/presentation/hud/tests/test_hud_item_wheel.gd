extends SceneTree
## Headless test for the item wheel (user, 7/12; ribbon redesign): the options are the
## adjacent segments of one glass band, the pointed one is lit and named in the middle,
## and the wheel reports the pointed id.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_hud_item_wheel.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const OPTIONS: Array = [
	{"id": &"mint", "label": "Vaper menta", "model": null},
	{"id": &"berry", "label": "Vaper fresa", "model": null},
	{"id": &"grape", "label": "Vaper uva", "model": null},
	{"id": &"phone", "label": "Celular", "model": null},
]

var _failures: int = 0


func _initialize() -> void:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var hud: Control = HudScene.instantiate()
	holder.add_child(hud)
	await process_frame
	var slot: StringName = hud.get_quick_slot_ids()[0]
	hud.open_item_wheel(slot, OPTIONS, &"berry")
	var wheel: Control = hud.get_node("ItemWheel")
	_check(hud.is_item_wheel_open() and wheel.get_option_count() == 4, "the wheel opens with one segment per option")
	_check(hud.get_item_wheel_hovered() == &"berry", "the current option starts pointed")
	hud.point_item_wheel(Vector2(0.1, 0.0))
	_check(hud.get_item_wheel_hovered() == &"berry", "a push inside the dead zone keeps the option")
	# Segment 0 is up, then clockwise: right is the second, down the third.
	hud.point_item_wheel(Vector2(0.0, 0.9))
	_check(hud.get_item_wheel_hovered() == &"grape", "pointing down picks the bottom segment")
	hud.point_item_wheel(Vector2(-0.9, 0.05))
	_check(hud.get_item_wheel_hovered() == &"phone", "pointing left picks the left segment")
	for i in 30:
		await process_frame
	_check(wheel.get_segment_hot(3) > 0.8 and wheel.get_segment_hot(1) < 0.2, "the pointed segment lights up and the previous one fades")
	var caption_found: bool = false
	for label: Label in wheel.find_children("*", "Label", false, false):
		if label.text == "Celular":
			caption_found = true
	_check(caption_found, "the middle names the pointed option")
	for cell: Node in wheel.get_children():
		if cell.has_method(&"get_shape_node"):
			_check(is_zero_approx(cell.get_shape_node().self_modulate.a), "the cells hide their own figure: the band is the only shape")
			var content: Vector2 = cell.get_shape_node().get_content_rect().size
			var icon: Control = cell.get_shape_node().get_node("Icon")
			_check(is_equal_approx(icon.size.x, content.x * 1.2) and is_equal_approx(icon.size.y, content.y * 1.2),
				"the wheel shows its content 1.2x bigger than the quick bar (%s vs %s)" % [icon.size, content])
			break
	wheel.reduce_motion = true
	hud.point_item_wheel(Vector2(0.9, 0.0))
	await process_frame
	_check(is_equal_approx(wheel.get_segment_hot(1), 1.0) and is_zero_approx(wheel.get_segment_hot(3)), "with reduce_motion the pointed segment lights at once")
	_check(hud.close_item_wheel() == &"berry" and not hud.is_item_wheel_open(), "closing returns the pointed id")
	holder.free()
	if _failures == 0:
		print("PASS test_hud_item_wheel")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
