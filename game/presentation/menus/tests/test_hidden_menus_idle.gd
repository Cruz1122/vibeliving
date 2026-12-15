extends SceneTree
## Hidden menus must not render or process (T-212; A14-001, P01-017, A18-009, A18-011).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_hidden_menus_idle.gd

const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const INVENTORY_PATH := "res://game/presentation/inventory/inventory.tscn"
const OFFICE_ACTIONS := "res://game/presentation/office/scripts/office_actions.gd"
const MENU_SCRIPTS := "res://game/presentation/menus/scripts/"
const INVENTORY_SCRIPTS := "res://game/presentation/inventory/scripts/"
## Nodes whose _process must follow their visibility in the tree.
const FOLLOWS_VISIBILITY: Array[String] = [
	MENU_SCRIPTS + "title_logo.gd",
	MENU_SCRIPTS + "title_icon.gd",
	MENU_SCRIPTS + "toggle_figure.gd",
	MENU_SCRIPTS + "menu_ring.gd",
]

var _failures: int = 0


func _initialize() -> void:
	await _test_title()
	await _test_pause()
	await _test_inventory()
	await _test_office_dialog()
	if _failures == 0:
		print("test_hidden_menus_idle: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_title() -> void:
	var title: Control = (load(TITLE_PATH) as PackedScene).instantiate()
	root.add_child(title)
	await process_frame
	await process_frame
	var viewport: SubViewport = title.get_node("Scene3D/Viewport")
	var room: Node = title.get_node("%TitleRoom")
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "shown title renders its room")
	_check(room.process_mode != Node.PROCESS_MODE_DISABLED, "shown title processes its room")
	_check(title.is_processing(), "shown title processes its own animation")
	title.get_node("OptionsMenu").show()  # Brings the toggle figures into view.
	var tracked: Array[Node] = _tracked_nodes(title)
	_check(tracked.size() >= 10, "the title tree has logo, tiles and toggle figures to watch (%d)" % tracked.size())
	_check_follow_visibility(tracked, "shown title")
	title.hide()
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "hidden title stops rendering its room")
	_check(room.process_mode == Node.PROCESS_MODE_DISABLED, "hidden title stops processing its room")
	_check(not title.is_processing(), "hidden title stops its own animation")
	for node in tracked:
		_check(not node.is_processing(), "hidden title: %s %s is idle" % [node.get_script().resource_path.get_file(), node.name])
	for slider in _nodes_with_script(title, MENU_SCRIPTS + "shaped_slider.gd"):
		slider.set_process(true)  # A running hover fade must stop with the menu.
		slider.hide()
		slider.show()
		title.hide()
		_check(not slider.is_processing(), "hidden title: slider %s is idle" % slider.name)
	title.reset_title()  # The way the game shows the title again.
	await process_frame
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "reset_title restores the room rendering")
	_check(room.process_mode != Node.PROCESS_MODE_DISABLED, "reset_title restores the room processing")
	_check(title.is_processing(), "reset_title restores the title animation")
	_check_follow_visibility(_tracked_nodes(title), "reset title")
	title.set_background_mode(&"live_game")
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the live game background keeps the room off")
	title.set_background_mode(&"builtin_room")
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "the built-in room renders again when selected")
	title.free()


func _test_pause() -> void:
	var pause: Control = (load(PAUSE_PATH) as PackedScene).instantiate()
	root.add_child(pause)
	pause.show()
	await process_frame
	var rings: Array[Node] = _nodes_with_script(pause, MENU_SCRIPTS + "menu_ring.gd")
	_check(not rings.is_empty(), "the pause menu has a ring")
	_check_follow_visibility(rings, "shown pause menu")
	pause.hide()
	for ring in rings:
		_check(not ring.is_processing(), "hidden pause menu: ring %s is idle" % ring.name)
	pause.show()
	_check_follow_visibility(rings, "re-shown pause menu")
	pause.free()


func _test_inventory() -> void:
	var inventory: Control = (load(INVENTORY_PATH) as PackedScene).instantiate()
	root.add_child(inventory)
	inventory.hide()
	await process_frame
	var tracked: Array[Node] = []
	for file in ["inventory_shape_ring.gd", "item_preview.gd", "inventory.gd"]:
		tracked.append_array(_nodes_with_script(inventory, INVENTORY_SCRIPTS + file))
	tracked.append(inventory)
	_check(tracked.size() >= 3, "the inventory has rings and previews to watch (%d)" % tracked.size())
	for node in tracked:
		_check(not node.is_processing(), "hidden inventory: %s %s is idle" % [node.get_script().resource_path.get_file(), node.name])
	inventory.show()
	_check(inventory.is_processing(), "shown inventory follows its tip again")
	for preview in _nodes_with_script(inventory, INVENTORY_SCRIPTS + "item_preview.gd"):
		# T-213: only a visible preview that spins, has a model and may move asks for frames.
		var expected: bool = preview.is_visible_in_tree() and preview.spinning and preview.has_model() and not preview.reduce_motion
		_check(preview.is_processing() == expected, "shown inventory: preview %s processes only while it can turn (%s)" % [preview.name, expected])
	var big: Node = inventory.get_detail_preview()
	big.set_model(BoxMesh.new())
	_check(big.is_processing(), "shown inventory: the details preview turns once it has a model")
	big.set_model(null)
	_check(not big.is_processing(), "shown inventory: the details preview idles again without a model")
	inventory.free()


func _test_office_dialog() -> void:
	var dialog: Control = (load(OFFICE_ACTIONS) as GDScript).new()
	root.add_child(dialog)
	await process_frame
	var tools: Array[Dictionary] = [{"tier": 1, "name": "Vibex", "price": 50, "available": true, "selected": false, "renewal_day": 4}]
	dialog.show_computer("Puesto 1", tools, "", 23)
	await process_frame
	var tracked: Array[Node] = _tracked_nodes(dialog)
	_check(tracked.size() >= 2, "the computer dialog builds an animated logo and tiles (%d)" % tracked.size())
	_check_follow_visibility(tracked, "open computer dialog")
	dialog.close_dialog()
	for node in tracked:
		_check(not node.is_processing(), "closed computer dialog: %s %s is idle" % [node.get_script().resource_path.get_file(), node.name])
	dialog.free()


func _check_follow_visibility(nodes: Array[Node], label: String) -> void:
	for node in nodes:
		var expected: bool = node.is_visible_in_tree()
		_check(node.is_processing() == expected, "%s: %s %s processes only while visible (visible=%s)" % [label, node.get_script().resource_path.get_file(), node.name, expected])


func _tracked_nodes(from: Node) -> Array[Node]:
	var out: Array[Node] = []
	for path in FOLLOWS_VISIBILITY:
		out.append_array(_nodes_with_script(from, path))
	return out


func _nodes_with_script(from: Node, script_path: String) -> Array[Node]:
	var out: Array[Node] = []
	for node in from.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path == script_path:
			out.append(node)
	return out


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
