extends SceneTree
## T-233 follow-up: ModelWarmup on the loader-thread path (the one real players
## use; headless runs normally load synchronously instead). A request that is
## still loading must be taken by a later `collect()`, and a failed one must
## leave `_pending` so the owner can stop polling.
##
## Run: godot --headless --path . -s res://tests/integration/test_model_warmup.gd

const SAMPLE := "res://game/app/session/model_warmup.gd"
const IN_FLIGHT_SAMPLE := "res://game/presentation/hud/arcade/waste_fog_game.gd"
const STALE := "res://tests/integration/never_requested_resource.tscn"
const POLL_LIMIT_FRAMES := 600

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_threaded_requests_are_collected_by_polling()
	_test_exit_finishes_in_flight_requests()
	_test_failed_requests_leave_the_pending_set()
	_test_headless_default_loads_synchronously()
	# Let the loader thread wind down its sub-resources before quitting: quitting while it
	# still works left a stray "Resource file not found" or a hang at exit on CI.
	for frame in 30:
		await process_frame
	if _failures == 0:
		print("PASS test_model_warmup")
	else:
		printerr("FAIL test_model_warmup: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_threaded_requests_are_collected_by_polling() -> void:
	var warmup := ModelWarmup.new()
	warmup.use_threads = true
	warmup.request(PackedStringArray([SAMPLE, "res://missing_for_warmup_test.glb", ""]))
	_check(warmup.pending_count() == 1, "a threaded request is pending until collected (missing and empty paths are skipped)")
	_check(warmup.held_count() == 0, "nothing is held before the first collect")
	var left := warmup.collect()
	var frames := 0
	while left > 0 and frames < POLL_LIMIT_FRAMES:
		await process_frame
		left = warmup.collect()
		frames += 1
	_check(left == 0 and warmup.pending_count() == 0, "polling collect() drains every pending request")
	_check(warmup.is_held(SAMPLE) and warmup.held_count() == 1, "the polled request is held once it finished")


func _test_failed_requests_leave_the_pending_set() -> void:
	var warmup := ModelWarmup.new()
	# A stale path with no loader request exercises the failed-status cleanup branch.
	warmup._pending[STALE] = true
	_check(warmup.collect() == 0, "a failed request stops counting as in flight")
	_check(warmup.pending_count() == 0 and not warmup.is_held(STALE),
		"a failed request is dropped, not held, and not retried forever")


func _test_exit_finishes_in_flight_requests() -> void:
	var warmup := ModelWarmup.new()
	warmup.use_threads = true
	warmup.request(PackedStringArray([IN_FLIGHT_SAMPLE]))
	var status := ResourceLoader.load_threaded_get_status(IN_FLIGHT_SAMPLE)
	_check(status == ResourceLoader.THREAD_LOAD_IN_PROGRESS,
		"the exit-path request is in flight before the owner stops polling")
	warmup.finish()
	_check(warmup.pending_count() == 0 and warmup.is_held(IN_FLIGHT_SAMPLE),
		"finish() takes a threaded request even when the owner stops polling")


func _test_headless_default_loads_synchronously() -> void:
	var warmup := ModelWarmup.new()
	_check(not warmup.use_threads or DisplayServer.get_name() != "headless",
		"the headless dummy renderer never uses the loader thread by default")
	warmup.request(PackedStringArray([SAMPLE]))
	_check(warmup.pending_count() == 0 and warmup.collect() == 0 and warmup.is_held(SAMPLE),
		"the synchronous path holds the scene on the first collect()")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
