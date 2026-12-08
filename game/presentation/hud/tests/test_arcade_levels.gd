extends SceneTree
## Headless tests for the arcade upgrades of the WasteStation TV:
## Pulso Verde is an isometric 3D arena with 5 waves and capped power-ups;
## Órbita Neón has 5 levels and evolves the orb into a fairy;
## Paso de Niebla has 5 levels with 3..7 shadows and denser fog.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_levels.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_arena_levels_and_caps()
	await _test_arena_dressing_and_effects()
	await _test_orbit_levels_and_evolution()
	await _test_fog_levels_and_caps()
	await create_timer(0.2).timeout
	if _failures == 0:
		print("PASS test_arcade_levels")
	quit(0 if _failures == 0 else 1)


func _test_arena_levels_and_caps() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(1)
	screen.set_session_active(true)
	var arena = screen._arena
	var label: Label = screen.find_child("Score", true, false)
	var arena_nodes: int = arena.get_child_count()
	_check(arena.get_level() == 1 and label.text.contains("Nivel 1/5"), "Pulso Verde starts at level 1 and shows it")
	var camera: Camera3D = screen._camera
	screen.set_session_active(true)
	arena.step(0.016, Vector2.ZERO)
	_check(camera.position.is_equal_approx(Vector3(8.0, 9.0, 8.0)), "the arena restores its fixed camera after a refresh: %s" % camera.position)
	_check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "the arena uses an orthographic isometric camera")
	arena._spawn_timer = 1.0e9
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i in 120:
		arena.step(1.0 / 60.0, Vector2.ZERO)
	_check(int(Performance.get_monitor(Performance.OBJECT_COUNT)) == objects, "the arena step creates no objects")
	_check(arena.get_theme_name() == "Bosque", "level 1 starts on the forest theme")
	arena._spawn_enemy(Vector3(0, 0, -1.2), 1, 0.0)
	arena._facing = Vector3(0, 0, -1)
	arena._attack_timer = 0.0
	arena.attack()
	var arc_start: Vector3 = arena._sword.to_global(Vector3(arena.BLADE_LENGTH, 0.0, 0.0))
	var arc_span := 0.0
	for i in 26:
		arena.step(0.02, Vector2.ZERO)
		var tip: Vector3 = arena._sword.to_global(Vector3(arena.BLADE_LENGTH, 0.0, 0.0))
		arc_span = maxf(arc_span, tip.distance_to(arc_start))
	_check(arena._swing_kind == -1 and arc_span > 2.2, "the blade tip travels a wide arc (%.2f)" % arc_span)
	_check(arena._level_kills == 1, "a sword swing kills a real enemy")
	for cleared in range(1, 6):
		if cleared == 1:
			_open_arena_offer(arena)
			_check(arena._relic_active and arena._relics[0].visible and not arena._relics[1].visible,
				"the boss drops one relic on the floor")
			_check(not arena.is_choosing() and arena.get_level() == 1 and arena.get_power_ups() == 0,
				"the relic does not open a choice or apply itself")
			var before: Vector3 = arena._hero.position
			arena.step(0.05, Vector2(1, 0))
			_check(arena._hero.position.distance_to(before) > 0.05 and arena._relic_active,
				"the arena keeps running until the relic is picked up")
			_pickup_relic(arena)
			_check(not arena._relic_active and not arena._relics[0].visible and arena.get_power_ups() == 1,
				"walking over the relic grants its random upgrade")
		else:
			_clear_arena_wave(arena)
		if cleared < 5:
			_check(arena.get_level() == cleared + 1, "wave %d advances to level %d" % [cleared, cleared + 1])
			_check(arena.get_power_ups() == cleared, "one power-up after wave %d" % cleared)
			_check(not arena.get_theme_name().is_empty(), "level %d names its theme (%s)" % [cleared + 1, arena.get_theme_name()])
		else:
			_check(arena.get_level() == 5 and arena.is_victory(), "wave 5 wins without a level 6")
			_check(arena.get_power_ups() == 5, "one power-up after each of the 5 waves")
	arena._level_kills = arena.quota()
	arena.step(0.016, Vector2.ZERO)
	_check(arena.get_power_ups() == 5 and arena.get_level() == 5, "the victory does not advance or grant extra power-ups")
	_check(arena.get_active_enemies() == 0 and arena.get_active_shots() == 0, "victory clears the enemy and shot pools")
	_check(arena.status().contains("Arena conquistada"), "victory text is shown: %s" % arena.status())
	for i in 40:
		arena._gain_power_up()
	_check(arena.get_damage() <= 3, "damage is capped (%d)" % arena.get_damage())
	_check(arena.get_fire_cooldown() >= 0.16, "fire cooldown is capped (%.2f s)" % arena.get_fire_cooldown())
	_check(arena.get_move_speed() <= 5.4, "move speed is capped (%.2f)" % arena.get_move_speed())
	_check(arena.get_health() <= 5, "health is capped (%d)" % arena.get_health())
	arena.start(screen._camera)
	for i in 60:
		arena._spawn_enemy(Vector3(1, 0, 0), 1, 1.0)
	_check(arena.get_active_enemies() == arena.get_enemy_cap(), "enemy pool stops at its cap (%d)" % arena.get_active_enemies())
	for i in 40:
		arena._attack_timer = 0.0
		arena.attack()
	_check(arena.get_active_shots() <= arena.get_shot_cap(), "slash spark pool stops at its cap (%d)" % arena.get_active_shots())
	_check(arena.get_child_count() == arena_nodes, "the arena step loop creates no nodes (%d)" % arena.get_child_count())
	arena.start(screen._camera)
	_check(arena.get_level() == 1 and arena.get_power_ups() == 0 and not arena.is_victory(), "restarting the arena returns to level 1")
	arena._show_banner("OLEADA 5", 5.0)
	_check(arena.get_banner_text().contains("OLEADA 5"), "a live wave banner is shown before defeat")
	arena.health = 1
	arena._spawn_enemy(Vector3.ZERO, 1, 0.0)
	arena._invincible = 0.0
	arena.step(0.016, Vector2.ZERO)
	_check(not arena.result.is_empty() and arena.get_active_enemies() == 0 and arena.get_active_shots() == 0, "defeat freezes a cleared arena, not frozen attackers")
	_check(arena.get_banner_text().is_empty(), "defeat hides the stale wave banner")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_arena_dressing_and_effects() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(1)
	screen.set_session_active(true)
	var arena = screen._arena
	var arena_nodes: int = arena.get_child_count()
	_check(arena.get_banner_text().contains("OLEADA 1"), "wave 1 shows its banner: %s" % arena.get_banner_text())
	var hero_parts := 0
	for child in arena._hero_body.get_children():
		if child is MeshInstance3D:
			hero_parts += 1
	_check(hero_parts >= 12 and arena._cape.visible and arena._sword_blade.visible and arena._aura_ring.visible,
		"the hero silhouette has shoulders, cape, sword and a team ring (%d parts)" % hero_parts)
	arena._spawn_timer = 1.0e9
	arena._clear_pools()
	# 0 = grunt, 1 = caster, 2 = brute.
	var grunt: int = arena._spawn_enemy(Vector3(0.0, 0, -1.1), 2, 0.0, 0)
	var caster: int = arena._spawn_enemy(Vector3(0.0, 0, 2.0), 2, 0.0, 1)
	var brute: int = arena._spawn_enemy(Vector3(2.0, 0, 0), 2, 0.0, 2)
	_check(arena.get_enemy_kind(grunt) == 0 and arena.get_enemy_kind(caster) == 1 and arena.get_enemy_kind(brute) == 2,
		"grunt, caster and brute spawn as different silhouettes")
	_check(arena._enemy_kind_groups[grunt * 4].visible and not arena._enemy_kind_groups[grunt * 4 + 1].visible,
		"each enemy shows only its own silhouette")
	_check(arena._enemy_bars[brute].visible and absf(arena._enemy_bar_fills[brute].scale.x - 1.0) < 0.01,
		"enemy health bars start full")
	arena._facing = Vector3(0, 0, -1)
	arena._attack_timer = 0.0
	arena.attack()
	arena.step(0.02, Vector2.ZERO)
	_check(_active_count(arena._trail_active) > 0, "the slash leaves a pooled trail on the blade")
	var saw_flash := false
	for i in 24:
		arena.step(0.02, Vector2.ZERO)
		if arena._enemy_hp[grunt] < 2 and _active_count(arena._flash_active) > 0:
			saw_flash = true
			break
	_check(arena._enemy_hp[grunt] == 1, "a sword hit damages the grunt (%d hp)" % arena._enemy_hp[grunt])
	_check(absf(arena._enemy_bar_fills[grunt].scale.x - 0.5) < 0.02,
		"the grunt health bar shrinks with the hit (%.2f)" % arena._enemy_bar_fills[grunt].scale.x)
	_check(saw_flash, "the impact leaves a pooled flash")
	arena._enemy_hp[grunt] = 1
	arena._update_bar(grunt)
	arena._attack_timer = 0.0
	arena._swing_timer = 0.0
	arena.attack()
	for i in 16:
		arena.step(0.02, Vector2.ZERO)
	_check(arena.get_enemy_kind(grunt) == -1 and _active_count(arena._pop_active) > 0,
		"a kill pops into a pooled burst")
	_clear_arena_wave(arena)
	_check(arena.get_level() == 2 and arena.get_theme_name() == "Lava", "clearing wave 1 reaches the lava theme")
	_check(arena.get_banner_text().contains("NIVEL 2") and arena.get_banner_text().contains(arena._last_power_up),
		"the level-up banner names the random power-up: %s" % arena.get_banner_text())
	arena._level_kills = arena.quota()
	arena.step(0.016, Vector2.ZERO)
	_check(arena.is_boss_active() and arena.get_boss_name().contains("fuego"),
		"lava wave ends with the fire boss: %s" % arena.get_boss_name())
	arena._level = 5
	arena._level_kills = 0
	arena._boss_index = -1
	arena._boss_pending = false
	arena._boss_defeated = false
	arena._spawning_enabled = true
	arena._victory = false
	_clear_arena_wave(arena)
	_check(arena.is_victory() and arena.get_banner_text().contains("ARENA CONQUISTADA"),
		"level 5 ends on a clear victory banner: %s" % arena.get_banner_text())
	_check(arena.get_child_count() == arena_nodes, "dressing and effects create no nodes (%d)" % arena.get_child_count())
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_orbit_levels_and_evolution() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(2)
	screen.set_session_active(true)
	var orbit = screen._orbit_game
	var label: Label = screen.find_child("Score", true, false)
	var orbit_nodes: int = orbit.get_child_count()
	_check(orbit.get_level() == 1 and label.text.contains("Nivel 1/5"), "Órbita Neón starts at level 1 and shows it")
	_check(not orbit._wings.visible and not orbit._body_parts.visible and not orbit._halo.visible, "level 1 shows only the core")
	_check(not orbit._trail_nodes[0].visible, "level 1 has no trail")
	for cleared in range(1, 5):
		_clear_orbit(orbit)
		_check(orbit.get_level() == cleared + 1, "clearing level %d advances to level %d" % [cleared, cleared + 1])
		_check(orbit.get_fragment_count() == 5 + cleared, "level %d is longer (%d fragments)" % [cleared + 1, orbit.get_fragment_count()])
		_check(orbit._wings.visible, "wings are visible from level 2")
		if cleared >= 2:
			_check(orbit._body_parts.visible, "body is visible from level 3")
		if cleared >= 3:
			_check(orbit._trail_nodes[0].visible, "trail is visible from level 4")
		if cleared >= 4:
			_check(orbit._halo.visible and orbit.get_stage_name() == "Hada", "level 5 is the full fairy")
		if cleared == 1:
			_check(orbit._tops[2].y - orbit._tops[1].y >= 1.6, "level 2 raises a platform above a single jump")
			_check(not orbit._gates[0].visible, "level 2 has no dash gate yet")
		if cleared == 2:
			_check(orbit._gates[0].visible, "level 3 separates platforms with a gate")
	_clear_orbit(orbit)
	_check(orbit.get_level() == 5 and orbit.is_finished(), "clearing level 5 finishes the course without a level 6")
	_check(orbit.status().contains("Hada completa"), "the final status names the fairy: %s" % orbit.status())
	for _i in 20:
		orbit.step(0.04, Vector2.ZERO)
	_check(orbit._finale_ring.visible, "finishing the course plays the finale")
	_check(orbit._aura.position.y > orbit._ball.position.y + 0.6, "the girl rises in the finale (%.2f)" % orbit._aura.position.y)
	_clear_orbit(orbit)
	_check(orbit.get_level() == 5, "a finished course stays at level 5")
	_check(orbit._checkpoint == 9, "the last level checkpoint is on the final platform (%d)" % orbit._checkpoint)
	_check(orbit.get_child_count() == orbit_nodes, "the orbit levels reuse their nodes (%d)" % orbit.get_child_count())
	orbit.start(screen._camera)
	_check(orbit.get_level() == 1 and not orbit.is_finished() and not orbit._wings.visible, "restarting Órbita Neón returns to the core")
	_check(orbit._checkpoint == 0 and orbit._ball.position.is_equal_approx(Vector3(0, 0.35, 0)), "restarting the orbit clears the old level-5 checkpoint")
	_check(orbit._tops[2].y - orbit._tops[1].y < 0.6, "level 1 stays within a single jump")
	_check(not orbit.dash(), "dash is locked on level 1")
	orbit._grounded = false
	orbit._velocity = Vector3.ZERO
	orbit.jump()
	_check(is_zero_approx(orbit._velocity.y), "level 1 cannot double jump")
	var deck: Vector3 = orbit._tops[0]
	orbit._ball.position = Vector3(deck.x, deck.y - 0.32 - 0.35 - 0.2, deck.z)
	orbit._velocity = Vector3(0, 8, 0)
	orbit._grounded = false
	orbit.step(0.04, Vector2.ZERO)
	_check(orbit._ball.position.y + 0.35 <= deck.y - 0.30, "a platform stops the orb from below (y=%.2f)" % orbit._ball.position.y)
	_clear_orbit(orbit)
	orbit._grounded = false
	orbit._air_used = false
	orbit._velocity = Vector3.ZERO
	orbit.jump()
	_check(orbit._velocity.y > 5.0, "level 2 double jumps")
	_clear_orbit(orbit)
	var hole: Vector3 = orbit._gates[0].position
	orbit._ball.position = Vector3(hole.x + 1.6, hole.y, hole.z + 0.8)
	orbit._velocity = Vector3.ZERO
	for _i in 6:
		orbit.step(0.04, Vector2(0, -1))
	_check(orbit._ball.position.z > hole.z, "the gate stops a roll that misses the hole (z=%.2f hole=%.2f)" % [orbit._ball.position.z, hole.z])
	orbit._ball.position = Vector3(hole.x, hole.y + 1.7, hole.z + 0.8)
	orbit._velocity = Vector3(0, 2, 0)
	for _i in 8:
		orbit.step(0.04, Vector2(0, -1))
	_check(orbit._ball.position.z > hole.z, "a jump hits the wall above the hole")
	orbit._ball.position = Vector3(hole.x, hole.y, hole.z + 0.9)
	orbit._velocity = Vector3.ZERO
	orbit._dash_cooldown = 0.0
	orbit._wish = Vector3(0, 0, -1)
	_check(orbit.dash(), "level 3 dash starts")
	for _i in 8:
		orbit.step(0.04, Vector2(0, -1))
	_check(orbit._ball.position.z < hole.z - 0.3, "a dash crosses the hole (z=%.2f hole=%.2f)" % [orbit._ball.position.z, hole.z])
	_check(orbit.get_child_count() == orbit_nodes, "gates stay inside the pooled nodes")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_fog_levels_and_caps() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(3)
	screen.set_session_active(true)
	var fog = screen._fog_game
	var label: Label = screen.find_child("Score", true, false)
	_check(fog.get_level() == 1 and label.text.contains("Nivel 1/5"), "Paso de Niebla starts at level 1 and shows it")
	_check(fog._shadows.size() == 7 and fog.get_active_shadows() == 3, "7 shadow slots exist and level 1 uses 3")
	var fog_nodes: int = fog.get_child_count()
	var density: float = fog.get_fog_density()
	for expected in range(2, 6):
		_force_fog_exit(fog)
		_check(fog.get_level() == expected, "reaching the lamp advances to level %d" % expected)
		_check(fog.get_active_shadows() == expected + 2, "level %d adds a shadow (%d)" % [expected, fog.get_active_shadows()])
		_check(fog.get_fog_density() > density, "level %d is denser (%.3f)" % [expected, fog.get_fog_density()])
		density = fog.get_fog_density()
	_check(fog._shadows[6].visible and fog.get_active_shadows() == 7, "level 5 uses all 7 shadows")
	_check(fog._shadow_z(6) >= -27.7, "the seventh shadow still reaches the walkable path (z=%.2f)" % fog._shadow_z(6))
	_force_fog_exit(fog)
	_check(fog.get_level() == 5 and fog.result.contains("Salieron"), "clearing level 5 escapes without a level 6")
	_check(fog.status().contains("Nivel 5/5"), "the final status shows 5/5: %s" % fog.status())
	_force_fog_exit(fog)
	_check(fog.get_level() == 5, "a cleared fog stays at level 5")
	_check(fog.get_child_count() == fog_nodes, "the fog levels reuse their nodes (%d)" % fog.get_child_count())
	fog.start(screen._camera)
	_check(fog.get_level() == 1 and fog.result.is_empty() and fog.get_active_shadows() == 3, "restarting Paso de Niebla returns to level 1")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


## Fills the wave quota, defeats the boss and walks onto the dropped relic.
func _clear_arena_wave(arena: Node3D) -> void:
	_open_arena_offer(arena)
	_pickup_relic(arena)


func _pickup_relic(arena: Node3D) -> void:
	if not arena._relic_active:
		return
	arena._hero.position = arena._relics[0].position
	for _i in 40:
		arena.step(0.02, Vector2.ZERO)
		if not arena._relic_active:
			return


func _open_arena_offer(arena: Node3D) -> void:
	arena._spawn_timer = 1.0e9
	arena._level_kills = arena.quota()
	arena.step(0.016, Vector2.ZERO)
	if arena._boss_index >= 0:
		arena._enemy_hp[arena._boss_index] = 0
		arena._kill_enemy(arena._boss_index)
	arena.step(0.016, Vector2.ZERO)


## Puts the fairy ball on the open portal of the current level so step() clears it.
func _clear_orbit(orbit: Node3D) -> void:
	for i in orbit.get_fragment_count():
		orbit._pieces[i].hide()
	orbit._collected = orbit.get_fragment_count()
	orbit._set_portal(true)
	orbit._ball.position = orbit._portal.position + Vector3(0, -0.45, 0.45)
	orbit._velocity = Vector3.ZERO
	orbit.step(0.016, Vector2.ZERO)


func _force_fog_exit(fog: Node3D) -> void:
	fog._woman.position = Vector3(0, 0, -26.9)
	fog._child.position = Vector3(0.4, 0, -25.9)
	fog.step(0.016, Vector2.ZERO)


func _screen() -> Control:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	await process_frame
	return screen


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("  FAIL ", label)


func _active_count(flags: PackedByteArray) -> int:
	var total := 0
	for i in flags.size():
		total += flags[i]
	return total
