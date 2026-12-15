class_name ModelWarmup
extends RefCounted
## Loads model scenes on the loader thread while the world builds (T-233, A22-012).
##
## Furniture and mission models used to load with a blocking `load()` the first
## time they were needed, which hitched a purchase or a mission change in play.
## `request()` queues paths without blocking; `collect()` keeps the scenes that
## finished so they stay cached for the whole session (an unreferenced
## PackedScene drops out of the resource cache and the next `load()` would read
## the file again). A path still loading is joined by any `load()` that needs it.

var _pending: Dictionary[String, bool] = {}
var _held: Dictionary[String, Resource] = {}
## Paths waiting for a blocking load in `collect()` instead of a loader thread.
var _deferred: PackedStringArray = PackedStringArray()
## Loads on the loader thread. Off under the headless dummy renderer (see
## `request()`).
var use_threads: bool = DisplayServer.get_name() != "headless"


## Queues every path that is not requested or held yet. Missing files are skipped.
## Under the headless dummy renderer nothing is queued on a thread: its mesh
## storage is not safe against a loader thread creating meshes while the main
## thread builds the map (the map build crashes), so `collect()` loads there.
func request(paths: PackedStringArray) -> void:
	for path in paths:
		if path.is_empty() or _pending.has(path) or _held.has(path) or _deferred.has(path) \
				or not ResourceLoader.exists(path):
			continue
		if not use_threads:
			_deferred.append(path)
		elif ResourceLoader.load_threaded_request(path) == OK:
			_pending[path] = true


## Takes the scenes that finished loading (and loads the headless ones). Returns
## how many are still in flight. The owner polls during normal processing and
## calls `finish()` before exit.
func collect() -> int:
	for path in _deferred:
		_held[path] = ResourceLoader.load(path)
	_deferred.clear()
	for path: String in _pending.keys():
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_LOADED:
				_held[path] = ResourceLoader.load_threaded_get(path)
				_pending.erase(path)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("Model warm-up could not load %s; it will load on first use." % path)
				_pending.erase(path)
	return _pending.size()


## Completes every queued request before the owner exits. `collect()` is
## non-blocking for threaded loads, so an owner that leaves the tree while a
## request is in flight must explicitly take it to let ResourceLoader finish.
func finish() -> void:
	collect()
	for path: String in _pending.keys():
		var resource := ResourceLoader.load_threaded_get(path)
		if resource != null:
			_held[path] = resource
		else:
			push_warning("Model warm-up could not load %s; it will load on first use." % path)
		_pending.erase(path)
	_deferred.clear()


func pending_count() -> int:
	return _pending.size()


func held_count() -> int:
	return _held.size()


func is_held(path: String) -> bool:
	return _held.has(path)
