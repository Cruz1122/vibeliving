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


func _init() -> void:
	add_child(clock)
	add_child(save_service)
	save_service.register_provider(CLOCK_SECTION, clock)
	# Deferred so the save runs after every listener has processed the day
	# change (SAV-001), in whatever order the listeners were connected.
	clock.day_changed.connect(save_service.save_now.unbind(1), CONNECT_DEFERRED)
