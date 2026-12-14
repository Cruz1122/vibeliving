extends SceneTree
## Headless tests for TV catalog SubViewport rendering and reduce-motion redraws (T-201).
##
## Proves:
## - KeyArt and KeyArtSoft SubViewports stop updating after the initial paint (never UPDATE_ALWAYS).
## - Hidden catalogs (directly, via hidden parent, or inside hidden WasteStationScreen) never render
##   any SubViewport while hidden, then paint once and stop when shown.
## - With reduce_motion enabled and stable focus, _draw() stays flat across idle frames and only
##   redraws on focus, pointer, resize, or preference changes (A10-002).
##
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_tv_catalog_render.gd

const CatalogScript := preload("res://game/presentation/hud/arcade/tv_catalog.gd")
const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	await _test_visible_catalog_stops_soft_viewports()
	await _test_hidden_catalog_disables_all_viewports()
	await _test_waste_station_hidden_catalog_disables_viewports()
	await _test_reduce_motion_flat_idle_and_targeted_redraws()
	await create_timer(0.05).timeout
	if _failures == 0:
		print("PASS test_tv_catalog_render (%d checks)" % _checks)
	else:
		printerr("FAIL test_tv_catalog_render (%d failures of %d checks)" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _test_visible_catalog_stops_soft_viewports() -> void:
	var catalog: Control = CatalogScript.new()
	catalog.size = Vector2(1280, 720)
	root.add_child(catalog)
	await _wait_frames(3)
	var ports := _catalog_viewports(catalog)
	var soft_count := 0
	var key_count := 0
	for port: SubViewport in ports:
		if port.name.begins_with("KeyArtSoft"):
			soft_count += 1
			_check(port.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
				"%s is not UPDATE_ALWAYS after build + 3 frames (mode=%d)" % [port.name, port.render_target_update_mode])
		elif port.name.begins_with("KeyArt"):
			key_count += 1
			_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"%s stops updating after source pass (mode=%d)" % [port.name, port.render_target_update_mode])
	await _wait_frames(1)
	for port: SubViewport in ports:
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"%s stops updating once blur pass finishes (mode=%d)" % [port.name, port.render_target_update_mode])
	_check(key_count == CatalogScript.TITLES.size(), "all %d KeyArt viewports exist (%d)" % [CatalogScript.TITLES.size(), key_count])
	_check(soft_count == CatalogScript.TITLES.size(), "all %d KeyArtSoft viewports exist (%d)" % [CatalogScript.TITLES.size(), soft_count])
	await _wait_frames(5)
	for port: SubViewport in ports:
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"%s remains disabled across idle frames (mode=%d)" % [port.name, port.render_target_update_mode])
	# Invalidating key art re-renders source then blur once and returns to UPDATE_DISABLED.
	catalog.refresh_key_art()
	await _wait_frames(4)
	for port: SubViewport in ports:
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"%s returns to UPDATE_DISABLED after refresh_key_art (mode=%d)" % [port.name, port.render_target_update_mode])
	catalog.queue_free()
	await process_frame


func _test_hidden_catalog_disables_all_viewports() -> void:
	var wrapper := Control.new()
	wrapper.size = Vector2(1280, 720)
	wrapper.visible = false
	root.add_child(wrapper)
	var catalog: Control = CatalogScript.new()
	catalog.size = Vector2(1280, 720)
	wrapper.add_child(catalog)
	var ports := _catalog_viewports(catalog)
	_check(ports.size() == CatalogScript.TITLES.size() * 2,
		"hidden catalog still creates %d viewports (%d)" % [CatalogScript.TITLES.size() * 2, ports.size()])
	for port: SubViewport in ports:
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"hidden catalog %s starts UPDATE_DISABLED (mode=%d)" % [port.name, port.render_target_update_mode])
	await _wait_frames(3)
	for port: SubViewport in ports:
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"hidden catalog %s stays UPDATE_DISABLED after 3 frames (mode=%d)" % [port.name, port.render_target_update_mode])
	# Showing the catalog triggers the one-time paint and returns every port to UPDATE_DISABLED.
	wrapper.visible = true
	await _wait_frames(3)
	for port: SubViewport in ports:
		_check(port.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
			"shown catalog %s is not UPDATE_ALWAYS after 3 frames (mode=%d)" % [port.name, port.render_target_update_mode])
		_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"shown catalog %s finishes painting and disables (mode=%d)" % [port.name, port.render_target_update_mode])
	wrapper.queue_free()
	await process_frame


func _test_waste_station_hidden_catalog_disables_viewports() -> void:
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	root.add_child(screen)
	screen.enable_tv_catalog()
	screen.visible = false
	await _wait_frames(3)
	var catalog: Control = screen._tv_catalog
	_check(is_instance_valid(catalog), "waste station created TVCatalog")
	if is_instance_valid(catalog):
		for port: SubViewport in _catalog_viewports(catalog):
			_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"hidden waste station %s is UPDATE_DISABLED (mode=%d)" % [port.name, port.render_target_update_mode])
		# Live reduce_motion preference change on WasteStationScreen propagates to TVCatalog.
		screen.reduce_motion = true
		_check(catalog.reduce_motion, "WasteStationScreen.reduce_motion propagates to TVCatalog")
		# Open screen, paint once, then leave catalog to a cartridge menu.
		screen.visible = true
		await _wait_frames(3)
		for port: SubViewport in _catalog_viewports(catalog):
			_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"visible waste station %s settles to UPDATE_DISABLED (mode=%d)" % [port.name, port.render_target_update_mode])
		screen.open_menu_for_test(0) if screen.has_method("open_menu_for_test") else screen._open_menu(0)
		await _wait_frames(2)
		for port: SubViewport in _catalog_viewports(catalog):
			_check(port.render_target_update_mode == SubViewport.UPDATE_DISABLED,
				"catalog hidden behind menu keeps %s UPDATE_DISABLED (mode=%d)" % [port.name, port.render_target_update_mode])
	screen.queue_free()
	await process_frame


func _test_reduce_motion_flat_idle_and_targeted_redraws() -> void:
	var catalog: Control = CatalogScript.new()
	catalog.size = Vector2(1280, 720)
	catalog.reduce_motion = true
	var draws := [0]
	catalog.draw.connect(func() -> void: draws[0] += 1)
	root.add_child(catalog)
	await _wait_frames(4)
	_check(draws[0] > 0, "catalog drew at least once after mount (%d)" % draws[0])
	var stable_before: int = draws[0]
	await _wait_frames(10)
	_check(draws[0] == stable_before,
		"reduce_motion idle keeps flat redraw counter (before=%d, after=%d)" % [stable_before, draws[0]])

	# Focus change triggers redraw, then settles flat again.
	var before_focus: int = draws[0]
	catalog.navigate(_action(&"ui_right"))
	await _wait_frames(3)
	_check(draws[0] > before_focus, "focus change redraws under reduce_motion (%d -> %d)" % [before_focus, draws[0]])
	var after_focus: int = draws[0]
	await _wait_frames(8)
	_check(draws[0] == after_focus,
		"redraw counter stays flat after focus change (%d -> %d)" % [after_focus, draws[0]])

	# Pointer hover change triggers redraw, then settles flat again.
	var before_pointer: int = draws[0]
	var motion := InputEventMouseMotion.new()
	motion.position = catalog.design_offset() + CatalogScript.OPEN_RECT.get_center() * catalog.get_zoom()
	catalog._gui_input(motion)
	await _wait_frames(2)
	_check(draws[0] > before_pointer, "pointer hover change redraws under reduce_motion (%d -> %d)" % [before_pointer, draws[0]])
	var after_pointer: int = draws[0]
	await _wait_frames(8)
	_check(draws[0] == after_pointer,
		"redraw counter stays flat after pointer hover (%d -> %d)" % [after_pointer, draws[0]])

	# Resize triggers redraw, then settles flat again.
	var before_resize: int = draws[0]
	catalog.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	catalog.size = Vector2(1024, 576)
	await _wait_frames(2)
	_check(draws[0] > before_resize, "resize redraws under reduce_motion (%d -> %d)" % [before_resize, draws[0]])
	var after_resize: int = draws[0]
	await _wait_frames(8)
	_check(draws[0] == after_resize,
		"redraw counter stays flat after resize (%d -> %d)" % [after_resize, draws[0]])

	# Preference change mid-animation snaps and redraws once, then settles flat.
	catalog.reduce_motion = false
	catalog.navigate(_action(&"ui_right"))
	await _wait_frames(1)
	var before_pref: int = draws[0]
	catalog.reduce_motion = true
	await _wait_frames(2)
	_check(draws[0] > before_pref, "enabling reduce_motion mid-transition redraws (%d -> %d)" % [before_pref, draws[0]])
	var after_pref: int = draws[0]
	await _wait_frames(8)
	_check(draws[0] == after_pref,
		"redraw counter stays flat after preference toggle (%d -> %d)" % [after_pref, draws[0]])

	catalog.queue_free()
	await process_frame


func _catalog_viewports(catalog: Node) -> Array[SubViewport]:
	var result: Array[SubViewport] = []
	for child in catalog.get_children():
		if child is SubViewport:
			result.append(child as SubViewport)
	return result


func _action(name: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev


func _wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: %s" % label)
