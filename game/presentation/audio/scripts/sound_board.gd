extends Control
## «Mesa de sonidos»: every sound of the game in one window, to listen, compare and
## review them before replacing any. It finds the files by itself (every .wav, .ogg and
## .mp3 under res://game/), so the arcade minigames of the Waste Station and the
## first-person actions show up next to the catalog's cues, loops, songs and voices.
##
## For each sound: play it raw or as in the game (the catalog's gain, loop and bus), see
## its waveform and format, find where the code uses it, and mark it Mantener / Cambiar /
## Descartar with a note. The review is kept in user://sound_review.json and exported as a
## Markdown report (user://revision_sonidos.md, also copied to the clipboard).
##
## Keys: ↑/↓ choose, Espacio play/stop, 1 Mantener, 2 Cambiar, 3 Descartar, 0 clear,
## L loop, J como en el juego.
## Open: godot --path . res://game/presentation/audio/sound_board.tscn
## A development tool: it reads files of every module but depends on none of them.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const AudioBuses = preload("res://game/presentation/audio/scripts/audio_buses.gd")

const SCAN_ROOT := "res://game/"
const AUDIO_EXTENSIONS: PackedStringArray = ["wav", "ogg", "mp3"]
const CODE_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres"]
const REVIEW_PATH := "user://sound_review.json"
const REPORT_PATH := "user://revision_sonidos.md"

## Group order of the list. Files outside the catalog get theirs from FOLDER_GROUPS.
const GROUPS: PackedStringArray = [
	"Interfaz", "Apps del celular", "Vibecoding", "Avatar", "Puertas", "El Aserrador", "Voces",
	"Ambiente", "Música de lugares", "Stopify", "Waste Station · arcade",
	"Acciones en primera persona", "Otros",
]
## Folder fragment -> group, for the files the catalog does not list.
const FOLDER_GROUPS := {
	"hud/arcade": "Waste Station · arcade",
	"first_person": "Acciones en primera persona",
}
## Readable names of the files outside the catalog (by file name, without extension).
const FILE_LABELS := {
	"arcade_clear": "Nivel superado",
	"arcade_hit": "Golpe / daño",
	"arcade_jump": "Salto",
	"arcade_pulse": "Pulso / recoger",
	"fog_air": "Aire de la niebla (bucle)",
	"box_set": "Dejar la caja",
	"chips_crunch": "Masticar papas",
	"chips_open": "Abrir el paquete de papas",
	"controller_click": "Clic del control",
	"hands_swish": "Movimiento de manos",
	"speedmin_sip": "Sorbo de Speedmin",
	"speedmin_swallow": "Tragar Speedmin",
	"vape_draw": "Calada del vaper",
	"vape_exhale": "Exhalar el vaper",
}
## Verdicts: id -> [name, key, color].
const VERDICTS := {
	"keep": ["Mantener", "1", Color(0.298, 0.765, 0.353)],
	"change": ["Cambiar", "2", Color(1.0, 0.776, 0.161)],
	"drop": ["Descartar", "3", Color(0.941, 0.227, 0.227)],
}
const FILTERS: PackedStringArray = ["Todos", "Sin revisar", "Mantener", "Cambiar", "Descartar"]
const FILTER_VERDICT: PackedStringArray = ["", "none", "keep", "change", "drop"]
const SAMPLE_LINE := "Necesito la app para ayer, pero que sea escalable y con inteligencia artificial."
const WAVE_BUCKETS := 480

## path -> entry: {path, label, group, file, kind (cue/loop/song/voice/file), cue, voice,
## bus, gain_db, loops}
var _entries: Array[Dictionary] = []
## path -> {verdict: "keep"/"change"/"drop"/"", note}
var _review: Dictionary = {}
var _selected: int = -1
var _group: String = ""  # "" = every group
var _filter: int = 0
var _search: String = ""
var _as_in_game: bool = true
var _loop: bool = false
var _code_index: Array = []  # [[path, text], ...], read on first use
var _usage_cache: Dictionary = {}
var _info_cache: Dictionary = {}
var _visible_rows: Array[int] = []

var _player: AudioStreamPlayer
var _director: Node
var _rows_box: VBoxContainer
var _rows_scroll: ScrollContainer
var _row_nodes: Dictionary = {}  # entry index -> PanelContainer
var _group_box: VBoxContainer
var _group_buttons: Dictionary = {}  # group ("" for all) -> Button
var _counts: Label
var _detail_title: Label
var _detail_sub: Label
var _wave: Control
var _meta: Label
var _usage: Label
var _note: TextEdit
var _verdict_buttons: Dictionary = {}  # verdict id -> Button
var _play_button: Button
var _loop_check: CheckButton
var _game_check: CheckButton
var _volume: HSlider
var _phrase_row: HBoxContainer
var _phrase: LineEdit
var _status: Label
var _search_edit: LineEdit
var _filter_buttons: Array[Button] = []


func _ready() -> void:
	AudioBuses.ensure_buses()
	_player = AudioStreamPlayer.new()
	_player.name = "Preview"
	add_child(_player)
	var director_scene: PackedScene = load("res://game/presentation/audio/audio_director.tscn")
	_director = director_scene.instantiate()
	add_child(_director)
	_entries = build_entries()
	_load_review()
	_build_ui()
	_refresh_groups()
	_refresh_rows()
	if not _visible_rows.is_empty():
		select(_visible_rows[0])


func _process(_delta: float) -> void:
	if _wave != null:
		_wave.queue_redraw()
	if _play_button != null:
		_play_button.text = "■  Detener" if _player.playing else "▶  Reproducir"


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		if key.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	var handled := true
	match key.keycode:
		KEY_DOWN:
			_step_selection(1)
		KEY_UP:
			_step_selection(-1)
		KEY_SPACE:
			toggle_play()
		KEY_1:
			set_verdict(_selected, "keep")
		KEY_2:
			set_verdict(_selected, "change")
		KEY_3:
			set_verdict(_selected, "drop")
		KEY_0:
			set_verdict(_selected, "")
		KEY_L:
			_loop_check.button_pressed = not _loop_check.button_pressed
		KEY_J:
			_game_check.button_pressed = not _game_check.button_pressed
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()


# --- Public API (tests) -----------------------------------------------------------

## Every sound: the catalog's (with their gain and bus) and any other file found.
static func build_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var known := {}
	for cue: StringName in AudioCatalog.CUES:
		var data: Dictionary = AudioCatalog.CUES[cue]
		var files: Array = data["files"]
		for i in files.size():
			var path: String = AudioCatalog.ASSETS_DIR + String(files[i])
			var label: String = String(data["label"]) + (" %d" % (i + 1) if files.size() > 1 else "")
			out.append(_entry(path, label, String(data["group"]), "cue", cue, &"", data["bus"], data["gain_db"], false))
			known[path] = true
	var place_music := {}
	for place: StringName in AudioCatalog.PLACES:
		place_music[AudioCatalog.PLACES[place]["music"]] = true
	for loop_id: StringName in AudioCatalog.LOOPS:
		var data: Dictionary = AudioCatalog.LOOPS[loop_id]
		var path: String = AudioCatalog.ASSETS_DIR + String(data["file"])
		var group := "Música de lugares" if data["bus"] == &"Music" else "Ambiente"
		out.append(_entry(path, String(data["label"]), group, "loop", loop_id, &"", data["bus"], data["gain_db"], true))
		known[path] = true
	for i in AudioCatalog.SONGS.size():
		var song: Dictionary = AudioCatalog.SONGS[i]
		var path: String = AudioCatalog.ASSETS_DIR + String(song["file"])
		var label := "%d. %s (celular %d)" % [i + 1, song["title"], song["min_phone_level"]]
		out.append(_entry(path, label, "Stopify", "song", StringName("song_%d" % (i + 1)), &"", &"Music", 0.0, false))
		known[path] = true
	var voice_names := {}
	for voice: StringName in AudioCatalog.VOICES:
		var paths := AudioCatalog.voice_paths(voice)
		for i in paths.size():
			var label := "%s · sílaba %d" % [AudioCatalog.VOICES[voice]["label"], i + 1]
			out.append(_entry(paths[i], label, "Voces", "voice", &"", voice, &"Voices", AudioCatalog.VOICES[voice]["gain_db"], false))
			known[paths[i]] = true
			voice_names[paths[i]] = true
	for path in scan_audio_files(SCAN_ROOT):
		if known.has(path):
			continue
		var base := path.get_file().get_basename()
		var group := "Otros"
		for fragment: String in FOLDER_GROUPS:
			if path.contains(fragment):
				group = FOLDER_GROUPS[fragment]
		var label: String = FILE_LABELS.get(base, base.replace("_", " ").capitalize())
		out.append(_entry(path, label, group, "file", &"", &"", &"SFX", 0.0, base.ends_with("air")))
	var order := {}
	for i in GROUPS.size():
		order[GROUPS[i]] = i
	var indexed: Array = []
	for i in out.size():
		indexed.append([order.get(out[i]["group"], GROUPS.size()), i, out[i]])
	indexed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var sorted: Array[Dictionary] = []
	for item: Array in indexed:
		sorted.append(item[2])
	return sorted


## Audio files under `root` (recursive), as res:// paths, also in an exported build
## (where only .import / .remap stand-ins are listed).
static func scan_audio_files(root: String) -> PackedStringArray:
	var found := {}
	_scan(root, found, AUDIO_EXTENSIONS)
	var out := PackedStringArray(found.keys())
	out.sort()
	return out


func get_entries() -> Array[Dictionary]:
	return _entries


func get_visible_rows() -> Array[int]:
	return _visible_rows


func get_selected() -> int:
	return _selected


func select(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var previous := _selected
	_selected = index
	if previous != index:
		_player.stop()
	_paint_row(previous)
	_paint_row(index)
	_show_detail()
	var row: Control = _row_nodes.get(index)
	if row != null and _rows_scroll != null:
		_rows_scroll.ensure_control_visible.call_deferred(row)


func get_verdict(index: int) -> String:
	if index < 0 or index >= _entries.size():
		return ""
	return String((_review.get(_entries[index]["path"], {}) as Dictionary).get("verdict", ""))


func set_verdict(index: int, verdict: String) -> void:
	if index < 0 or index >= _entries.size() or not (verdict.is_empty() or VERDICTS.has(verdict)):
		return
	var path: String = _entries[index]["path"]
	var item: Dictionary = _review.get(path, {})
	item["verdict"] = verdict
	_review[path] = item
	_save_review()
	_paint_row(index)
	_refresh_counts()
	_refresh_groups()
	if index == _selected:
		_paint_verdicts()


func set_note(index: int, note: String) -> void:
	if index < 0 or index >= _entries.size():
		return
	var path: String = _entries[index]["path"]
	var item: Dictionary = _review.get(path, {})
	item["note"] = note
	_review[path] = item
	_save_review()
	_paint_row(index)


func get_note(index: int) -> String:
	if index < 0 or index >= _entries.size():
		return ""
	return String((_review.get(_entries[index]["path"], {}) as Dictionary).get("note", ""))


func set_group(group: String) -> void:
	_group = group
	_refresh_groups()
	_refresh_rows()


func set_filter(filter: int) -> void:
	_filter = clampi(filter, 0, FILTERS.size() - 1)
	for i in _filter_buttons.size():
		_filter_buttons[i].set_pressed_no_signal(i == _filter)
	_refresh_rows()


func set_search(text: String) -> void:
	_search = text.strip_edges().to_lower()
	_refresh_rows()


## Plays the selected sound (raw, or as in the game), or stops it.
func toggle_play() -> void:
	if _player.playing:
		_player.stop()
		return
	play(_selected)


func play(index: int) -> bool:
	if index < 0 or index >= _entries.size():
		return false
	var entry: Dictionary = _entries[index]
	var stream := load(entry["path"]) as AudioStream
	if stream == null:
		_set_status("No se pudo cargar %s" % entry["path"])
		return false
	var looping: bool = _loop or (_as_in_game and bool(entry["loops"]))
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
		if looping:
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
		stream = wav
	elif stream is AudioStreamOggVorbis:
		stream = (stream as AudioStreamOggVorbis).duplicate()
		(stream as AudioStreamOggVorbis).loop = looping
	elif stream is AudioStreamMP3:
		stream = (stream as AudioStreamMP3).duplicate()
		(stream as AudioStreamMP3).loop = looping
	_player.stop()
	_player.stream = stream
	_player.bus = &"Master"
	_player.volume_db = (float(entry["gain_db"]) if _as_in_game else 0.0) + linear_to_db(maxf(_volume.value if _volume != null else 1.0, 0.0001))
	_player.play()
	_set_status("Sonando: %s  ·  %s" % [entry["label"], "como en el juego (%+.1f dB)" % float(entry["gain_db"]) if _as_in_game else "archivo crudo (0 dB)"])
	return true


## Says `text` with the voice of the selected syllable, as the game does (subtitled
## syllables in a seeded order).
func speak_phrase(text: String) -> float:
	if _selected < 0 or _entries[_selected]["kind"] != "voice":
		return 0.0
	var voice: StringName = _entries[_selected]["voice"]
	var speaker := "Prueba %s" % voice
	_director.set_speaker_voice(speaker, voice)
	return _director.speak(speaker, text, false)


## Where the code names this sound: its file name, and for catalog cues their &"id".
func find_usage(index: int) -> PackedStringArray:
	if index < 0 or index >= _entries.size():
		return PackedStringArray()
	var entry: Dictionary = _entries[index]
	var path: String = entry["path"]
	if _usage_cache.has(path):
		return _usage_cache[path]
	if _code_index.is_empty():
		var files := {}
		_scan(SCAN_ROOT, files, CODE_EXTENSIONS)
		for file: String in files:
			if file.ends_with("sound_board.gd"):
				continue
			_code_index.append([file, FileAccess.get_file_as_string(file)])
	var needles := PackedStringArray([path.get_file()])
	if entry["kind"] == "cue" or entry["kind"] == "loop":
		needles.append('&"%s"' % entry["cue"])
	if entry["kind"] == "voice":
		needles.append('&"%s"' % entry["voice"])
	var out := PackedStringArray()
	for item: Array in _code_index:
		var text: String = item[1]
		for needle in needles:
			if text.contains(needle):
				var line := text.substr(0, text.find(needle)).count("\n") + 1
				out.append("%s:%d" % [String(item[0]).trim_prefix("res://"), line])
				break
	_usage_cache[path] = out
	return out


## Format and loudness of a file, read from disk: {ok, rate, channels, bits, seconds,
## peak_db, rms_db, peaks (PackedFloat32Array), bytes}.
func get_info(index: int) -> Dictionary:
	if index < 0 or index >= _entries.size():
		return {}
	var path: String = _entries[index]["path"]
	if not _info_cache.has(path):
		_info_cache[path] = read_wav(path)
	return _info_cache[path]


static func read_wav(path: String) -> Dictionary:
	var info := {"ok": false, "rate": 0, "channels": 0, "bits": 0, "seconds": 0.0, "peak_db": -120.0,
		"rms_db": -120.0, "peaks": PackedFloat32Array(), "bytes": 0}
	var bytes := FileAccess.get_file_as_bytes(path)
	info["bytes"] = bytes.size()
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		var stream := load(path) as AudioStream
		if stream != null:
			info["seconds"] = stream.get_length()
		return info
	var at := 12
	var data_start := -1
	var data_size := 0
	var format := 1
	while at + 8 <= bytes.size():
		var id := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		var body := at + 8
		if id == "fmt ":
			format = bytes.decode_u16(body)
			info["channels"] = bytes.decode_u16(body + 2)
			info["rate"] = bytes.decode_u32(body + 4)
			info["bits"] = bytes.decode_u16(body + 14)
		elif id == "data":
			data_start = body
			data_size = mini(size, bytes.size() - body)
		at = body + size + (size % 2)
	var channels: int = info["channels"]
	var bits: int = info["bits"]
	if data_start < 0 or channels <= 0 or int(info["rate"]) <= 0 or format != 1 or not bits in [8, 16, 24]:
		return info
	var width := bits / 8
	var frames := data_size / (width * channels)
	info["seconds"] = float(frames) / int(info["rate"])
	var peaks := PackedFloat32Array()
	peaks.resize(WAVE_BUCKETS)
	var top := 0.0
	var energy := 0.0
	var stride := maxi(1, frames / 40000)  # read at most ~40k frames for speed
	var counted := 0
	for f in range(0, frames, stride):
		var at_byte := data_start + f * width * channels
		var v := 0.0
		if bits == 16:
			v = bytes.decode_s16(at_byte) / 32768.0
		elif bits == 8:
			v = (bytes[at_byte] - 128) / 128.0
		else:
			var raw := bytes[at_byte] | (bytes[at_byte + 1] << 8) | (bytes[at_byte + 2] << 16)
			if raw & 0x800000:
				raw -= 0x1000000
			v = raw / 8388608.0
		var a := absf(v)
		top = maxf(top, a)
		energy += v * v
		counted += 1
		var bucket := mini(WAVE_BUCKETS - 1, f * WAVE_BUCKETS / maxi(frames, 1))
		peaks[bucket] = maxf(peaks[bucket], a)
	info["peaks"] = peaks
	info["peak_db"] = linear_to_db(maxf(top, 0.000001))
	info["rms_db"] = linear_to_db(maxf(sqrt(energy / maxi(counted, 1)), 0.000001))
	info["ok"] = true
	return info


## The review as Markdown: totals, then one table per group.
func build_report() -> String:
	var totals := _totals()
	var lines := PackedStringArray([
		"# Revisión de sonidos de VibeLiving", "",
		"Fecha: %s" % Time.get_date_string_from_system(), "",
		"| Total | Mantener | Cambiar | Descartar | Sin revisar |", "|---|---|---|---|---|",
		"| %d | %d | %d | %d | %d |" % [_entries.size(), totals["keep"], totals["change"], totals["drop"], totals["none"]],
	])
	for group in GROUPS:
		var rows := PackedStringArray()
		for i in _entries.size():
			if _entries[i]["group"] != group:
				continue
			var verdict := get_verdict(i)
			var name: String = VERDICTS[verdict][0] if VERDICTS.has(verdict) else "Sin revisar"
			rows.append("| %s | `%s` | %s | %s |" % [_entries[i]["label"], String(_entries[i]["path"]).trim_prefix("res://"),
				name, get_note(i).replace("|", "/").replace(char(10), " ")])
		if rows.is_empty():
			continue
		lines.append_array(["", "## %s" % group, "", "| Sonido | Archivo | Veredicto | Nota |", "|---|---|---|---|"])
		lines.append_array(rows)
	return "\n".join(lines) + "\n"


func export_report() -> String:
	var text := build_report()
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
	DisplayServer.clipboard_set(text)
	var where := ProjectSettings.globalize_path(REPORT_PATH)
	_set_status("Informe guardado en %s y copiado al portapapeles." % where)
	return where


# --- Internals --------------------------------------------------------------------

static func _entry(path: String, label: String, group: String, kind: String, cue: StringName, voice: StringName,
		bus: StringName, gain_db: float, loops: bool) -> Dictionary:
	return {"path": path, "label": label, "group": group, "file": path.get_file(), "kind": kind, "cue": cue,
		"voice": voice, "bus": bus, "gain_db": gain_db, "loops": loops}


static func _scan(dir_path: String, found: Dictionary, extensions: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with("."):
			continue
		_scan(dir_path.path_join(sub), found, extensions)
	for file in dir.get_files():
		var name := file.trim_suffix(".remap").trim_suffix(".import")
		if extensions.has(name.get_extension().to_lower()):
			found[dir_path.path_join(name)] = true


func _totals() -> Dictionary:
	var totals := {"keep": 0, "change": 0, "drop": 0, "none": 0}
	for i in _entries.size():
		var verdict := get_verdict(i)
		totals[verdict if VERDICTS.has(verdict) else "none"] += 1
	return totals


func _matches(index: int) -> bool:
	var entry: Dictionary = _entries[index]
	if not _group.is_empty() and entry["group"] != _group:
		return false
	var wanted: String = FILTER_VERDICT[_filter]
	if not wanted.is_empty():
		var verdict := get_verdict(index)
		if wanted == "none" and VERDICTS.has(verdict):
			return false
		if wanted != "none" and verdict != wanted:
			return false
	if not _search.is_empty():
		var hay := ("%s %s %s %s" % [entry["label"], entry["file"], entry["group"], get_note(index)]).to_lower()
		if not hay.contains(_search):
			return false
	return true


func _step_selection(step: int) -> void:
	if _visible_rows.is_empty():
		return
	var at := _visible_rows.find(_selected)
	at = clampi(at + step, 0, _visible_rows.size() - 1) if at >= 0 else 0
	select(_visible_rows[at])


func _load_review() -> void:
	if not FileAccess.file_exists(REVIEW_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REVIEW_PATH))
	if parsed is Dictionary:
		_review = parsed


func _save_review() -> void:
	var file := FileAccess.open(REVIEW_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_review, "\t"))
		file.close()


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text


# --- UI ---------------------------------------------------------------------------

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Palette.BACKGROUND.darkened(0.25)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	margin.add_child(stack)
	stack.add_child(_build_header())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	stack.add_child(body)
	body.add_child(_panel(_build_groups(), Vector2(300, 0)))
	var list := _panel(_build_list(), Vector2(0, 0))
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(list)
	var detail := _panel(_build_detail(), Vector2(560, 0))
	detail.clip_contents = true
	body.add_child(detail)
	_status = _label("Espacio reproduce · ↑/↓ cambia · 1 Mantener · 2 Cambiar · 3 Descartar · 0 borra · L bucle · J como en el juego", 17, Palette.TEXT_MUTED)
	stack.add_child(_status)


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.add_child(_label("MESA DE SONIDOS", 16, Palette.BRAND_YELLOW))
	titles.add_child(_label("Todos los sonidos del juego", 34, Palette.TEXT))
	row.add_child(titles)
	_counts = _label("", 17, Palette.TEXT_MUTED)
	_counts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_counts.custom_minimum_size = Vector2(200, 0)
	_counts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counts.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_counts)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Buscar sonido, archivo o nota…"
	_search_edit.custom_minimum_size = Vector2(340, 48)
	_search_edit.add_theme_font_size_override(&"font_size", 18)
	_search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_edit.clear_button_enabled = true
	_search_edit.text_changed.connect(set_search)
	row.add_child(_search_edit)
	var volume_box := VBoxContainer.new()
	volume_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_box.add_child(_label("Volumen de prueba", 15, Palette.TEXT_MUTED))
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 1.5
	_volume.step = 0.01
	_volume.value = 1.0
	_volume.custom_minimum_size = Vector2(200, 24)
	_volume.value_changed.connect(func(_v: float) -> void:
		if _player.playing and _selected >= 0:
			_player.volume_db = (float(_entries[_selected]["gain_db"]) if _as_in_game else 0.0) + linear_to_db(maxf(_volume.value, 0.0001)))
	volume_box.add_child(_volume)
	row.add_child(volume_box)
	var export := _button("Exportar informe", Palette.BUTTON)
	export.custom_minimum_size = Vector2(200, 52)
	export.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	export.pressed.connect(export_report)
	row.add_child(export)
	var folder := _button("Abrir carpeta", Palette.PANEL_BORDER)
	folder.custom_minimum_size = Vector2(150, 52)
	folder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	folder.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path("user://")))
	row.add_child(folder)
	return row


func _build_groups() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_label("CATEGORÍAS", 15, Palette.TEXT_MUTED))
	_group_box = VBoxContainer.new()
	_group_box.add_theme_constant_override("separation", 4)
	box.add_child(_group_box)
	for group in [""] + Array(GROUPS):
		var b := _button("", Palette.PANEL_BORDER)
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_font_size_override(&"font_size", 18)
		b.pressed.connect(set_group.bind(String(group)))
		_group_buttons[String(group)] = b
		_group_box.add_child(b)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	box.add_child(spacer)
	box.add_child(_label("MOSTRAR", 15, Palette.TEXT_MUTED))
	for i in FILTERS.size():
		var b := _button(FILTERS[i], Palette.PANEL_BORDER)
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override(&"font_size", 17)
		b.button_pressed = i == 0
		b.pressed.connect(set_filter.bind(i))
		_filter_buttons.append(b)
		box.add_child(b)
	return box


func _build_list() -> Control:
	_rows_scroll = ScrollContainer.new()
	_rows_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	_rows_scroll.add_child(_rows_box)
	return _rows_scroll


func _build_detail() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_detail_sub = _label("", 15, Palette.BRAND_YELLOW)
	box.add_child(_detail_sub)
	_detail_title = _label("", 30, Palette.TEXT)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_detail_title)
	_wave = Control.new()
	_wave.custom_minimum_size = Vector2(0, 150)
	_wave.mouse_filter = Control.MOUSE_FILTER_STOP
	_wave.draw.connect(_draw_wave)
	_wave.gui_input.connect(_on_wave_input)
	box.add_child(_wave)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	_play_button = _button("▶  Reproducir", Palette.BUTTON)
	_play_button.custom_minimum_size = Vector2(190, 52)
	_play_button.pressed.connect(toggle_play)
	controls.add_child(_play_button)
	_game_check = CheckButton.new()
	_game_check.text = "Como en el juego"
	_game_check.add_theme_font_size_override(&"font_size", 17)
	_game_check.button_pressed = _as_in_game
	_game_check.toggled.connect(func(on: bool) -> void:
		_as_in_game = on
		if _player.playing:
			play(_selected))
	_loop_check = CheckButton.new()
	_loop_check.text = "Bucle"
	_loop_check.add_theme_font_size_override(&"font_size", 17)
	_loop_check.toggled.connect(func(on: bool) -> void:
		_loop = on
		if _player.playing:
			play(_selected))
	box.add_child(controls)
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 24)
	toggles.add_child(_game_check)
	toggles.add_child(_loop_check)
	controls.add_child(toggles)
	_phrase_row = HBoxContainer.new()
	_phrase_row.add_theme_constant_override("separation", 10)
	_phrase = LineEdit.new()
	_phrase.text = SAMPLE_LINE
	_phrase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phrase.custom_minimum_size = Vector2(0, 46)
	_phrase.add_theme_font_size_override(&"font_size", 16)
	_phrase_row.add_child(_phrase)
	var say := _button("Decir frase", Palette.RUMINATION)
	say.custom_minimum_size = Vector2(170, 48)
	say.pressed.connect(func() -> void:
		var seconds := speak_phrase(_phrase.text)
		_set_status("Voz %s: %.1f s de sílabas, como suena en un diálogo." % [_entries[_selected]["voice"], seconds]))
	_phrase_row.add_child(say)
	box.add_child(_phrase_row)
	box.add_child(_label("VEREDICTO", 15, Palette.TEXT_MUTED))
	var verdicts := HBoxContainer.new()
	verdicts.add_theme_constant_override("separation", 10)
	for id: String in VERDICTS:
		var b := _button("%s · %s" % [VERDICTS[id][1], VERDICTS[id][0]], Palette.PANEL_BORDER)
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: set_verdict(_selected, "" if get_verdict(_selected) == id else id))
		_verdict_buttons[id] = b
		verdicts.add_child(b)
	box.add_child(verdicts)
	_note = TextEdit.new()
	_note.placeholder_text = "Nota: qué cambiar, referencia, idea…"
	_note.custom_minimum_size = Vector2(0, 104)
	_note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_note.scroll_fit_content_height = false
	_note.add_theme_font_size_override(&"font_size", 17)
	_note.text_changed.connect(func() -> void: set_note(_selected, _note.text))
	box.add_child(_note)
	box.add_child(_label("DATOS", 15, Palette.TEXT_MUTED))
	_meta = _label("", 16, Palette.TEXT)
	_meta.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	box.add_child(_meta)
	box.add_child(_label("SE USA EN", 15, Palette.TEXT_MUTED))
	var usage_scroll := ScrollContainer.new()
	usage_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	usage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_usage = _label("", 16, Palette.TEXT_MUTED)
	_usage.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_usage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	usage_scroll.add_child(_usage)
	box.add_child(usage_scroll)
	return box


func _refresh_groups() -> void:
	var counts := {"": [_entries.size(), 0]}
	for i in _entries.size():
		var group: String = _entries[i]["group"]
		if not counts.has(group):
			counts[group] = [0, 0]
		counts[group][0] += 1
		if VERDICTS.has(get_verdict(i)):
			counts[group][1] += 1
			counts[""][1] += 1
	for group: String in _group_buttons:
		var b: Button = _group_buttons[group]
		var c: Array = counts.get(group, [0, 0])
		b.visible = int(c[0]) > 0
		b.text = "%s   %d/%d" % ["Todos" if group.is_empty() else group, c[1], c[0]]
		b.set_pressed_no_signal(group == _group)
	_refresh_counts()


func _refresh_counts() -> void:
	if _counts == null:
		return
	var t := _totals()
	_counts.text = "%d sonidos   ·   ✓ %d mantener   ·   ✎ %d cambiar   ·   ✕ %d descartar   ·   %d sin revisar" % [
		_entries.size(), t["keep"], t["change"], t["drop"], t["none"]]


func _refresh_rows() -> void:
	if _rows_box == null:
		return
	for child in _rows_box.get_children():
		child.free()
	_row_nodes.clear()
	_visible_rows.clear()
	var last_group := ""
	for i in _entries.size():
		if not _matches(i):
			continue
		var group: String = _entries[i]["group"]
		if group != last_group and _group.is_empty():
			var head := _label(group.to_upper(), 15, Palette.TEXT_MUTED)
			head.add_theme_constant_override(&"margin_top", 8)
			_rows_box.add_child(head)
		last_group = group
		_visible_rows.append(i)
		var row := _make_row(i)
		_row_nodes[i] = row
		_rows_box.add_child(row)
		_paint_row(i)
	if _visible_rows.is_empty():
		_rows_box.add_child(_label("Ningún sonido con ese filtro.", 18, Palette.TEXT_MUTED))


func _make_row(index: int) -> PanelContainer:
	var entry: Dictionary = _entries[index]
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			select(index)
			if mb.double_click:
				play(index))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	var play_button := _button("▶", Palette.PANEL_BORDER.lightened(0.08))
	play_button.custom_minimum_size = Vector2(46, 46)
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.pressed.connect(func() -> void:
		select(index)
		play(index))
	line.add_child(play_button)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := _label(entry["label"], 19, Palette.TEXT)
	name.name = "Name"
	texts.add_child(name)
	var sub := _label("", 14, Palette.TEXT_MUTED)
	sub.name = "Sub"
	texts.add_child(sub)
	line.add_child(texts)
	var badge := _label("", 15, Palette.TEXT)
	badge.name = "Badge"
	badge.custom_minimum_size = Vector2(110, 0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(badge)
	for label: Label in [name, sub]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.clip_text = true
		label.custom_minimum_size.x = 1
	for node in [line, texts, name, sub, badge]:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if node != line else Control.MOUSE_FILTER_PASS
	return row


func _paint_row(index: int) -> void:
	var row: PanelContainer = _row_nodes.get(index)
	if row == null:
		return
	var entry: Dictionary = _entries[index]
	var verdict := get_verdict(index)
	var color: Color = VERDICTS[verdict][2] if VERDICTS.has(verdict) else Color(0, 0, 0, 0)
	var box := UiTokens.box(Palette.PANEL_BORDER.lightened(0.1) if index == _selected else Color(Palette.PANEL_BORDER, 0.45), 14, 12, 8)
	box.border_width_left = 6
	box.border_color = color if VERDICTS.has(verdict) else Color(Palette.PANEL_BORDER, 0.0)
	if index == _selected:
		box.border_width_right = 2
		box.border_width_top = 2
		box.border_width_bottom = 2
		if not VERDICTS.has(verdict):
			box.border_color = Palette.TEXT_MUTED
	row.add_theme_stylebox_override(&"panel", box)
	var info := get_info(index)
	var note := get_note(index)
	var sub := "%s   ·   %.2f s" % [entry["file"], float(info.get("seconds", 0.0))]
	if not note.is_empty():
		sub += "   ·   “%s”" % note.replace(char(10), " ")
	(row.find_child("Sub", true, false) as Label).text = sub
	var badge := row.find_child("Badge", true, false) as Label
	badge.text = VERDICTS[verdict][0] if VERDICTS.has(verdict) else ""
	badge.add_theme_color_override(&"font_color", color)


func _show_detail() -> void:
	if _selected < 0:
		return
	var entry: Dictionary = _entries[_selected]
	var info := get_info(_selected)
	_detail_sub.text = String(entry["group"]).to_upper()
	_detail_title.text = entry["label"]
	var kind_names := {"cue": "Efecto del catálogo", "loop": "Bucle del catálogo", "song": "Canción de Stopify",
		"voice": "Sílaba de voz", "file": "Archivo suelto (fuera del catálogo)"}
	var lines := PackedStringArray()
	lines.append("Archivo: %s" % String(entry["path"]).trim_prefix("res://"))
	lines.append("Tipo: %s%s" % [kind_names.get(entry["kind"], ""), ("  ·  id &\"%s\"" % entry["cue"]) if String(entry["cue"]) != "" and entry["kind"] != "song" else ""])
	if info.get("ok", false):
		lines.append("Formato: %d Hz · %s · %d bits · %.2f s · %.0f KB" % [info["rate"], "mono" if int(info["channels"]) == 1 else "estéreo",
			info["bits"], info["seconds"], float(info["bytes"]) / 1024.0])
		lines.append("Nivel: pico %.1f dBFS · RMS %.1f dBFS" % [info["peak_db"], info["rms_db"]])
	else:
		lines.append("Duración: %.2f s (formato no WAV PCM)" % float(info.get("seconds", 0.0)))
	lines.append("En el juego: bus %s · ganancia %+.1f dB%s" % [entry["bus"], float(entry["gain_db"]), " · en bucle" if entry["loops"] else ""])
	_meta.text = "\n".join(lines)
	var usage := find_usage(_selected)
	_usage.text = "\n".join(usage) if not usage.is_empty() else "Ningún archivo del juego lo nombra: quizá sobra."
	if _note.text != get_note(_selected):
		_note.text = get_note(_selected)
	_phrase_row.visible = entry["kind"] == "voice"
	_paint_verdicts()


func _paint_verdicts() -> void:
	var verdict := get_verdict(_selected)
	for id: String in _verdict_buttons:
		var b: Button = _verdict_buttons[id]
		var on := id == verdict
		var color: Color = VERDICTS[id][2]
		_style_button(b, color if on else Palette.PANEL_BORDER)
		b.add_theme_color_override(&"font_color", Palette.OUTLINE if on else color.lightened(0.2))
		b.add_theme_color_override(&"font_hover_color", Palette.OUTLINE if on else color.lightened(0.35))


func _draw_wave() -> void:
	var size := _wave.size
	_wave.draw_style_box(UiTokens.box(Palette.TRACK, 14, 0, 0), Rect2(Vector2.ZERO, size))
	if _selected < 0:
		return
	var info := get_info(_selected)
	var peaks: PackedFloat32Array = info.get("peaks", PackedFloat32Array())
	var mid := size.y * 0.5
	var verdict := get_verdict(_selected)
	var color: Color = VERDICTS[verdict][2] if VERDICTS.has(verdict) else Palette.RUMINATION
	var progress := -1.0
	var length := float(info.get("seconds", 0.0))
	if _player.playing and length > 0.0:
		progress = fmod(_player.get_playback_position(), length) / length
	if peaks.is_empty():
		_wave.draw_string(get_theme_default_font(), Vector2(16, mid + 6), "Sin forma de onda (formato comprimido)",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEXT_MUTED)
	else:
		var step := (size.x - 16.0) / peaks.size()
		for i in peaks.size():
			var h := maxf(1.0, peaks[i] * (size.y * 0.42))
			var x := 8.0 + i * step
			var played := progress >= 0.0 and float(i) / peaks.size() <= progress
			_wave.draw_line(Vector2(x, mid - h), Vector2(x, mid + h), color if played or progress < 0.0 else Color(color, 0.45), maxf(1.0, step * 0.8))
	if progress >= 0.0:
		var px := 8.0 + progress * (size.x - 16.0)
		_wave.draw_line(Vector2(px, 6), Vector2(px, size.y - 6), Palette.TEXT, 2.0)
	_wave.draw_string(get_theme_default_font(), Vector2(12, size.y - 10), "%.2f s" % length, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEXT_MUTED)


## Click on the waveform: play from that point.
func _on_wave_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or _selected < 0:
		return
	var length := float(get_info(_selected).get("seconds", 0.0))
	var at := clampf((mb.position.x - 8.0) / maxf(_wave.size.x - 16.0, 1.0), 0.0, 1.0) * length
	if not _player.playing:
		play(_selected)
	_player.seek(at)


func _panel(content: Control, min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	var box := UiTokens.box(Color(Palette.HUD_PANEL, 0.9), 22, 18, 18)
	box.border_color = Color(Palette.RUMINATION, 0.25)
	box.set_border_width_all(1)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.add_child(content)
	return panel


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _button(text: String, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override(&"font_size", 18)
	_style_button(b, color)
	return b


func _style_button(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override(&"normal", UiTokens.box(color, 12, 14, 8))
	b.add_theme_stylebox_override(&"hover", UiTokens.box(color.lightened(0.1), 12, 14, 8))
	b.add_theme_stylebox_override(&"pressed", UiTokens.box(Palette.RUMINATION if color == Palette.PANEL_BORDER else color.darkened(0.15), 12, 14, 8))
	b.add_theme_stylebox_override(&"hover_pressed", UiTokens.box(Palette.RUMINATION.lightened(0.1) if color == Palette.PANEL_BORDER else color, 12, 14, 8))
