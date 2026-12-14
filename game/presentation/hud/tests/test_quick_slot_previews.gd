extends SceneTree
## Quick-slot 3D previews render on change, not every frame (T-213; A12-003).
## Only the selected slot keeps turning, in steps of at most 12 Hz.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_quick_slot_previews.gd

const HudScene: PackedScene = preload("res://game/presentation/hud/hud.tscn")
const SLOT_IDS: Array[StringName] = [&"phone", &"vaper", &"papas", &"speedmin"]
const RENDER_MODES: Array[int] = [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED]

var _failures: int = 0


func _initialize() -> void:
	await _test_unselected_previews_render_once()
	await _test_selected_preview_turns_at_most_12_hz()
	await _test_reduce_motion_and_selection_change()
	await _test_only_the_selected_slot_processes()
	if _failures == 0:
		print("PASS test_quick_slot_previews")
	quit(1 if _failures > 0 else 0)


func _test_unselected_previews_render_once() -> void:
	var hud: Control = await _make_hud()
	for slot_id in SLOT_IDS:
		hud.set_slot_preview(slot_id, BoxMesh.new())
	hud.set_selected_quick_slot(&"phone")
	for i in 5:
		await process_frame
	for slot_id in SLOT_IDS:
		var viewport: SubViewport = _slot(hud, slot_id).get_node("PreviewViewport")
		_check(viewport.render_target_update_mode in RENDER_MODES, "%s: the preview is drawn once, not every frame (mode %d)" % [slot_id, viewport.render_target_update_mode])
	hud.free()


func _test_selected_preview_turns_at_most_12_hz() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"phone", BoxMesh.new())
	hud.set_selected_quick_slot(&"phone")
	await process_frame
	var slot: Node = _slot(hud, &"phone")
	slot.set_process(false)  # The test drives the frames.
	var viewport: SubViewport = slot.get_node("PreviewViewport")
	var steps: int = 0
	var last: float = slot.get_preview_spin()
	for frame in 60:  # One second at 60 fps.
		slot._process(1.0 / 60.0)
		var now: float = slot.get_preview_spin()
		if not is_equal_approx(now, last):
			steps += 1
			_check(viewport.render_target_update_mode == SubViewport.UPDATE_ONCE, "each turn step asks for one render")
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		last = now
	_check(steps >= 8 and steps <= 12, "the selected preview turns in at most 12 steps per second (%d)" % steps)
	_check(slot.get_preview_spin() > 0.0, "the selected preview did turn")
	hud.free()


func _test_reduce_motion_and_selection_change() -> void:
	var hud: Control = await _make_hud()
	hud.set_slot_preview(&"phone", BoxMesh.new())
	hud.set_slot_preview(&"vaper", BoxMesh.new())
	hud.set_selected_quick_slot(&"phone")
	await process_frame
	var phone: Node = _slot(hud, &"phone")
	var vaper: Node = _slot(hud, &"vaper")
	phone.set_process(false)
	vaper.set_process(false)
	hud.style.reduce_motion = true
	for frame in 30:
		phone._process(1.0 / 30.0)
	_check(is_zero_approx(phone.get_preview_spin()), "reduce_motion keeps even the selected preview still")
	hud.style.reduce_motion = false
	for frame in 30:
		phone._process(1.0 / 30.0)
		vaper._process(1.0 / 30.0)
	_check(phone.get_preview_spin() > 0.0 and is_zero_approx(vaper.get_preview_spin()), "only the selected slot turns")
	hud.set_selected_quick_slot(&"vaper")
	var phone_spin: float = phone.get_preview_spin()
	for frame in 30:
		phone._process(1.0 / 30.0)
		vaper._process(1.0 / 30.0)
	_check(is_equal_approx(phone.get_preview_spin(), phone_spin) and vaper.get_preview_spin() > 0.0, "the turn follows the selection")
	hud.free()


## Nothing animates in an unselected, empty or hidden slot, so it asks for no frames.
func _test_only_the_selected_slot_processes() -> void:
	var hud: Control = await _make_hud()
	for slot_id in SLOT_IDS:
		hud.set_slot_preview(slot_id, BoxMesh.new())
	hud.set_selected_quick_slot(&"phone")
	await process_frame
	_check(_slot(hud, &"phone").is_processing(), "the selected slot with a model runs _process")
	for slot_id in [&"vaper", &"papas", &"speedmin"]:
		_check(not _slot(hud, slot_id).is_processing(), "%s: an unselected slot does not run _process" % slot_id)
	hud.set_selected_quick_slot(&"vaper")
	_check(not _slot(hud, &"phone").is_processing() and _slot(hud, &"vaper").is_processing(), "_process follows the selection")
	_slot(hud, &"vaper").visible = false
	_check(not _slot(hud, &"vaper").is_processing(), "a hidden selected slot stops its _process")
	_slot(hud, &"vaper").visible = true
	_check(_slot(hud, &"vaper").is_processing(), "showing it again resumes the _process")
	hud.set_slot_preview(&"vaper", null)
	_check(not _slot(hud, &"vaper").is_processing(), "a selected slot without a model runs no _process")
	hud.set_slot_preview(&"vaper", BoxMesh.new())
	_check(_slot(hud, &"vaper").is_processing(), "giving it a model again resumes the _process")
	# The slot's own _process is off, but a live reduce_motion toggle still reaches the glass.
	var papas_shape: Control = _slot(hud, &"papas").get_shape_node()
	hud.style.reduce_motion = true
	await process_frame
	_check(not _slot(hud, &"papas").is_processing() and papas_shape.reduce_motion, "reduce_motion reaches an idle slot's figure live")
	hud.free()


func _make_hud() -> Control:
	var hud: Control = HudScene.instantiate()
	hud.style = hud.style.duplicate()
	root.add_child(hud)
	await process_frame
	return hud


func _slot(hud: Control, slot_id: StringName) -> Node:
	return hud.get_node("QuickAccess").get_slot(slot_id)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
