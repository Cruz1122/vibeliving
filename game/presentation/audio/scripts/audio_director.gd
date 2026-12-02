extends Node
## Plays the game's sounds (#185, #25). It never decides anything: a sound plays only
## when a method below is called or a bound signal arrives (AUD-004), so there is no
## feedback without its cause. R1 instances audio_director.tscn once (no autoload),
## calls bind_* with the scenes it composes and forwards the volume preferences.
## Contract: README.md of this folder (proposed).

const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")

## A cue was played (after the action that caused it). For logs and tests.
signal cue_played(cue: StringName)

## Metres walked per footstep. # PROVISIONAL (R5: step length; R1 sends the distance)
@export var step_distance: float = 0.75
## Voices a cue can play at once. # PROVISIONAL (R5: mix)
@export var max_polyphony: int = 4
## On meeting_finished of El Aserrador, play the victory when hits > misses (GDD 1.1.0
## p. 18-19: normal wins with 2 of 3, recovery with 3 of 5). Off: R1 calls
## play_meeting_result with R2's verdict. # PROVISIONAL (R2: who wins a meeting)
@export var sawing_result_by_majority: bool = true

var _players: Dictionary[StringName, Array] = {}   # cue -> Array[AudioStreamPlayer]
var _next_variant: Dictionary[StringName, int] = {}
var _play_counts: Dictionary[StringName, int] = {}
var _last_cue: StringName = &""
var _notifications_muted: bool = false
var _walked: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # clicks in the pause menu still sound
	AudioBuses.ensure_buses()
	for cue: StringName in AudioCatalog.CUES:
		var entry: Dictionary = AudioCatalog.CUES[cue]
		var list: Array = []
		for path in AudioCatalog.cue_paths(cue):
			var player := AudioStreamPlayer.new()
			player.name = "%s_%d" % [cue, list.size() + 1]
			player.stream = load(path)
			player.bus = entry["bus"]
			player.volume_db = entry["gain_db"]
			player.max_polyphony = max_polyphony
			add_child(player)
			list.append(player)
		_players[cue] = list
		_next_variant[cue] = 0
		_play_counts[cue] = 0


# ---------------------------------------------------------------- sound effects

## Plays [param cue]. False (and nothing plays) for an unknown cue, or for the Crews
## notification while notifications are muted.
func play_cue(cue: StringName) -> bool:
	if not _players.has(cue):
		push_warning("AudioDirector: unknown cue '%s'." % cue)
		return false
	if cue == &"notification" and _notifications_muted:
		return false
	var list: Array = _players[cue]
	var index: int = _next_variant[cue]
	_next_variant[cue] = (index + 1) % list.size()
	(list[index] as AudioStreamPlayer).play()
	_play_counts[cue] += 1
	_last_cue = cue
	cue_played.emit(cue)
	return true


func has_cue(cue: StringName) -> bool:
	return AudioCatalog.CUES.has(cue)


## Every known cue, in catalog order.
func get_cue_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(AudioCatalog.CUES.keys())
	return out


## Bus a cue plays on (&"" if unknown).
func get_cue_bus(cue: StringName) -> StringName:
	return AudioCatalog.CUES[cue]["bus"] if AudioCatalog.CUES.has(cue) else &""


## The players of a cue (one per variant). Read-only use (tests).
func get_cue_players(cue: StringName) -> Array:
	return _players.get(cue, []).duplicate()


## Times a cue played since the scene started (tests, playground).
func get_play_count(cue: StringName) -> int:
	return _play_counts.get(cue, 0)


func get_last_cue() -> StringName:
	return _last_cue


## Crews notifications off (the phone's mute, decided by R1/R2). Other sounds go on.
func set_notifications_muted(muted: bool) -> void:
	_notifications_muted = muted


func is_notifications_muted() -> bool:
	return _notifications_muted


## R1 sends the distance the avatar walked since the last call (metres, >= 0). A step
## sounds each step_distance metres. Standing still or a jump without moving: silence.
func notify_walked(distance: float) -> void:
	if is_nan(distance) or distance <= 0.0 or step_distance <= 0.0:
		return
	_walked += distance
	while _walked >= step_distance:
		_walked -= step_distance
		play_cue(&"step")


## Forgets the partial step (after a teleport, a door or sitting down).
func reset_steps() -> void:
	_walked = 0.0


## The avatar used something of [param interaction_kind] (#44). Sits for workstations and
## seats, the use sound for objects. Kinds without a sound: false, silence.
func play_interaction(interaction_kind: StringName) -> bool:
	if not AudioCatalog.INTERACTION_CUES.has(interaction_kind):
		return false
	return play_cue(AudioCatalog.INTERACTION_CUES[interaction_kind])


## A purchase was answered by R2: the register when accepted, the error notice when not.
## Call it with shop.show_purchase_result, never on the purchase_requested intent.
func play_purchase_result(accepted: bool) -> bool:
	return play_cue(&"purchase" if accepted else &"ui_error")


## El Aserrador meeting result decided by R2.
func play_meeting_result(won: bool) -> bool:
	return play_cue(&"saw_victory" if won else &"saw_defeat")


# ---------------------------------------------------------------- volumes (stub of #153)

## Linear 0.0-1.0 per channel: master, music, ambience, sfx, crews, voices. Returns the
## channels applied. Unknown channels and NaN are skipped with a warning.
func apply_volumes(volumes: Dictionary) -> int:
	var applied: int = 0
	for channel in volumes:
		if AudioBuses.set_channel_volume(StringName(channel), float(volumes[channel])):
			applied += 1
	return applied


## Same as one entry of apply_volumes. Connect options_menu.volume_change_requested here.
func set_channel_volume(channel: StringName, value: float) -> bool:
	return AudioBuses.set_channel_volume(channel, value)


func get_channel_volume(channel: StringName) -> float:
	return AudioBuses.get_channel_volume(channel)


# ---------------------------------------------------------------- binding (duck typing)

## Computer screen (#141): feedback_cue_requested(&"hit"/&"miss") plays it and
## attempt_requested plays the button. False when the node has neither signal.
func bind_computer(node: Object) -> bool:
	var bound: bool = _connect(node, &"feedback_cue_requested", _on_computer_cue)
	return _connect(node, &"attempt_requested", _on_attempt) or bound


## El Aserrador (#180): word_resolved plays the cut or the jam; meeting_finished plays the
## result when sawing_result_by_majority is on.
func bind_sawing(node: Object) -> bool:
	var bound: bool = _connect(node, &"word_resolved", _on_word_resolved)
	return _connect(node, &"meeting_finished", _on_meeting_finished) or bound


## FPS controller (#44): interaction_triggered plays play_interaction(kind).
func bind_avatar(node: Object) -> bool:
	return _connect(node, &"interaction_triggered", _on_interaction)


## Every BaseButton under [param root] (included) clicks when pressed. Returns how many
## were bound. Buttons added later need another call.
func bind_buttons(root: Node) -> int:
	var count: int = 0
	if root == null:
		return 0
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is BaseButton and _connect(node, &"pressed", _on_button_pressed):
			count += 1
		pending.append_array(node.get_children())
	return count


func _connect(node: Object, signal_name: StringName, callable: Callable) -> bool:
	if node == null or not node.has_signal(signal_name):
		return false
	if not node.is_connected(signal_name, callable):
		node.connect(signal_name, callable)
	return true


func _on_computer_cue(cue: StringName) -> void:
	play_cue(cue)


func _on_attempt(_indicator_position: float) -> void:
	play_cue(&"button_press")


func _on_word_resolved(_meeting_id: StringName, _line_index: int, hit: bool) -> void:
	play_cue(&"saw_cut" if hit else &"saw_jam")


func _on_meeting_finished(_meeting_id: StringName, hits: int, misses: int) -> void:
	if sawing_result_by_majority:
		play_meeting_result(hits > misses)


func _on_interaction(_interactable_id: StringName, interaction_kind: StringName, _target: Node) -> void:
	play_interaction(interaction_kind)


func _on_button_pressed() -> void:
	play_cue(&"ui_click")
