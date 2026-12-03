extends SceneTree
## Headless test of the stylized voices with subtitles (#187): one vocalization per line,
## syllables too short to hold a word in a seeded order, subtitles on/off, the subtitle
## bar, and El Aserrador's lines voiced by watching its state.
## Run: godot --headless --path . -s res://game/presentation/audio/tests/test_audio_voices.gd

const DirectorScene: PackedScene = preload("res://game/presentation/audio/audio_director.tscn")
const SubtitleBarScene: PackedScene = preload("res://game/presentation/audio/subtitle_bar.tscn")
const PlaygroundScene: PackedScene = preload("res://game/presentation/audio/audio_playground.tscn")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const WavInfo = preload("res://game/presentation/audio/tests/wav_info.gd")

## A syllable must be too short to be a word. # PROVISIONAL (R5)
const MAX_SYLLABLE_SECONDS := 0.3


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
	await _test_subtitles_and_bar()
	await _test_sawing_lines()
	await _test_playground()
	await create_timer(0.5).timeout   # let the last syllables end before quitting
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
	for voice: StringName in AudioCatalog.VOICES:
		var paths: PackedStringArray = AudioCatalog.voice_paths(voice)
		_check(paths.size() == AudioCatalog.SYLLABLES_PER_VOICE, "%s has its syllables" % voice)
		for path in paths:
			var info: WavInfo = WavInfo.read(path)
			_check(info.ok and info.seconds <= MAX_SYLLABLE_SECONDS, "%s is one short syllable (%.2f s)" % [path, info.seconds])
	_check(AudioCatalog.NPC_VOICES.size() >= 3, "at least three character voices")


func _test_speak() -> void:
	_spoken.clear()
	var director := _make_director()
	await process_frame
	for voice: StringName in AudioCatalog.VOICES:
		for player: AudioStreamPlayer in director.get_voice_players(voice):
			_check(player.bus == &"Voices", "%s on the Voices bus" % player.name)
	_check(director.get_syllables_played() == 0 and director.get_pending_syllables() == 0, "silent before any line")

	_check(director.get_speaker_voice("Tú") == &"jugador", "the player has the player voice")
	_check(director.get_speaker_voice("Cliente") == director.get_speaker_voice("Cliente"), "a character keeps its voice")
	_check(AudioCatalog.NPC_VOICES.has(director.get_speaker_voice("Don Ramiro")), "characters get a character voice")
	_check(director.set_speaker_voice("Don Ramiro", &"grave") and director.get_speaker_voice("Don Ramiro") == &"grave", "voice can be assigned")
	_check(not director.set_speaker_voice("Don Ramiro", &"robot"), "unknown voice refused")

	var text := "Necesito que la plataforma sea escalable desde el lunes."
	var seconds: float = director.speak("Cliente", text)
	var expected: int = clampi(ceili(text.length() / float(director.chars_per_syllable)), director.min_syllables, director.max_syllables)
	_check(seconds > 0.0, "speak returns the line length")
	_check(director.get_last_syllables().size() == expected, "%d syllables for the line" % expected)
	_check(director.get_syllables_played() == 1, "the first syllable starts at once")
	director.advance_voices(seconds)
	_check(director.get_syllables_played() == expected and director.get_pending_syllables() == 0, "the whole line sounded")
	var order: Array[int] = director.get_last_syllables()
	for k in range(1, order.size()):
		_check(order[k] != order[k - 1], "no syllable repeats back to back")
	director.speak("Cliente", text)
	_check(director.get_last_syllables() == order, "the same line always sounds the same")
	director.speak("Cliente", "Otra frase distinta para la reunión de las ocho.")
	_check(director.get_last_syllables() != order, "another line, another order")
	director.speak("Tú", "¡Ok!")
	_check(director.get_last_syllables().size() == director.min_syllables, "short lines still get a vocalization")
	director.speak("Cliente", "Una frase muy larga ".repeat(20))
	_check(director.get_last_syllables().size() == director.max_syllables, "long lines are capped")
	director.stop_voices()
	_check(director.get_pending_syllables() == 0, "stop_voices silences the line")
	_check(director.speak("  ", "Hola") == 0.0, "no speaker, no voice")
	_check(_spoken.size() == 5, "one line_spoken per voiced line")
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
	_check(_subtitles.size() == 1, "show_subtitle false: voice only")

	director.set_subtitles_enabled(false)
	await process_frame
	_check(not bar.is_showing(), "turning subtitles off clears the bar")
	var played: int = director.get_syllables_played()
	director.speak("Cliente", "Con los subtítulos apagados también se oye.")
	_check(director.get_syllables_played() > played, "voices go on without subtitles")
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
	await process_frame
	_check(_spoken.size() == 3 and _spoken[2][0] == "Gerente", "the reaction voices the speaker")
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
