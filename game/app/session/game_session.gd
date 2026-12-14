class_name GameSession
extends Node
## One game session: the clock (#109), the save (#111), and the wiring between
## them. A new game or a Continue uses a new instance.
##
## Modules with state join the save through `save_service.register_provider()`.
## Contracts: `docs/contracts/core_clock.md`, `docs/contracts/core_save.md`.

const CLOCK_SECTION: StringName = &"clock"

var clock: GameClock = GameClock.new()
var save_service: SaveService = SaveService.new()
var _autosave_pending := false


func _init() -> void:
	add_child(clock)
	add_child(save_service)
	save_service.register_provider(CLOCK_SECTION, clock)
	# Deferred so the save runs after every listener has processed the day
	# change (SAV-001), in whatever order the listeners were connected.
	clock.day_changed.connect(_mark_autosave_pending.unbind(1))
	clock.day_changed.connect(flush_autosave.unbind(1), CONNECT_DEFERRED)


## Writes the autosave that a day change queued and the frame has not run yet.
## Whoever closes the session calls it first: a session freed in the frame after
## `sleep()` would otherwise lose that day (A05-005). Returns OK when nothing was
## pending, so it is safe to call on every exit.
func flush_autosave() -> Error:
	if not _autosave_pending:
		return OK
	_autosave_pending = false
	return save_service.save_now()


func _mark_autosave_pending() -> void:
	_autosave_pending = true
