extends SceneTree
## Headless tests for the arcade upgrades of the WasteStation TV:
## Pulso Verde is an isometric 3D arena with 5 waves and capped power-ups;
## Órbita Neón has 5 levels and evolves the orb into a fairy;
## Paso de Niebla has 5 levels with 3, 5, 7, 9 and 11 shadows and denser fog.
## Between levels a refuge room builds one toy; giving it eases the next dodge.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arcade_levels.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_arena_levels_and_caps()
	await _test_arena_dressing_and_effects()
	await _test_orbit_levels_and_evolution()
	await _test_fog_levels_and_caps()
	await _test_fog_camp_bond()
	await _test_fog_catch()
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
			_check(arena._relic_active and arena._relics.size() == 1 and arena._relics[0].visible,
				"the boss drops one relic on the floor")
			_check(not arena.has_method("is_choosing") and not arena.has_method("choose_upgrade")
				and arena.get_level() == 1 and arena.get_power_ups() == 0,
				"the relic auto-pickups without choice UI and waits for walk-over")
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
	_check(screen._camera.environment != null, "start() installs the orbit environment")
	orbit.hide()
	orbit.stop()
	_check(screen._camera.environment == null, "stop() clears the camera environment even while hidden")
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
	_check(fog._shadows.size() == 11 and fog.get_active_shadows() == 3, "11 shadow slots exist and level 1 uses 3")
	_check(fog.get_forest_tree_count() >= 50, "the roadside has more than the original tree row (%d)" % fog.get_forest_tree_count())
	_check(fog.get_fog_bank_count() >= 16, "mist banks sit around the path (%d)" % fog.get_fog_bank_count())
	var fog_nodes: int = fog.get_child_count()
	var density: float = fog.get_fog_density()
	var pace: float = fog.get_shadow_pace()
	for expected in range(2, 6):
		_force_fog_exit(fog)
		_check(fog.get_level() == expected, "reaching the lamp advances to level %d" % expected)
		_check(fog.get_active_shadows() == 1 + expected * 2, "level %d adds shadows (%d)" % [expected, fog.get_active_shadows()])
		_check(fog.get_fog_density() > density, "level %d is denser (%.3f)" % [expected, fog.get_fog_density()])
		_check(fog.get_shadow_pace() > pace, "level %d monsters cross faster (%.2f)" % [expected, fog.get_shadow_pace()])
		density = fog.get_fog_density()
		pace = fog.get_shadow_pace()
	_check(fog._shadows[10].visible and fog.get_active_shadows() == 11, "level 5 uses all 11 shadows")
	var last_lane: float = fog._shadow_z(fog.get_active_shadows() - 1)
	_check(last_lane >= -27.7 and last_lane < -24.0, "the last shadow still stands on the path (z=%.2f)" % last_lane)
	var crowded := 0
	fog._bond = 3
	for level in range(1, 6):
		fog._level = level
		fog._apply_level()
		_check(fog.get_active_shadows() > crowded, "bond never stops level %d from adding shadows (%d)" % [level, fog.get_active_shadows()])
		crowded = fog.get_active_shadows()
	_force_fog_exit(fog)
	_check(fog.get_level() == 5 and fog.is_ending() and fog.result.is_empty(), "clearing level 5 plays the ending instead of a level 6")
	var ending_fog: float = fog.get_fog_density()
	var ending_z: float = fog._woman.position.z
	var ending_camera_y: float = fog._camera.position.y
	for _i in 20:
		fog.step(0.04, Vector2.ZERO)
	_check(fog.is_ending() and fog.get_fog_density() < ending_fog and fog._woman.position.z < ending_z and fog._camera.position.y > ending_camera_y, "the ending lifts the fog, walks them out and raises the camera")
	for _i in 80:
		if not fog.result.is_empty():
			break
		fog.step(0.04, Vector2.ZERO)
	_check(fog.get_level() == 5 and not fog.is_ending() and fog.result.contains("Salieron"), "the ending finishes on level 5 without a level 6")
	_check(fog.status().contains("Nivel 5/5"), "the final status shows 5/5: %s" % fog.status())
	_force_fog_exit(fog)
	_check(fog.get_level() == 5, "a cleared fog stays at level 5")
	_check(fog.get_child_count() == fog_nodes, "the fog levels reuse their nodes (%d)" % fog.get_child_count())
	fog.start(screen._camera)
	_check(fog.get_level() == 1 and fog.result.is_empty() and not fog.is_ending() and fog.get_active_shadows() == 3 and fog.get_bond() == 0 and not fog.is_camp(), "restarting Paso de Niebla returns to level 1")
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


func _test_fog_camp_bond() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(3)
	screen.set_session_active(true)
	var fog = screen._fog_game
	var label: Label = screen.find_child("Score", true, false)
	_check(not fog.is_camp() and fog.get_bond() == 0 and fog.get_active_shadows() == 3, "Paso de Niebla starts on the path with no bond")
	_check(fog.get_creature_alpha() <= 0.22 and fog.get_creature_eye_alpha() == 0.0, "creatures start as a faint shadow without eyes")
	var body_alpha: float = fog.get_creature_alpha()
	var eye_alpha: float = fog.get_creature_eye_alpha()
	for bond in [1, 2, 3]:
		fog._bond = bond
		fog._apply_level()
		_check(fog.get_creature_alpha() > body_alpha and fog.get_creature_eye_alpha() > eye_alpha, "bond %d reveals the creatures a little more" % bond)
		_check(fog.get_shadow_chase() < 1.0 - float(bond - 1) * 0.18 + 0.001, "bond %d eases the chase (%.2f)" % [bond, fog.get_shadow_chase()])
		body_alpha = fog.get_creature_alpha()
		eye_alpha = fog.get_creature_eye_alpha()
	fog._bond = 0
	fog._apply_level()
	_reach_fog_lamp(fog)
	_check(fog.is_camp() and fog.get_level() == 1 and fog.get_bond() == 0, "the lamp opens the refuge and holds the level")
	_check(not fog._outdoors.visible and fog._refuge.visible and not fog._fog_env.fog_enabled and fog._woman.position.x > 20.0, "the refuge replaces the fog path")
	_check(fog.status().contains("Refugio") and fog.status().contains("Vínculo 0/3") and fog.status().contains("Arma el osito 0/3"), "the refuge asks for a teddy: %s" % fog.status())
	screen.step(0.16)
	_check(label.text.contains("Refugio"), "the HUD shows the refuge: %s" % label.text)
	fog._woman.position = fog.part_position(0)
	fog.step(0.0, Vector2.ZERO)
	var child_at: Vector3 = fog._child.position
	for _i in 30:
		fog.step(0.04, Vector2.ZERO)
	_check(not fog.is_carrying() and fog.placed_parts() == 1 and fog.get_bond() == 0 and fog._child.position.is_equal_approx(child_at), "a piece locks to the bench and the child stays put")
	_assemble_fog_gift(fog)
	_check(fog.get_bond() == 1 and fog.is_camp() and fog.get_level() == 1 and not fog.is_carrying(), "giving the teddy raises the bond and stays in the refuge")
	_check(fog._gift.name == "Bear" and fog._gift.get_parent() == fog._child and fog._parts[0].get_parent() == fog._refuge, "the child receives the teddy, not the loose pieces")
	_check(fog.status().contains("Vínculo 1/3"), "the refuge status shows the new bond: %s" % fog.status())
	_leave_fog_camp(fog)
	_check(not fog.is_camp() and fog.get_level() == 2 and fog.get_bond() == 1, "leaving the camp starts the next level with the bond")
	_check(fog.get_active_shadows() == 5, "level 2 has more shadows than level 1 even with bond")
	_check(fog.get_fog_density() < 0.105, "bond thins level 2 fog below its baseline %.3f" % fog.get_fog_density())
	_check(fog.get_shadow_reach() < 0.74, "bond shortens the shadow reach")
	_check(fog.get_child_follow().z < 0.78, "bond pulls the child closer")
	_reach_fog_lamp(fog)
	_check(fog.is_camp() and fog.status().contains("Arma el carro 0/3"), "the next refuge builds a toy car: %s" % fog.status())
	_leave_fog_camp(fog)
	_check(fog.get_level() == 3 and fog.get_bond() == 1 and fog.get_active_shadows() == 7, "level 3 adds shadows on top of the bond")
	fog.start(screen._camera)
	_check(fog.get_bond() == 0 and fog.get_level() == 1 and fog.get_active_shadows() == 3 and not fog.is_camp(), "restarting clears the bond")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_fog_catch() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	picker.select(3)
	screen.set_session_active(true)
	var fog = screen._fog_game
	_fog_pin_chase(fog)
	fog._woman.position = Vector3(0.0, 0.0, -3.4)
	fog._child.position = Vector3(0.3, 0.0, -2.6)
	var caught_straight := false
	for _i in 50:
		if fog.is_caught():
			caught_straight = true
			break
		fog.step(0.04, Vector2(0, -1))
	_check(caught_straight, "walking straight down the lane gets you grabbed")
	fog.start(screen._camera)
	_fog_pin_chase(fog)
	fog._woman.position = Vector3(2.2, 0.0, -3.4)
	fog._child.position = Vector3(2.2, 0.0, -2.6)
	var slipped := false
	for _i in 24:
		if fog.is_caught():
			break
		fog.step(0.04, Vector2(0, -1))
		if fog._woman.position.z < fog._shadow_z(0) - 1.1:
			slipped = true
			break
	_check(slipped and not fog.is_caught(), "holding the edge of the path clears the first shadow")
	fog.start(screen._camera)
	_fog_pin_chase(fog)
	var lane: float = fog._shadow_z(0)
	fog._woman.position = Vector3(0.0, 0.0, lane)
	fog._child.position = Vector3(0.25, 0.0, lane + 0.3)
	fog._shadows[0].position = Vector3(0.0, 0.0, lane)
	fog.step(0.016, Vector2.ZERO)
	_check(fog.is_caught() and fog._tries == 1 and fog.status().contains("agarra"), "a touch starts the swallow")
	for _i in 10:
		fog.step(0.04, Vector2(0, -1))
	_check(fog.is_caught() and fog._woman.scale.x < 0.7 and fog._shadows[0].scale.x > 1.25, "the shadow swells and the woman shrinks into it")
	for _i in 40:
		if not fog.is_caught():
			break
		fog.step(0.04, Vector2.ZERO)
	_check(not fog.is_caught() and is_equal_approx(fog._woman.position.z, 0.0) and is_equal_approx(fog._woman.scale.x, 1.0), "the swallow ends back at the start")
	fog.start(screen._camera)
	_fog_pin_chase(fog)
	_check(not _fog_sidestep_clears(fog, 1.05), "without bond a shallow sidestep is still a grab")
	fog.start(screen._camera)
	_fog_pin_chase(fog)
	fog._bond = 3
	fog._apply_level()
	_check(fog.get_shadow_chase() <= 0.46 and fog.get_shadow_reach() < 0.4, "full bond cuts the chase and the reach")
	_check(_fog_sidestep_clears(fog, 1.05), "full bond lets that same sidestep through")
	_check(_fog_habit_splits(fog), "each run gives every shadow chase or a random drift, and both show up")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


## The dodge checks need chasers. A fresh run may have rolled wanderers.
## Packed arrays copy on read, so the edited buffer has to be written back.
func _fog_pin_chase(fog: Node3D) -> void:
	var roam: PackedByteArray = fog._shadow_roam
	for i in roam.size():
		roam[i] = 0
	fog._shadow_roam = roam


## A wanderer walks to its own mark. A chaser walks to the woman. Both stay on the lane.
func _fog_habit_splits(fog: Node3D) -> bool:
	var saw_chase := false
	var saw_roam := false
	for _n in 24:
		fog._roll_shadow_habits()
		for i in fog._shadows.size():
			var habit: int = fog._shadow_roam[i]
			if habit != 0 and habit != 1:
				return false
			if habit == 0:
				saw_chase = true
			else:
				saw_roam = true
	if not saw_chase or not saw_roam:
		return false
	fog._bond = 0
	fog._apply_level()
	fog._woman.position = Vector3(2.0, 0.0, -3.4)
	fog._child.position = Vector3(2.0, 0.0, -2.6)
	var roam: PackedByteArray = fog._shadow_roam
	var aim: PackedFloat32Array = fog._shadow_aim
	var mark: PackedFloat32Array = fog._shadow_mark
	roam[0] = 1
	aim[0] = 0.0
	mark[0] = -2.0
	fog._shadow_roam = roam
	fog._shadow_aim = aim
	fog._shadow_mark = mark
	for _i in 8:
		fog.step(0.04, Vector2.ZERO)
	if fog._shadow_aim[0] >= -0.25:
		return false
	roam = fog._shadow_roam
	aim = fog._shadow_aim
	roam[0] = 0
	aim[0] = 0.0
	fog._shadow_roam = roam
	fog._shadow_aim = aim
	for _i in 8:
		fog.step(0.04, Vector2.ZERO)
	return fog._shadow_aim[0] > 0.25


## Walks forward from a fixed offset. True when both pass the first shadow.
func _fog_sidestep_clears(fog: Node3D, x: float) -> bool:
	fog._woman.position = Vector3(x, 0.0, -3.4)
	fog._child.position = Vector3(x, 0.0, -2.7)
	var lane: float = fog._shadow_z(0)
	for _i in 36:
		if fog.is_caught():
			return false
		fog.step(0.04, Vector2(0, -1))
		if fog._woman.position.z < lane - 1.2 and fog._child.position.z < lane - 0.3:
			return true
	return false


func _reach_fog_lamp(fog: Node3D) -> void:
	fog._woman.position = Vector3(0, 0, -26.9)
	fog._child.position = Vector3(0.4, 0, -25.9)
	fog.step(0.016, Vector2.ZERO)


func _leave_fog_camp(fog: Node3D) -> void:
	if not fog.is_camp():
		return
	fog._woman.position = fog.refuge_exit()
	fog.step(0.016, Vector2.ZERO)


## Fits every piece on the bench, then carries the finished toy to the child.
func _assemble_fog_gift(fog: Node3D) -> void:
	for slot in 3:
		fog._woman.position = fog.part_position(slot)
		fog.step(0.0, Vector2.ZERO)
	fog._woman.position = fog.gift_position()
	fog.step(0.0, Vector2.ZERO)
	fog._woman.position = fog._child.position
	fog.step(0.0, Vector2.ZERO)


func _force_fog_exit(fog: Node3D) -> void:
	_reach_fog_lamp(fog)
	_leave_fog_camp(fog)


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
