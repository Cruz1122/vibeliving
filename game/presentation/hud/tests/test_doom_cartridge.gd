extends SceneTree
## Headless contract test for the fifth WasteStation cartridge,
## "Infernal Resources" (a corporate-hell Doom-like FPS).
##
## Covers: level load (4 rooms, 3 enemy kinds, 2 keys/doors, pickups, secret,
## exit), killing all three enemy silhouettes with hitscan weapons, both
## keycards opening their doors, the secret panel, victory, game over, restart,
## a fixed-pool allocation audit of step(), and the source audit that proves the
## step path cannot create nodes or arrays.
##
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_doom_cartridge.gd

const GAME_PATH := "res://game/presentation/hud/arcade/waste_doom_game.gd"
const SOURCE_PATH := "res://game/presentation/hud/arcade/waste_doom_game.gd"
const ICON_KEY := "horned_crt"
const AUDITED := [
	"step",
	"_tick_player",
	"_tick_enemies",
	"_tick_enemy_attack",
	"_tick_projectiles",
	"_deactivate_projectile",
	"_tick_pickups",
	"_tick_doors",
	"_tick_effects",
	"_tick_camera",
	"_place_view_weapon",
	"_tick_hud",
	"_set_message",
	"_grant_pickup",
	"_damage_player",
	"_win",
	"_blocked",
	"_rect_blocks",
	"_room_from_position",
	"_spawn_projectile",
	"_near",
]
const FORBIDDEN := [
	"new(",
	"instantiate(",
	"Array(",
	"Packed",
	".append(",
	".push_back(",
	".resize(",
	".duplicate(",
	"load(",
	"get_node(",
	"connect(",
	"call_deferred(",
	"String(",
	"str(",
]

var _failures := 0
var _game: Node3D
var _camera: Camera3D


func _initialize() -> void:
	await _test_level_and_meta()
	await _test_navigation()
	await _test_combat_keys_secret_and_exit()
	await _test_game_over_and_restart()
	await _test_hud_getters_and_zero_vector_projectile()
	await _test_jump_dodges_projectile()
	await _test_step_allocations()
	if _game != null and is_instance_valid(_game.get_parent()):
		_game.get_parent().free()
	await create_timer(0.1).timeout
	if _failures == 0:
		print("PASS test_doom_cartridge")
	else:
		print("FAIL test_doom_cartridge (%d failures)" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_level_and_meta() -> void:
	await _new_game()
	_check(_game.get_room_count() == 4, "the level has 4 named rooms (%d)" % _game.get_room_count())
	_check(_game.get_enemy_count() == 4, "the level has 4 enemies (%d)" % _game.get_enemy_count())
	_check(_game.get_door_count() == 2, "the level has 2 key doors (%d)" % _game.get_door_count())
	_check(_game.get_pickup_count() >= 6, "the level has health/armor/ammo pickups (%d)" % _game.get_pickup_count())
	var kinds := {}
	for i in _game.get_enemy_count():
		kinds[_game.get_enemy_kind(i)] = true
	_check(kinds.has(0) and kinds.has(1) and kinds.has(2), "imp, brute and boss silhouettes are present")
	var meta: Dictionary = _game.get_menu_data()
	_check(meta["icon_draw_key"] == ICON_KEY, "the unique icon key is %s" % ICON_KEY)
	_check(meta["title"] == "INFERNAL RESOURCES", "the satirical title is in the menu metadata")
	var tagline: String = meta["tagline"]
	_check(tagline.length() > 20, "the menu metadata carries a tagline")
	_check(_game.get_credits_lines().size() >= 5, "the satirical credits screen has at least 5 lines")
	_check(_game._sun.shadow_enabled, "the directional light casts real shadows")
	var lights := 0
	for child in _game.get_children():
		if child is OmniLight3D:
			lights += 1
	_check(lights >= 6, "the TV viewport has room lights (%d)" % lights)
	_check(_camera.environment == _game._env, "start() injects the hell environment into the camera")
	_check(_game.get_room_name() == "Recepción del Piso 13", "the player starts in the reception room")
	_check(not _game.is_secret_found(), "the secret starts hidden")
	_check(not _game.is_exit_active(), "the exit starts locked")
	_check(_game._hud_layer.visible, "the HUD is visible while playing")
	_game.stop()
	_check(not _game.is_started() and not _game._hud_layer.visible, "stop() releases the game and hides the HUD")
	_check(not _game.visible, "stop() hides the level so the shared TV showroom is clean")
	_game.start(_camera)
	_check(_game.is_started() and _game._hud_layer.visible and _game.visible, "start() can resume the game")


func _test_navigation() -> void:
	## The keys must be reachable before the doors they open. Teleport tests
	## alone cannot catch an unwinnable level, so this is a real grid BFS over
	## the same _blocked() collision used by the player.
	_game.restart()
	var start := Vector3(-5.6, 0, 0.0)
	var blue := Vector3(-1.8, 0, 2.6)
	var red := Vector3(12.0, 0, 5.0)
	var boss: Vector3 = _game._enemy_pos[3]
	var exit_pos := Vector3(32.0, 0, 15.0)
	_check(_reachable(start, blue, []), "the blue key is reachable from the reception with all doors closed")
	_check(not _reachable(start, red, []), "the red key is unreachable while the blue door is closed")
	_check(not _reachable(start, exit_pos, []), "the exit is unreachable while the key doors are closed")
	_check(_reachable(blue, red, [0]), "the red key is reachable once the blue door opens")
	_check(_reachable(red, boss, [0, 1]), "the boss is reachable once both key doors open")
	_check(_reachable(red, exit_pos, [0, 1]), "the exit is reachable once both key doors open")
	_game._door_open[0] = false
	_game._door_open[1] = false


func _reachable(from: Vector3, to: Vector3, open_doors: Array) -> bool:
	var saved_open := [_game._door_open[0], _game._door_open[1]]
	for i in 2:
		_game._door_open[i] = open_doors.has(i)
	var cell := 0.5
	var min_x := -8.0
	var min_z := -11.0
	var width := int((34.0 - min_x) / cell) + 1
	var height := int((22.0 - min_z) / cell) + 1
	var visited := PackedByteArray()
	visited.resize(width * height)
	var queue: Array[Vector2i] = []
	var start_cell := Vector2i(int((from.x - min_x) / cell), int((from.z - min_z) / cell))
	visited[start_cell.y * width + start_cell.x] = 1
	queue.append(start_cell)
	var found := false
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		var cx: float = min_x + (current.x + 0.5) * cell
		var cz: float = min_z + (current.y + 0.5) * cell
		if absf(cx - to.x) <= 0.75 and absf(cz - to.z) <= 0.75:
			found = true
			break
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = current + dir
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height:
				continue
			var idx: int = next.y * width + next.x
			if visited[idx] == 1:
				continue
			var nx: float = min_x + (next.x + 0.5) * cell
			var nz: float = min_z + (next.y + 0.5) * cell
			if _game._blocked(nx, nz):
				continue
			visited[idx] = 1
			queue.append(next)
	for i in 2:
		_game._door_open[i] = saved_open[i]
	return found


func _test_combat_keys_secret_and_exit() -> void:
	# Do not let enemies interrupt the scripted path; the shots are what we test.
	for i in _game.get_enemy_count():
		_game._enemy_awake[i] = false
		_game._enemy_cooldown[i] = 999.0
	# Shotgun pickup: proves the second weapon and its ammo.
	_game._health = 40.0
	_game._player = Vector3(-6.5, 0, 4.0)
	_game.step(0.016, Vector2.ZERO)
	_check(_game.get_health() > 40.0, "health pickup restores health (%.0f)" % _game.get_health())
	_game._bullets = 5
	_game._player = Vector3(13.5, 0, -5.0)
	_game.step(0.016, Vector2.ZERO)
	_check(_game._bullets > 5, "ammo pickup restores bullets (%d)" % _game._bullets)
	_game._player = Vector3(-3.2, 0, -3.4)
	_game.step(0.016, Vector2.ZERO)
	_check(_game._owned[1], "the shotgun pickup unlocks the second weapon")
	_check(_game.get_weapon_name() == "ESCOPETA", "the HUD weapon name follows the pickup")
	_check(_game.set_weapon(0), "the player can switch back to the pistol")
	_check(_game.set_weapon(1), "the player can switch to the shotgun")
	var shells_before: int = _game._shells
	_game.shoot()
	_check(_game._shells == shells_before - 1, "the shotgun spends shells when fired (%d -> %d)" % [shells_before, _game._shells])
	_game.step(0.02, Vector2.ZERO)
	_game.set_weapon(0)

	# Kill the three silhouettes: two imps, one brute, one boss.
	var killed_kinds := {}
	var targets := [0, 1, 2, 3]
	for index: int in targets:
		var kind: int = _game.get_enemy_kind(index)
		var target: Vector3 = _game._enemy_pos[index]
		_game._player = target + Vector3(-3.2, 0, 0)
		_game._yaw = -PI * 0.5
		if index == 1:
			# This imp stands near the west wall; approach from the open south.
			_game._player = Vector3(5.0, 0, -2.0)
			_game._yaw = 0.0
		_game._pitch = 0.0
		_game._fire_cooldown = 0.0
		_game.set_weapon(0)
		var guard := 0
		while _game.is_enemy_alive(index) and guard < 120:
			_game.shoot()
			_game.step(0.1, Vector2.ZERO)
			guard += 1
		_check(not _game.is_enemy_alive(index), "the player can kill enemy %d (kind %d)" % [index, kind])
		if not _game.is_enemy_alive(index):
			killed_kinds[kind] = true
	_check(killed_kinds.has(0), "an IMP silhouette was killed")
	_check(killed_kinds.has(1), "a BRUTE silhouette was killed")
	_check(killed_kinds.has(2), "the BOSS silhouette was killed")
	_check(_game.get_kills() == 4, "all four enemies are dead (%d)" % _game.get_kills())
	_check(_game.get_room_name() == "Junta Eterna", "the boss room is the boardroom")
	_check(_game.is_exit_active(), "killing the boss opens the exit")
	_check(not _game.is_victory(), "the exit is not automatic before the player reaches it")

	# Wrong key: the blue door refuses to open and blocks movement.
	_game._player = Vector3(0.6, 0, 0.0)
	_game.step(0.0, Vector2.ZERO)
	var used: bool = _game.use()
	_check(not used and not _game.is_door_open(0), "the blue door rejects the player without the blue key")
	_check(_game.status().contains("GAME OVER") == false, "a locked door does not end the run")
	# Blue key, then the door.
	_game._player = Vector3(-1.8, 0, 2.6)
	_game.step(0.016, Vector2.ZERO)
	_check(_game.has_key(0), "walking over the blue keycard picks it up")
	_game._player = Vector3(0.6, 0, 0.0)
	used = _game.use()
	_check(used and _game.is_door_open(0), "the blue key opens the blue door")
	_game._player = Vector3(1.0, 0, 0.0)
	_game._yaw = -PI * 0.5
	for i in 24:
		_game.step(0.05, Vector2(0, -1))
	_check(_game._player.x > 2.2, "the open blue door lets the player into Sinergia (x=%.2f)" % _game._player.x)
	_check(_game.get_room_name() == "Sala de Sinergia", "crossing the blue door changes the HUD room")
	# Red key, then the second door.
	_game._player = Vector3(12.0, 0, 5.0)
	_game.step(0.016, Vector2.ZERO)
	_check(_game.get_room_name() == "Sala de Sinergia", "the red key sits in Sinergia, before the red door")
	_check(_game.has_key(1), "walking over the red keycard picks it up")
	_game._player = Vector3(11.5, 0, 9.9)
	used = _game.use()
	_check(used and _game.is_door_open(1), "the red key opens the red door")
	_game._player = Vector3(11.5, 0, 9.8)
	_game._yaw = 0.0
	for i in 24:
		_game.step(0.05, Vector2(0, -1))
	_check(_game._player.z < 7.6, "the open red door lets the player back into Sinergia (z=%.2f)" % _game._player.z)

	# Secret wall and its armor reward.
	_game._player = Vector3(10.0, 0, -6.5)
	used = _game.use()
	_check(used and _game.is_secret_found(), "using the odd wall reveals the secret")
	for i in 24:
		_game.step(0.05, Vector2.ZERO)
	_check(_game._secret_panel.position.y > 1.0, "the secret panel slides out of the way (y=%.2f)" % _game._secret_panel.position.y)
	_game._player = Vector3(10.0, 0, -9.6)
	_game.step(0.016, Vector2.ZERO)
	_check(_game.get_armor() >= 50.0, "the secret contains armor (%d)" % int(_game.get_armor()))

	# Exit -> victory, and the satirical credits.
	_game._player = Vector3(30.2, 0, 15.0)
	used = _game.use()
	_check(used and _game.is_victory(), "using the open portal wins the run")
	_check(not _game.is_game_over(), "victory is not game over")
	_check(_game.status().contains("VICTORIA"), "the status line announces victory")
	_game.show_credits(true)
	_check(_game.is_credits_visible(), "the credits screen can be opened after victory")
	_game.show_credits(false)
	_check(not _game.is_credits_visible(), "the credits screen can be closed")
	_game.restart()
	_check(not _game.is_victory() and _game.get_kills() == 0, "restart() clears victory and kills")
	_check(_game.get_health() == 100.0 and _game.get_armor() == 0.0, "restart() restores health and clears armor")
	_check(not _game.has_key(0) and not _game.has_key(1), "restart() removes both keycards")
	_check(not _game.is_door_open(0) and not _game.is_door_open(1), "restart() closes both doors")
	_check(not _game.is_secret_found() and not _game.is_exit_active(), "restart() hides the secret and locks the exit")
	for i in _game.get_enemy_count():
		_check(_game.is_enemy_alive(i), "restart() revives enemy %d" % i)


func _test_game_over_and_restart() -> void:
	_game.restart()
	_game._damage_player(999.0)
	_check(_game._damage_flash > 0.0, "taking damage triggers the HUD pain flash")
	_check(_game.is_game_over(), "lethal damage ends the run")
	_check(_game.status().contains("GAME OVER"), "the status line announces game over")
	_game.step(0.016, Vector2.ZERO)
	_game.restart()
	_check(not _game.is_game_over() and _game.get_health() == 100.0, "restart() recovers from game over")
	_game.stop()
	_check(not _game.is_started(), "stop() leaves the game stopped")
	_game.start(_camera)
	_check(_game.is_started() and not _game.is_game_over(), "start() resumes after game over")


func _test_hud_getters_and_zero_vector_projectile() -> void:
	_game.restart()
	var hud_source := FileAccess.get_file_as_string("res://game/presentation/hud/arcade/waste_doom_hud.gd")
	_check(not hud_source.contains("game._"), "waste_doom_hud.gd reads only public getters, not game._*")
	_check(_game.has_method("get_damage_flash") and _game.has_method("get_bob")
		and _game.has_method("get_hit_marker") and _game.has_method("get_message")
		and _game.has_method("get_message_timer"),
		"waste_doom_game.gd exposes HUD state getters")
	# Place enemy 0 so projectile origin == player target bit-for-bit (0.95 + 1.05 == 1.05 + 0.95).
	for i in _game._proj_active.size():
		_game._deactivate_projectile(i)
	_game._player = Vector3(0.0, 1.05, 0.0)
	_game._enemy_pos[0] = Vector3(0.0, 0.95, 0.0)
	_game._tick_enemy_attack(0, 0.0, 0.0)
	var proj_idx := -1
	for i in _game._proj_active.size():
		if _game._proj_active[i]:
			proj_idx = i
			break
	_check(proj_idx >= 0, "zero-distance enemy attack still spawns a projectile")
	if proj_idx >= 0:
		var vel: Vector3 = _game._proj_vel[proj_idx]
		var pos_before: Vector3 = _game._proj_pos[proj_idx]
		_check(vel.length_squared() > 1.0, "zero-distance projectile gets a non-zero fallback velocity (%s)" % vel)
		_game._tick_projectiles(0.05)
		var pos_after: Vector3 = _game._proj_pos[proj_idx]
		_check(pos_after.distance_to(pos_before) > 0.1,
			"zero-distance projectile moves instead of stalling (%s -> %s)" % [pos_before, pos_after])


func _test_jump_dodges_projectile() -> void:
	_game.restart()
	for i in _game.get_enemy_count():
		_game._enemy_awake[i] = false
		_game._enemy_cooldown[i] = 999.0
	for i in _game._proj_active.size():
		_game._deactivate_projectile(i)
	# Grounded player takes the hit at torso height.
	_game._player = Vector3(0.0, 0.0, 0.0)
	_game._vertical_speed = 0.0
	_game._health = 100.0
	_game._armor = 0.0
	_game._spawn_projectile(Vector3(0.0, 0.95, 0.35), Vector3(0.0, 0.0, -6.0), 10.0)
	for _k in 6:
		_game._tick_projectiles(0.02)
	_check(_game.get_health() < 100.0, "grounded player is hit by a torso-height projectile (hp=%.0f)" % _game.get_health())
	# Jumping above the projectile dodges it in 3D.
	for i in _game._proj_active.size():
		_game._deactivate_projectile(i)
	_game._player = Vector3(0.0, 0.0, 0.0)
	_game._vertical_speed = 0.0
	_game._health = 100.0
	_game._armor = 0.0
	_check(_game.jump(), "player jumps before projectile arrives")
	for _k in 14:
		_game.step(0.02, Vector2.ZERO)
	_check(_game._player.y > 0.7, "player reaches jump apex (y=%.2f)" % _game._player.y)
	_game._spawn_projectile(Vector3(0.0, 0.95, 0.25), Vector3(0.0, 0.0, -6.0), 10.0)
	for _k in 6:
		_game._tick_projectiles(0.02)
	_check(is_equal_approx(_game.get_health(), 100.0),
		"jumping above a projectile dodges it in 3D (hp=%.0f, player.y=%.2f)" % [_game.get_health(), _game._player.y])


func _test_step_allocations() -> void:
	_game.restart()
	# Put one live projectile and one live tracer in the pools before sampling,
	# so the 600-frame run also exercises those branches.
	_game._player = Vector3(8.0, 0, 3.0)
	_game._yaw = -PI * 0.5
	_game._pitch = 0.0
	_game._enemy_awake[0] = true
	_game._enemy_cooldown[0] = 0.0
	_game.step(0.016, Vector2.ZERO)
	_game._owned[1] = true
	_game._weapon = 1
	_game._shells = 10
	_game.shoot()
	for i in _game.get_enemy_count():
		_game._enemy_cooldown[i] = 999.0
	# Let deferred cleanup settle before sampling.
	for i in 10:
		_game.step(0.05, Vector2(0.35, -0.55))
	var objects_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var children_before := _game.get_child_count()
	var sizes_before := _pool_sizes()
	for i in 600:
		_game.step(0.05, Vector2(0.35, -0.55))
	var objects_after := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var children_after := _game.get_child_count()
	var sizes_after := _pool_sizes()
	_check(objects_before == objects_after,
		"step() creates no Objects (%d -> %d)" % [objects_before, objects_after])
	_check(nodes_before == nodes_after,
		"step() creates no Nodes (%d -> %d)" % [nodes_before, nodes_after])
	_check(children_before == children_after,
		"step() changes no child count (%d -> %d)" % [children_before, children_after])
	var pools_ok := sizes_before.size() == sizes_after.size()
	if pools_ok:
		for i in sizes_before.size():
			if sizes_before[i] != sizes_after[i]:
				pools_ok = false
	_check(pools_ok, "step() does not grow the fixed pools %s -> %s" % [sizes_before, sizes_after])
	# Static proof for allocations that Variant counters cannot see.
	var source := FileAccess.get_file_as_string(SOURCE_PATH)
	_check(not source.is_empty(), "the game source is readable for the allocation audit")
	var bodies := _extract_functions(source, AUDITED)
	_check(bodies.contains("func step("), "the allocation audit found step()")
	for name: String in AUDITED:
		if name == "step":
			continue
		_check(bodies.contains("func %s(" % name), "the allocation audit found %s()" % name)
	for token: String in FORBIDDEN:
		_check(not bodies.contains(token), "step() path contains no allocation token %s" % token)
	_check(not bodies.contains("queue_free("), "step() path never frees nodes")
	_check(bodies.length() > 2000, "the allocation audit extracted the full step path (%d chars)" % bodies.length())


func _pool_sizes() -> Array:
	return [
		_game._solid_rects.size(),
		_game._door_nodes.size(),
		_game._door_open.size(),
		_game._key_nodes.size(),
		_game._key_taken.size(),
		_game._pickup_active.size(),
		_game._pickup_nodes.size(),
		_game._enemy_active.size(),
		_game._enemy_nodes.size(),
		_game._enemy_hp.size(),
		_game._proj_active.size(),
		_game._proj_nodes.size(),
		_game._tracer_active.size(),
		_game._tracer_nodes.size(),
	]


func _extract_functions(source: String, names: Array) -> String:
	var lines := source.split("\n")
	var out := ""
	var capture := false
	for line: String in lines:
		if line.begins_with("func "):
			var header := line.substr(5)
			var paren := header.find("(")
			var function_name := header.substr(0, paren) if paren > 0 else header
			capture = names.has(function_name)
			if capture:
				out += line + "\n"
			continue
		if not capture:
			continue
		if line.is_empty() or line.begins_with("\t"):
			out += line + "\n"
		else:
			capture = false
	return out


func _new_game() -> void:
	if _game != null and is_instance_valid(_game.get_parent()):
		_game.get_parent().free()
		await process_frame
	var holder := Node3D.new()
	root.add_child(holder)
	var script: GDScript = load(GAME_PATH) as GDScript
	_game = script.new()
	holder.add_child(_game)
	_camera = Camera3D.new()
	holder.add_child(_camera)
	await process_frame
	_game.start(_camera)
	await process_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("  FAIL ", label)
