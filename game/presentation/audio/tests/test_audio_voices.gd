extends SceneTree
## Headless test of the character lines (#187). The characters have no voice sounds since
## 2026-12-08: a line is its subtitle and its duration. Checks speak(), subtitles on/off,
## the subtitle bar, El Aserrador's lines reported by watching its state, and that no
## voice files remain.
## Run: godot --headless --path . -s res://game/presentation/audio/tests/test_audio_voices.gd

const DirectorScene: PackedScene = preload("res://game/presentation/audio/audio_director.tscn")
const SubtitleBarScene: PackedScene = preload("res://game/presentation/audio/subtitle_bar.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/audio/audio_playground.tscn")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")
const WavInfo = preload("res://game/presentation/audio/tests/wav_info.gd")



## Mimics the read-only state of sawing_minigame.gd (#180).
class FakeSawing:
	extends Node
	signal word_resolved(meeting_id: StringName, line_index: int, hit: bool)
	signal meeting_finished(meeting_id: StringName, hits: int, misses: int)
	var phase: String = "idle"
	var line: int = 0
	var speaker: String = ""
	var subtitle: String = ""
	var answer: String = ""
	func get_phase_name() -> String: return phase
	func get_line_index() -> int: return line
	func get_active_speaker() -> String: return speaker
	func get_subtitle_text() -> String: return subtitle
	func get_reaction_text() -> String: return answer


var _failures: int = 0
var _spoken: Array = []
var _subtitles: Array = []


func _initialize() -> void:
	_test_files()
	await _test_speak()
	await _test_blips()
	await _test_subtitles_and_bar()
	await _test_sawing_lines()
	await _test_playground()
	if _failures == 0:
		print("PASS test_audio_voices")
	quit(1 if _failures > 0 else 0)


func _make_director() -> Node:
	var director: Node = DirectorScene.instantiate()
	root.add_child(director)
	director.line_spoken.connect(func(s: String, t: String, sec: float) -> void: _spoken.append([s, t, sec]))
	director.subtitle_requested.connect(func(s: String, t: String, sec: float) -> void: _subtitles.append([s, t, sec]))
	return director


func _test_files() -> void:
	_check(not DirAccess.dir_exists_absolute("res://game/presentation/audio/assets/voices"), "no character voice files")
	_check(not AudioServer.get_bus_name(0).is_empty(), "audio server up")


func _test_speak() -> void:
	_spoken.clear()
	var director := _make_director()
	await process_frame
	for child in director.get_children():
		_check(not String(child.name).begins_with("voice_"), "no voice players (%s)" % child.name)
	var text := "Necesito que la plataforma sea escalable desde el lunes."
	var seconds: float = director.speak("Cliente", text)
	_check(seconds > 0.0, "speak returns the line length")
	_check(director.speak("Tú", "¡Ok!") < seconds, "a short line lasts less")
	_check(director.speak("Cliente", "Una frase muy larga ".repeat(20)) <= director.max_syllables * director.syllable_interval + 0.21, "long lines are capped")
	director.stop_voices()
	_check(director.speak("  ", "Hola") == 0.0, "no speaker, no line")
	_check(_spoken.size() == 3, "one line_spoken per line")
	director.queue_free()
	await process_frame


## T-536 (AST-041): a non-empty line plays one generated blip per syllable on the Voices
## bus, spread over the line; stop_voices() silences the rest.
func _test_blips() -> void:
	var director := _make_director()
	await process_frame
	director.syllable_interval = 0.03
	var voice: AudioStreamPlayer = director.get_node("Voice")
	_check(voice.bus == &"Voices", "the vocalization plays on the Voices bus")
	# Voices has no slider: its blips must still obey Efectos, or a player who silenced
	# the effects keeps hearing them. Muting the SFX channel silences the Voices path.
	_check(AudioBuses.bus_reaches(&"Voices", &"SFX"), "the Voices bus sends through SFX, so Efectos controls the blips")
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	AudioBuses.set_channel_volume(&"sfx", 0.0)
	_check(AudioServer.is_bus_mute(sfx_bus) and AudioBuses.bus_reaches(voice.bus, &"SFX"), "Efectos at 0 mutes the bus the blips travel through")
	AudioBuses.set_channel_volume(&"sfx", 1.0)
	var played: Array = []
	director.voice_blip_played.connect(func(speaker: String, index: int) -> void: played.append([speaker, index]))
	var text := "Necesito que la plataforma sea escalable"
	var syllables: int = clampi(ceili(text.length() / float(director.chars_per_syllable)), director.min_syllables, director.max_syllables)
	director.speak("Cliente", text)
	_check(director.get_pending_blips() == syllables, "a line queues one blip per syllable (%d)" % syllables)
	for i in 40:
		await process_frame
		if director.get_pending_blips() == 0:
			break
		await create_timer(0.03).timeout
	_check(played.size() == syllables and director.get_blip_count() == syllables, "N syllables play N blips (%d of %d)" % [played.size(), syllables])
	_check(played.all(func(entry: Array) -> bool: return entry[0] == "Cliente"), "every blip carries its speaker")
	_check(voice.stream is AudioStreamWAV and (voice.stream as AudioStreamWAV).data.size() > 0, "the blip is a generated stream, not a file")
	var counted: int = director.get_blip_count()
	director.speak("Cliente", "Otra línea bastante larga para que alcance a quedarse a medias.")
	await process_frame
	director.stop_voices()
	_check(director.get_pending_blips() == 0 and not voice.playing, "stop_voices silences the line")
	await create_timer(0.2).timeout
	_check(director.get_blip_count() <= counted + 1, "no blip after stop_voices (%d)" % (director.get_blip_count() - counted))
	var before: int = director.get_blip_count()
	director.speak("Cliente", "   ")
	director.speak("Cliente", "")
	await create_timer(0.1).timeout
	_check(director.get_blip_count() == before, "an empty line makes no sound")
	director.speak("Gerente", "Hola")
	director.speak("Gerente", "Hola de nuevo")
	_check(director.get_pending_blips() <= director.max_syllables, "a new line replaces the one in progress")
	director.queue_free()
	await process_frame


func _test_subtitles_and_bar() -> void:
	_subtitles.clear()
	var director := _make_director()
	var frame := Control.new()
	frame.size = Vector2(1920, 1080)
	root.add_child(frame)
	var bar: Control = SubtitleBarScene.instantiate()
	frame.add_child(bar)
	director.subtitle_requested.connect(bar.show_line)
	await process_frame

	_check(director.is_subtitles_enabled(), "subtitles on by default")
	var seconds: float = director.speak("Vendedor", "Este monitor viene con lucecitas.")
	await process_frame
	_check(_subtitles.size() == 1 and _subtitles[0][0] == "Vendedor", "subtitle requested with its speaker")
	_check(bar.is_showing() and bar.get_speaker_text() == "Vendedor", "bar shows who speaks")
	_check(bar.get_line_text() == "Este monitor viene con lucecitas.", "bar shows the line")
	_check(Rect2(Vector2.ZERO, frame.size).encloses(bar.get_panel_rect()), "subtitle inside the screen")
	director.speak("Vendedor", "Sin subtítulo, por ejemplo una reacción.", false)
	_check(_subtitles.size() == 1, "show_subtitle false: no subtitle")

	director.set_subtitles_enabled(false)
	await process_frame
	_check(not bar.is_showing(), "turning subtitles off clears the bar")
	director.speak("Cliente", "Con los subtítulos apagados no se muestra.")
	_check(not bar.is_showing(), "no subtitle while off")
	director.set_subtitles_enabled(true)
	director.speak("Cliente", "Vuelven los subtítulos.")
	await process_frame
	_check(bar.is_showing(), "subtitles back on")
	bar.show_line("Cliente", "Se va sola.", 0.0)
	bar.hold_seconds = 0.1
	bar.show_line("Cliente", "Se va sola.", 0.05)
	await create_timer(0.4).timeout
	_check(not bar.is_showing(), "the subtitle hides by itself")

	for size in [Vector2(2520, 1080), Vector2(1920, 1200)]:
		frame.size = size
		bar.show_line("Cliente", "Una línea bastante larga para ver que el subtítulo se parte en dos renglones sin salirse de la pantalla en ningún caso.", 2.0)
		await process_frame
		await process_frame
		_check(Rect2(Vector2.ZERO, size).encloses(bar.get_panel_rect()), "long subtitle inside %s" % size)
	frame.queue_free()
	director.queue_free()
	await process_frame


func _test_sawing_lines() -> void:
	_spoken.clear()
	var director := _make_director()
	var sawing := FakeSawing.new()
	root.add_child(sawing)
	await process_frame
	_check(director.bind_sawing(sawing), "sawing bound")
	await process_frame
	_check(_spoken.is_empty(), "idle meeting: silence")
	sawing.phase = "speak"
	sawing.speaker = "Gerente"
	sawing.subtitle = "Para el viernes necesitamos el..."
	await process_frame
	await process_frame
	_check(_spoken.size() == 1 and _spoken[0][0] == "Gerente", "a new line voices its speaker once")
	sawing.phase = "typing"
	await process_frame
	_check(_spoken.size() == 1, "typing does not repeat the voice")
	sawing.phase = "feedback"
	sawing.speaker = "Tú"
	sawing.answer = "¡Deploy!"
	await process_frame
	_check(_spoken.size() == 2 and _spoken[1][0] == "Tú" and _spoken[1][1] == "¡Deploy!", "the answer voices the player")
	sawing.speaker = "Gerente"
	sawing.subtitle = "¿Mañana? Entonces revisamos todo a las ocho."
	await process_frame
	_check(_spoken.size() == 3 and _spoken[2][0] == "Gerente" and _spoken[2][1] == "¿Mañana? Entonces revisamos todo a las ocho.", "the reaction voices the speaker with non-empty reaction text (A17-002)")
	sawing.phase = "speak"
	sawing.line = 1
	sawing.speaker = "Cliente"
	await process_frame
	_check(_spoken.size() == 4 and _spoken[3][0] == "Cliente", "next line, next voice")
	sawing.queue_free()
	await process_frame
	await process_frame
	_check(_spoken.size() == 4, "a freed meeting is ignored")
	director.queue_free()
	await process_frame


func _test_playground() -> void:
	var frame := Control.new()
	frame.size = Vector2(1920, 1080)
	root.add_child(frame)
	var playground: Control = PlaygroundScene.instantiate()
	frame.add_child(playground)
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	var director: Node = playground.get_director()
	for node_name in ["Line_0", "Line_1", "Line_2", "Subtitles"]:
		var button: Button = playground.find_child(node_name, true, false)
		_check(button != null, "playground has %s" % node_name)
		if button != null:
			_check(Rect2(Vector2.ZERO, frame.size).encloses(button.get_global_rect()), "%s inside the screen" % node_name)
	(playground.find_child("Line_0", true, false) as Button).pressed.emit()
	await process_frame
	_check(playground.get_subtitle_bar().is_showing(), "a line shows its subtitle")
	(playground.find_child("Subtitles", true, false) as Button).button_pressed = false
	_check(not director.is_subtitles_enabled() and not playground.get_subtitle_bar().is_showing(), "toggle turns subtitles off")
	frame.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
