extends SceneTree
## Headless regression test for Taco Express (the self-contained Taco Runner
## overhaul). Covers the API contract, lane switching, jump over a low barrier,
## slide under a high barrier, full-blocker collision, coins and score, shield,
## restart, camera placement, speed ramp and a no-allocation step loop.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_taco_subway_runner.gd

const Runner := preload("res://game/presentation/hud/arcade/taco_subway_runner.gd")
const DT := 1.0 / 60.0
const COUNTDOWN := 3.05

var _failures: int = 0
var _checks: int = 0
var _viewport: SubViewport
var _camera: Camera3D
var _runner: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "TestViewport"
	_viewport.size = Vector2i(640, 360)
	_viewport.own_world_3d = true
	root.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.name = "TestCamera"
	_camera.current = true
	_viewport.add_child(_camera)
	_runner = Runner.new()
	_runner.name = "Runner"
	_viewport.add_child(_runner)
	await process_frame
	_test_metadata_and_countdown()
	_test_lane_switch()
	_test_direction_axis()
	_test_jump_over_low_barrier()
	_test_slide_under_high_barrier()
	_test_full_blocker_collision()
	_test_restart()
	_test_coins_and_score()
	_test_shield()
	_test_speed_ramp()
	_test_camera()
	_test_camera_restored_on_stop()
	_test_fixed_step_fps_independence()
	_test_fresh_rng_per_run()
	_test_coin_pool_pressure()
	_test_no_per_frame_allocations()
	_runner.stop()
	_viewport.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS test_taco_subway_runner (%d checks)" % _checks)
	else:
		print("FAIL test_taco_subway_runner (%d/%d checks failed)" % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _test_metadata_and_countdown() -> void:
	var meta: Dictionary = _runner.get_menu_data()
	_check(str(meta.get("title", "")) == "Taco Express", "menu metadata has the Taco Express title")
	_check(str(meta.get("icon", "")) == "taco_commute", "menu metadata has a unique icon key")
	_check(str(meta.get("tagline", "")).length() > 12, "menu metadata has a satirical tagline")
	var credits: Array = meta.get("credits", [])
	_check(credits.size() >= 4, "menu metadata has credits lines (%d)" % credits.size())
	_check(str(meta.get("controls", "")).contains("carril"), "menu metadata documents the lane control")
	_runner.start(_camera)
	_check(int(_runner.get_phase()) == Runner.PHASE_COUNTDOWN, "start() enters the countdown")
	_check(float(_runner.get_countdown()) > 2.5, "countdown starts near 3 seconds")
	_check(str(_runner.status()).contains("Prepárate"), "countdown status is explicit")
	_advance(COUNTDOWN)
	_check(int(_runner.get_phase()) == Runner.PHASE_RUNNING, "countdown ends in the running phase")
	_check(str(_runner.status()).contains("m"), "running status reports distance")


func _test_lane_switch() -> void:
	_restart_running()
	_check(int(_runner.get_lane()) == 1, "a run starts in the centre lane")
	_runner.change_lane(-1)
	_advance(0.4)
	_check(int(_runner.get_lane()) == 0, "change_lane(-1) reaches the left lane")
	_check(absf(float(_runner.get_player_x()) + 2.4) < 0.06, "the taco interpolates to the left lane")
	_runner.change_lane(-1)
	_advance(0.3)
	_check(int(_runner.get_lane()) == 0, "the left lane clamps instead of wrapping")
	_runner.change_lane(1)
	_advance(0.35)
	_runner.change_lane(1)
	_advance(0.35)
	_check(int(_runner.get_lane()) == 2, "two right switches reach the right lane")
	_runner.change_lane(1)
	_advance(0.3)
	_check(int(_runner.get_lane()) == 2, "the right lane clamps instead of wrapping")


func _test_direction_axis() -> void:
	_restart_running()
	_runner.step(DT, Vector2(-1.0, 0.0))
	_advance(0.35)
	_check(int(_runner.get_lane()) == 0, "step(direction) maps the left axis to a lane change")
	for index in 30:
		_runner.step(DT, Vector2(-1.0, 0.0))
	_check(int(_runner.get_lane()) == 0, "a held axis latches and does not wrap")
	for index in 10:
		_runner.step(DT, Vector2.ZERO)
	_runner.step(DT, Vector2(1.0, 0.0))
	_advance(0.35)
	_check(int(_runner.get_lane()) == 1, "the axis must return to centre before the next lane change")


func _test_jump_over_low_barrier() -> void:
	_restart_running()
	_runner.clear_world()
	var combo_before := int(_runner.get_combo())
	var slot: int = _runner.spawn_obstacle(Runner.KIND_LOW, 1, -6.0)
	_runner.jump()
	_advance(1.2)
	_check(not bool(_runner.is_game_over()), "jump clears the low barrier")
	_check(not bool(_runner.is_obstacle_active(slot)), "the cleared low barrier leaves the pool")
	_check(int(_runner.get_combo()) > combo_before, "clearing an obstacle raises the combo")
	_check(int(_runner.get_near_misses()) >= 1, "a last-moment jump records a near miss")


func _test_slide_under_high_barrier() -> void:
	_restart_running()
	_runner.clear_world()
	_runner.slide()
	_check(bool(_runner.is_sliding()), "slide() starts a slide")
	var slot: int = _runner.spawn_obstacle(Runner.KIND_HIGH, 1, -5.0)
	_advance(0.9)
	_check(not bool(_runner.is_game_over()), "slide clears the high barrier")
	_check(not bool(_runner.is_obstacle_active(slot)), "the cleared high barrier leaves the pool")


func _test_full_blocker_collision() -> void:
	_restart_running()
	_runner.clear_world()
	_runner.jump()
	_advance(0.12)
	_runner.spawn_obstacle(Runner.KIND_FULL, 1, -3.0)
	_advance(0.7)
	_check(bool(_runner.is_game_over()), "a full blocker in the current lane ends the run")
	_check(float(_runner.get_height()) == 0.0, "a mid-air crash puts the taco back on the ground")
	_check(str(_runner.status()).contains("R reintentar"), "game over status offers restart")
	_check(int(_runner.get_best()) >= int(_runner.get_score()), "game over stores the best score")


func _test_restart() -> void:
	_runner.restart()
	_check(not bool(_runner.is_game_over()), "restart clears the game-over state")
	_check(int(_runner.get_phase()) == Runner.PHASE_COUNTDOWN, "restart returns to the countdown")
	_check(int(_runner.get_distance_m()) == 0, "restart resets the distance")
	_check(int(_runner.get_coins()) == 0, "restart resets the coins")
	_check(int(_runner.get_score()) == 0, "restart resets the score")
	_check(int(_runner.get_lane()) == 1, "restart returns to the centre lane")
	_check(int(_runner.get_combo()) == 0, "restart clears the combo")
	var active := 0
	for index in int(_runner.get_obstacle_count()):
		if bool(_runner.is_obstacle_active(index)):
			active += 1
	_check(active == 0, "restart clears active obstacles")
	_advance(COUNTDOWN)
	_check(int(_runner.get_phase()) == Runner.PHASE_RUNNING, "a restarted run reaches the running phase")
	_check(int(_runner.get_distance()) >= 0, "distance is a non-negative float")
	_check(not bool(_runner.is_game_over()), "the restarted run is playable")


func _test_coins_and_score() -> void:
	_restart_running()
	_runner.clear_world()
	var score_before := int(_runner.get_score())
	_runner.spawn_coin(1, -4.0, 0.95)
	_advance(0.6)
	_check(int(_runner.get_coins()) == 1, "a coin in the lane is collected")
	_check(int(_runner.get_score()) >= score_before + Runner.COIN_VALUE, "collecting a coin raises the score")
	_check(float(_runner.get_distance()) > 0.0, "distance advances with time")


func _test_shield() -> void:
	_restart_running()
	_runner.clear_world()
	_runner.spawn_shield(1, -3.0)
	_advance(0.5)
	_check(bool(_runner.has_shield()), "a shield pickup activates the shield")
	_runner.spawn_obstacle(Runner.KIND_FULL, 1, -3.0)
	_advance(0.6)
	_check(not bool(_runner.is_game_over()), "the shield absorbs one full-blocker hit")
	_check(not bool(_runner.has_shield()), "the shield is consumed by the hit")


func _test_speed_ramp() -> void:
	_restart_running()
	_runner.clear_world()
	var start_speed := float(_runner.get_speed())
	_runner.set("distance", 500.0)
	_advance(0.2)
	_check(float(_runner.get_speed()) > start_speed + 5.0, "speed ramps up with the distance")


func _test_camera() -> void:
	_restart_running()
	_runner.change_lane(-1)
	_advance(1.0)
	var position: Vector3 = _camera.global_position
	_check(position.z > 6.0, "the camera stays behind the taco (z=%.2f)" % position.z)
	_check(position.y > 3.0, "the camera stays above the track (y=%.2f)" % position.y)
	_check(position.x < -0.35, "the camera follows the taco into the left lane (x=%.2f)" % position.x)
	_check(position.is_finite(), "camera position is finite")
	_check(position.distance_to(Vector3(_runner.get_player_x(), 0.0, 0.0)) > 6.0,
		"the camera keeps a safe distance from the taco")
	_runner.change_lane(1)
	_advance(0.35)
	_runner.change_lane(1)
	_advance(1.0)
	var right_position: Vector3 = _camera.global_position
	_check(right_position.x > 0.35, "the camera follows the taco into the right lane (x=%.2f)" % right_position.x)
	var previous := right_position
	var max_step := 0.0
	for index in 40:
		_runner.change_lane(1 if index == 5 else -1)
		_runner.step(DT, Vector2.ZERO)
		var current: Vector3 = _camera.global_position
		max_step = maxf(max_step, current.distance_to(previous))
		previous = current
	_check(max_step < 0.35, "the camera moves smoothly (max frame step %.3f)" % max_step)


func _test_camera_restored_on_stop() -> void:
	_runner.stop()
	var custom_env := Environment.new()
	var original_transform := Transform3D(
		Basis(Vector3.UP, 0.35),
		Vector3(3.2, 2.1, 11.4)
	)
	_camera.environment = custom_env
	_camera.fov = 47.0
	_camera.near = 0.25
	_camera.far = 310.0
	_camera.transform = original_transform
	_runner.start(_camera)
	_advance(0.2)
	_runner.restart()
	_advance(0.2)
	_runner.stop()
	_check(_camera.environment == custom_env, "stop() restores the caller's camera environment")
	_check(is_equal_approx(_camera.fov, 47.0), "stop() restores camera fov (got %.2f)" % _camera.fov)
	_check(is_equal_approx(_camera.near, 0.25), "stop() restores camera near (got %.3f)" % _camera.near)
	_check(is_equal_approx(_camera.far, 310.0), "stop() restores camera far (got %.2f)" % _camera.far)
	_check(_camera.transform.is_equal_approx(original_transform),
		"stop() restores camera transform across start/restart/stop")
	_camera.environment = null


func _test_fixed_step_fps_independence() -> void:
	var results: Array[Dictionary] = []
	for fps: int in [60, 30, 15]:
		_runner.stop()
		_runner.set_seed(Runner.DEFAULT_SEED)
		_runner.start(_camera)
		var frame_dt := 1.0 / float(fps)
		# 3.0s countdown + 1.0s running = 4.0s exact elapsed time.
		for _tick in fps * 3:
			_runner.step(frame_dt, Vector2.ZERO)
		var phase_after_countdown := int(_runner.get_phase())
		var obs_slot: int = _runner.spawn_obstacle(Runner.KIND_LOW, 0, -40.0)
		for _tick in fps:
			_runner.step(frame_dt, Vector2.ZERO)
		var active_obs: Array[float] = []
		for i in int(_runner.get_obstacle_count()):
			if bool(_runner.is_obstacle_active(i)):
				active_obs.append(float(_runner.get_obstacle_z(i)))
		results.append({
			"fps": fps,
			"phase_after_countdown": phase_after_countdown,
			"phase": int(_runner.get_phase()),
			"distance": float(_runner.get_distance()),
			"obs_z": float(_runner.get_obstacle_z(obs_slot)),
			"active_obs": active_obs,
		})
	var ref: Dictionary = results[0]
	_check(ref["phase_after_countdown"] == Runner.PHASE_RUNNING,
		"60 FPS finishes countdown after 3.0s")
	for idx in [1, 2]:
		var cur: Dictionary = results[idx]
		var fps := int(cur["fps"])
		_check(cur["phase_after_countdown"] == ref["phase_after_countdown"],
			"%d FPS finishes countdown in the same elapsed time as 60 FPS" % fps)
		_check(absf(float(cur["distance"]) - float(ref["distance"])) < 0.01,
			"%d FPS distance matches 60 FPS (%.4f vs %.4f)" % [fps, float(cur["distance"]), float(ref["distance"])])
		_check(absf(float(cur["obs_z"]) - float(ref["obs_z"])) < 0.01,
			"%d FPS obstacle Z matches 60 FPS (%.4f vs %.4f)" % [fps, float(cur["obs_z"]), float(ref["obs_z"])])
		_check((cur["active_obs"] as Array).size() == (ref["active_obs"] as Array).size(),
			"%d FPS active obstacle count matches 60 FPS (%d vs %d)" % [
				fps, (cur["active_obs"] as Array).size(), (ref["active_obs"] as Array).size()])
	# Stall cap: a 5.0s hitch must be bounded, not teleport 5s down the track.
	_restart_running()
	_runner.clear_world()
	_runner.step(5.0, Vector2.ZERO)
	_check(float(_runner.get_distance()) < 10.0,
		"stall cap bounds a 5.0s hitch (distance=%.2f)" % float(_runner.get_distance()))


func _test_fresh_rng_per_run() -> void:
	var fresh_a := Runner.new()
	fresh_a.name = "FreshRngRunnerA"
	_viewport.add_child(fresh_a)
	var fresh_b := Runner.new()
	fresh_b.name = "FreshRngRunnerB"
	_viewport.add_child(fresh_b)
	fresh_a.start(_camera)
	var seq_a: Array[int] = []
	for _i in 16:
		seq_a.append(int(fresh_a._pick_pattern()))
	fresh_a.stop()
	fresh_b.start(_camera)
	var seq_b: Array[int] = []
	for _i in 16:
		seq_b.append(int(fresh_b._pick_pattern()))
	_check(seq_a != seq_b, "two unseeded Taco Express runs produce different courses")
	fresh_b.set_seed(777777)
	fresh_b.start(_camera)
	var det_a: Array[int] = []
	for _i in 16:
		det_a.append(int(fresh_b._pick_pattern()))
	fresh_b.restart()
	var det_b: Array[int] = []
	for _i in 16:
		det_b.append(int(fresh_b._pick_pattern()))
	_check(det_a == det_b, "set_seed() keeps Taco Express deterministic across start()/restart()")
	fresh_b.stop()
	fresh_a.free()
	fresh_b.free()


func _test_coin_pool_pressure() -> void:
	_restart_running()
	_runner.clear_world()
	# Four simultaneous rows at peak (4 stream + 3 low-lane arc = 7 coins/row = 28 coins).
	var drops := 0
	for row in 4:
		var base_z := Runner.SPAWN_Z + float(row) * 16.0
		for i in 4:
			if int(_runner.spawn_coin(0, base_z + 2.4 + float(i) * 2.5, 0.95)) < 0:
				drops += 1
		for i in 3:
			if int(_runner.spawn_coin(2, base_z + 1.2 + float(i) * 2.0, 1.55)) < 0:
				drops += 1
	_check(drops == 0, "coin pool holds four peak rows (28 coins) without silent drops (drops=%d)" % drops)


func _test_no_per_frame_allocations() -> void:
	_restart_running()
	_runner.sound_enabled = false
	_runner.clear_world()
	for index in 30:
		_runner.step(DT, Vector2.ZERO)
	var objects_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var children_before := _runner.get_child_count()
	for index in 240:
		if index % 23 == 0:
			_runner.jump()
		if index % 31 == 0:
			_runner.slide()
		if index % 47 == 0:
			_runner.change_lane(-1)
		elif index % 59 == 0:
			_runner.change_lane(1)
		_runner.step(DT, Vector2.ZERO)
	_runner.sound_enabled = true
	_check(_runner.get_child_count() == children_before, "step() creates no child nodes")
	_check(int(Performance.get_monitor(Performance.OBJECT_COUNT)) == objects_before,
		"step() creates no objects (%d -> %d)" % [objects_before, int(Performance.get_monitor(Performance.OBJECT_COUNT))])


# --- Helpers ----------------------------------------------------------------------


func _restart_running() -> void:
	_runner.restart()
	_advance(COUNTDOWN)
	_runner.clear_world()


func _advance(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.0:
		var delta := minf(DT, remaining)
		_runner.step(delta, Vector2.ZERO)
		remaining -= delta


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_failures += 1
	print("FAIL: " + message)
