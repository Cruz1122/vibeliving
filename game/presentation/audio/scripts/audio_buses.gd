extends RefCounted
## Audio buses and volumes. Stub of R1's player preferences (#153, not merged): it only
## creates the buses that are missing and applies the volumes it is given. Saving and
## loading the preferences stays with R1.
##   const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
##
## Routing: every bus sends to Master, except Crews and Voices, which send to SFX. So every
## sound effect leaves through SFX, and lowering Crews leaves the rest untouched (UIX-015).
## The voice blips have no slider of their own: they follow Efectos, so a player who
## turns Efectos down hears no blips either.
## # PROVISIONAL (R1: final layout of #153; if R1 ships a default_bus_layout with these
## names, nothing is created here)

## Bus name, the bus it sends to. Order matters: a bus can only send to an earlier one.
const BUSES: Array[Array] = [
	[&"Music", &"Master"],
	[&"Ambience", &"Master"],
	[&"SFX", &"Master"],
	[&"Crews", &"SFX"],
	[&"Voices", &"SFX"],
]

## Channel of the options menu (#177 emits master, music, sfx, crews) -> bus.
## voices has no slider (it follows sfx through its send) and stays at 1.0 unless R1 sends it.
const CHANNEL_BUSES: Dictionary[StringName, StringName] = {
	&"master": &"Master",
	&"music": &"Music",
	&"ambience": &"Ambience",
	&"sfx": &"SFX",
	&"crews": &"Crews",
	&"voices": &"Voices",
}


## Creates the buses of BUSES that do not exist yet and sets their sends. Idempotent.
static func ensure_buses() -> void:
	for entry in BUSES:
		var bus_name: StringName = entry[0]
		var index: int = AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
		if AudioServer.get_bus_index(entry[1]) >= 0:
			AudioServer.set_bus_send(index, entry[1])


## True when every bus of BUSES exists.
static func has_all_buses() -> bool:
	for entry in BUSES:
		if AudioServer.get_bus_index(entry[0]) < 0:
			return false
	return true


## Sets a channel to [param value] (linear 0.0-1.0, clamped). 0.0 mutes the bus.
## Unknown channel, missing bus or NaN: warning and false.
static func set_channel_volume(channel: StringName, value: float) -> bool:
	if not CHANNEL_BUSES.has(channel):
		push_warning("AudioBuses: unknown channel '%s'." % channel)
		return false
	if is_nan(value):
		push_warning("AudioBuses: NaN volume for '%s' ignored." % channel)
		return false
	var index: int = AudioServer.get_bus_index(CHANNEL_BUSES[channel])
	if index < 0:
		push_warning("AudioBuses: bus '%s' does not exist." % CHANNEL_BUSES[channel])
		return false
	var v: float = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(index, v <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(v, 0.0001)))
	return true


## Linear volume of a channel (1.0 when the bus is missing; 0.0 when muted).
static func get_channel_volume(channel: StringName) -> float:
	if not CHANNEL_BUSES.has(channel):
		return 1.0
	var index: int = AudioServer.get_bus_index(CHANNEL_BUSES[channel])
	if index < 0:
		return 1.0
	if AudioServer.is_bus_mute(index):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


## True when [param bus] is [param target] or sends to it, directly or through others.
static func bus_reaches(bus: StringName, target: StringName) -> bool:
	var current: StringName = bus
	for _i in AudioServer.bus_count:
		if current == target:
			return true
		var index: int = AudioServer.get_bus_index(current)
		if index <= 0:
			return false
		current = AudioServer.get_bus_send(index)
	return false
