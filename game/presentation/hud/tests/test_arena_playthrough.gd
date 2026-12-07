extends SceneTree
## Public-behavior smoke test for Pulso Verde: a deterministic kiting bot must
## clear the five waves. The bot uses the same public step/jump API the TV uses;
## only the enemy positions are read to decide where to flee.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_arena_playthrough.gd

const Arena := preload("res://game/presentation/hud/arcade/waste_arena_iso.gd")
const SEED := 3
const MAX_SIM_SECONDS := 120.0
const DT := 1.0 / 60.0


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
		var direction := _flee_direction(arena)
		if arena.get_health() <= 3 and arena._dash_cooldown <= 0.0:
			arena.jump()
		arena.step(DT, direction)
		elapsed += DT
		if arena.is_victory():
			break
		if not arena.result.is_empty():
			break
	var won := arena.is_victory() and arena.get_level() == 5 and arena.get_health() > 0
	print("Pulso Verde playthrough: %s at %.1f s, level %d/5, health %d" % [
		"VICTORY" if won else "FAILED", elapsed, arena.get_level(), arena.get_health()])
	arena.stop()
	viewport.queue_free()
	await create_timer(0.25).timeout
	quit(0 if won else 1)


func _flee_direction(arena: Node3D) -> Vector2:
	var nearest := 1.0e9
	var away := Vector3.ZERO
	for index in arena.get_enemy_cap():
		if arena._enemy_active[index] == 0:
			continue
		var distance: float = arena._enemy_pos[index].distance_squared_to(arena._hero.position)
		if distance < nearest:
			nearest = distance
			away = arena._hero.position - arena._enemy_pos[index]
	if away.length_squared() <= 0.01:
		return Vector2.ZERO
	away = away.normalized()
	var tangent := Vector3(-away.z, 0.0, away.x)
	var world := (away + tangent * 0.6).normalized()
	return Vector2(world.x, world.z)
