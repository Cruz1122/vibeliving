extends SceneTree
## Public-behavior smoke test for Pulso Verde: a deterministic kiting bot must
## clear the five themed waves and their bosses. The bot uses the same public
## step/jump/attack API the TV uses; only the enemy positions are read to decide
## where to flee and when to swing.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arena_playthrough.gd

const Arena := preload("res://game/presentation/hud/arcade/waste_arena_iso.gd")
const SEED := 3
const MAX_SIM_SECONDS := 180.0
const DT := 1.0 / 60.0
const SWING_RANGE := 1.55
const SWING_RANGE_SQ := SWING_RANGE * SWING_RANGE
const DANGER_RANGE_SQ := 0.9 * 0.9
const BOSS_DANGER_SQ := 1.2 * 1.2
const BOSS_SWING_SQ := 1.75 * 1.75


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	root.add_child(viewport)
	var arena := Arena.new()
	viewport.add_child(arena)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.current = true
	arena._rng.seed = SEED
	arena.start(camera)
	var elapsed := 0.0
	while elapsed < MAX_SIM_SECONDS:
		var nearest := _nearest_enemy(arena)
		var distance := 1.0e9
		if nearest >= 0:
			distance = arena._enemy_pos[nearest].distance_squared_to(arena._hero.position)
		var direction := _move_direction(arena, nearest, distance)
		if distance <= DANGER_RANGE_SQ and arena._dash_cooldown <= 0.0:
			arena.jump()
		elif arena.get_health() <= 3 and arena._dash_cooldown <= 0.0 and nearest >= 0:
			arena.jump()
		var can_swing := distance <= SWING_RANGE_SQ
		if nearest >= 0 and arena.get_enemy_kind(nearest) == 3:
			can_swing = distance <= BOSS_SWING_SQ
		if nearest >= 0 and can_swing and arena._attack_timer <= 0.0 and arena._swing_timer <= 0.0:
			arena.attack()
		# Keep backing away along the locked aim so the arc stays on the foe
		# without standing still inside the pack.
		if arena._swing_timer > 0.0 and nearest >= 0 and not arena._relic_active:
			var away: Vector3 = arena._hero.position - arena._enemy_pos[nearest]
			if away.length_squared() > 0.01:
				away = away.normalized()
				direction = Vector2(away.x, away.z)
		if arena._relic_active:
			var toward: Vector3 = arena._relics[0].position - arena._hero.position
			toward.y = 0.0
			if toward.length_squared() > 0.01:
				toward = toward.normalized()
				direction = Vector2(toward.x, toward.z)
		arena.step(DT, direction)
		elapsed += DT
		if arena.is_victory():
			break
		if not arena.result.is_empty():
			break
	var won := arena.is_victory() and arena.get_level() == 5 and arena.get_health() > 0
	var no_dead_choice := (
		not arena.has_method("is_choosing")
		and not arena.has_method("choose_upgrade")
		and not arena.has_method("get_offer_count")
		and not arena.has_method("get_offer_name")
		and not arena.has_method("get_offer_detail")
		and arena._relics.size() == 1
	)
	if not no_dead_choice:
		print("FAIL: BUG-D7 dead relic choice UI still present in waste_arena_iso.gd")
	print("Pulso Verde playthrough: %s at %.1f s, level %d/5, health %d, theme %s" % [
		"VICTORY" if won else "FAILED", elapsed, arena.get_level(), arena.get_health(), arena.get_theme_name()])
	# Contact kill regression (A11-004): a non-boss enemy destroyed on contact must count toward quota.
	arena.start(camera)
	arena._clear_pools()
	arena._spawn_timer = 1.0e9
	arena._invincible = 0.0
	arena._hero.position = Vector3.ZERO
	var kills_before: int = arena._level_kills
	var grunt_slot: int = arena._spawn_enemy(Vector3(0.1, 0.0, 0.0), 2, 1.0, arena.KIND_GRUNT)
	arena.step(DT, Vector2.ZERO)
	var contact_counted: bool = grunt_slot >= 0 and arena._enemy_active[grunt_slot] == 0 and arena._level_kills == kills_before + 1
	if not contact_counted:
		print("FAIL: non-boss contact destroy did not count toward wave quota (kills %d -> %d)" % [kills_before, arena._level_kills])
	# Caster orb regression (A11-002): an active caster in range fires orbs from the shot pool.
	arena.start(camera)
	arena._clear_pools()
	arena._spawn_timer = 1.0e9
	arena._hero.position = Vector3.ZERO
	arena._spawn_enemy(Vector3(3.6, 0.0, 0.0), 3, 0.0, arena.KIND_CASTER)
	var max_shots := 0
	var shot_moved := false
	var tracked_slot := -1
	var tracked_origin := Vector3.ZERO
	for _frame in 120:
		arena.step(DT, Vector2.ZERO)
		max_shots = maxi(max_shots, arena.get_active_shots())
		if tracked_slot < 0:
			for s in arena.get_shot_cap():
				if arena._shot_active[s] == 1:
					tracked_slot = s
					tracked_origin = arena._shot_pos[s]
					break
		elif arena._shot_active[tracked_slot] == 1 and arena._shot_pos[tracked_slot].distance_to(tracked_origin) > 0.2:
			shot_moved = true
	var caster_fired: bool = max_shots > 0 and shot_moved
	if not caster_fired:
		print("FAIL: active caster did not fire moving orbs (max_shots=%d, moved=%s)" % [max_shots, shot_moved])
	arena.stop()
	viewport.queue_free()
	await create_timer(0.25).timeout
	quit(0 if (won and no_dead_choice and contact_counted and caster_fired) else 1)


func _nearest_enemy(arena: Node3D) -> int:
	var nearest := -1
	var best := 1.0e9
	for index in arena.get_enemy_cap():
		if arena._enemy_active[index] == 0:
			continue
		var distance: float = arena._enemy_pos[index].distance_squared_to(arena._hero.position)
		if distance < best:
			best = distance
			nearest = index
	return nearest


func _move_direction(arena: Node3D, nearest: int, distance: float) -> Vector2:
	if nearest < 0:
		return Vector2.ZERO
	var away: Vector3 = arena._hero.position - arena._enemy_pos[nearest]
	if away.length_squared() <= 0.01:
		return Vector2(1, 0)
	away = away.normalized()
	var tangent := Vector3(-away.z, 0.0, away.x)
	var boss: bool = arena.get_enemy_kind(nearest) == 3
	var danger: float = BOSS_DANGER_SQ if boss else DANGER_RANGE_SQ
	var swing: float = BOSS_SWING_SQ if boss else SWING_RANGE_SQ
	var ready: bool = arena._attack_timer <= 0.0 and arena._swing_timer <= 0.0
	var world := Vector3.ZERO
	if distance < danger or not ready:
		world = (away + tangent * 0.45).normalized()
	elif distance > swing:
		var orbit := 0.7 if boss else 0.55
		world = (-away + tangent * orbit).normalized()
	else:
		world = (tangent * 0.8).normalized()
	return Vector2(world.x, world.z)
