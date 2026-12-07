extends SceneTree
## Design guide (#178): every help of the playground stays inside the screen with its
## margin (steps 3, 4 and 8 were cut on the left), never covers the laptop it points at,
## draws above the side panel, and the quick access is drawn once.
## Run: godot --headless --path . -s res://game/presentation/tutorial/tests/test_tutorial_on_screen.gd

const PlaygroundScene: PackedScene = preload("res://game/presentation/tutorial/tutorial_playground.tscn")
const TextsStub = preload("res://game/presentation/tutorial/stubs/tutorial_texts_stub.gd")
const SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]
const LAPTOP_STEPS: Array[StringName] = [&"step_03_contract_laptop", &"step_04_complete_deliver", &"step_08_startup_hiring"]

var _failures: int = 0


func _initialize() -> void:
	for frame_size in SIZES:
		for ui_scale in [1.0, 1.25]:
			await _check(frame_size, ui_scale)
	if _failures == 0:
		print("PASS test_tutorial_on_screen")
	quit(1 if _failures > 0 else 0)


func _check(frame_size: Vector2, ui_scale: float) -> void:
	var frame := Control.new()
	frame.size = frame_size
	root.add_child(frame)
	var pg: Control = PlaygroundScene.instantiate()
	frame.add_child(pg)
	pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	var help: Control = pg.get_node("TutorialHelp")
	help.appear_duration = 0.0
	help.set_ui_scale(ui_scale)
	_expect(pg.get_child(pg.get_child_count() - 1) == help, "help is drawn above the side panel")
	var quick := 0
	for node in pg.find_children("QuickAccess*", "", true, false):
		if node is Control and (node as Control).is_visible_in_tree():
			quick += 1
	_expect(quick == 1, "quick access drawn once (found %d)" % quick)
	var margin: float = help.screen_margin
	var screen := Rect2(Vector2.ZERO, frame_size).grow(-margin + 0.5)
	for entry: Dictionary in TextsStub.entries():
		var id: StringName = entry.id
		help.hide_help()
		pg.preview_help(id)
		for i in 3:
			await process_frame
		if help.get_current_help() != id:
			continue
		var card: Rect2 = help.get_card_rect()
		var tag := "%s at %s x%.2f" % [id, frame_size, ui_scale]
		_expect(screen.encloses(card), "%s: card %s inside the screen margin" % [tag, card])
		if id in LAPTOP_STEPS:
			for target in help.get_target_rects():
				_expect(not card.intersects(target), "%s: card does not cover the laptop" % tag)
	frame.queue_free()
	await process_frame


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)
