class_name BuildPacer
extends RefCounted
## Spreads a long build over several drawn frames, so the loading screen keeps moving.
##
## The world is built on the main thread: while it works nothing is drawn, and the
## loading animation froze for seconds. Long builders call `await BuildPacer.breathe()`
## between pieces. While a paced build is open ([method begin] to [method end]) that call
## gives a frame back once the build has used its share of it. Otherwise it returns at
## once without suspending, so the same code still builds everything in a single call
## (tests, the benchmark, the editor playgrounds).

## Work done before a frame is given back, in microseconds.
const BUDGET_USEC := 24000

static var _tree: SceneTree = null
static var _since := 0


static func begin(tree: SceneTree) -> void:
	_tree = tree
	_since = Time.get_ticks_usec()


static func end() -> void:
	_tree = null


static func is_pacing() -> bool:
	return _tree != null


static func breathe() -> void:
	if _tree == null or Time.get_ticks_usec() - _since < BUDGET_USEC:
		return
	await _tree.process_frame
	_since = Time.get_ticks_usec()


## Runs a build that must be whole when this call returns, even during a paced one.
static func at_once(build: Callable) -> void:
	var tree := _tree
	_tree = null
	build.call()
	_tree = tree
