extends Node

const CHIPS_OPEN := preload("res://game/world/first_person/sounds/chips_open.wav")
const CHIPS_CRUNCH := preload("res://game/world/first_person/sounds/chips_crunch.wav")
const CAN_SIP := preload("res://game/world/first_person/sounds/speedmin_sip.wav")
const CAN_SWALLOW := preload("res://game/world/first_person/sounds/speedmin_swallow.wav")
const VAPE_DRAW := preload("res://game/world/first_person/sounds/vape_draw.wav")
const VAPE_EXHALE := preload("res://game/world/first_person/sounds/vape_exhale.wav")
const BOX := preload("res://game/world/first_person/sounds/box_set.wav")
const CLICK := preload("res://game/world/first_person/sounds/controller_click.wav")
const SWISH := preload("res://game/world/first_person/sounds/hands_swish.wav")

var _one_shot := AudioStreamPlayer.new()
var _sustain := AudioStreamPlayer.new()
var _animation: StringName
var _cue := 0
var _sip: AudioStreamWAV
var _draw: AudioStreamWAV


func _ready() -> void:
	_one_shot.name = "OneShot"
	_sustain.name = "Sustain"
	add_child(_one_shot)
	add_child(_sustain)
	_sip = _loop(CAN_SIP)
	_draw = _loop(VAPE_DRAW)


func reset() -> void:
	_one_shot.stop()
	_sustain.stop()
	_animation = &""
	_cue = 0


func sync(item: StringName, action: StringName, time: float, held: bool) -> void:
	if action != _animation:
		_animation = action
		_cue = 0
		_sustain.stop()
	if action == &"open" and item == &"potato_chips":
		_once(time, 0.53, CHIPS_OPEN, -9.0)
	if action != &"use":
		return
	if item == &"speedmin" or item.begins_with("vape_"):
		var can := item == &"speedmin"
		if time >= 0.48 and _cue == 0:
			_cue = 1
			_play(_sustain, _sip if can else _draw, -13.0)
		if time >= 0.81 and not held and _cue == 1:
			_cue = 2
			_sustain.stop()
			_play(_one_shot, CAN_SWALLOW if can else VAPE_EXHALE, -9.0)
	match item:
		&"potato_chips": _once(time, 0.99, CHIPS_CRUNCH, -8.0)
		&"furniture_box": _once(time, 0.68, BOX, -7.0)
		&"hands": _once(time, 0.32, SWISH, -14.0)
		&"waste_station_controller":
			_once(time, 0.44, CLICK, -10.0)
			if _cue == 1 and time >= 0.76:
				_cue = 2
				_play(_one_shot, CLICK, -13.0)


func _once(time: float, when: float, stream: AudioStream, gain: float) -> void:
	if _cue == 0 and time >= when:
		_cue = 1
		_play(_one_shot, stream, gain)


func _play(player: AudioStreamPlayer, stream: AudioStream, gain: float) -> void:
	player.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	player.volume_db = gain
	player.stream = stream
	player.play()


func _loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var sound := source.duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
	return sound
