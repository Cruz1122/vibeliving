extends SceneTree
## Headless test of the audio files: every file the catalog uses exists, weighs what it
## should, is registered in LICENSES.md, matches the checksum the generator wrote, and the
## generator gives the same bytes again (same script -> same bytes).
## Run: godot --headless --path . -s res://game/presentation/audio/tests/test_audio_assets.gd

const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const WavInfo = preload("res://game/presentation/audio/tests/wav_info.gd")

const ASSETS := "res://game/presentation/audio/assets/"
const SCRIPT := "res://game/presentation/audio/assets_src/make_sounds.py"
const CHECKSUMS := "res://game/presentation/audio/assets_src/checksums.sha256"
const LICENSES := "res://game/presentation/audio/assets/LICENSES.md"
## ADR-0004: Git LFS from 10 MiB. Every file stays well below it.
const LFS_LIMIT := 10 * 1024 * 1024
## Size budgets. # PROVISIONAL (R5: audio size budget)
const MAX_SFX_BYTES := 128 * 1024
const MAX_LOOP_BYTES := 2 * 1024 * 1024
const MAX_TOTAL_BYTES := 16 * 1024 * 1024
## Zone music (home, street, freelancer office; 2026-12-16) plays for minutes, so each
## track is 2-3 minutes in sections instead of a short loop. It gets its own budget,
## counted apart from the rest. Godot ships it as QOA, about a fifth of these bytes.
const ZONE_MUSIC: Array[String] = ["mus_home_day", "mus_home_night", "mus_street_day", "mus_street_night", "mus_freelancer"]
const MAX_ZONE_MUSIC_BYTES := 8 * 1024 * 1024
const MAX_ZONE_TOTAL_BYTES := 32 * 1024 * 1024
## Music of the animations (sto_*.wav, 2026-12-17), one loop per feeling: its own budget too.
const MAX_STORY_TOTAL_BYTES := 12 * 1024 * 1024
## Groups the generator verifies here, fast enough for the 20 s CI step.
const CHECK_GROUPS: PackedStringArray = ["sfx"]

var _failures: int = 0


func _initialize() -> void:
	var files: PackedStringArray = _wav_files(ASSETS)
	_check(not files.is_empty(), "there are audio files")
	_test_catalog_files_exist()
	_test_sizes_and_format(files)
	_test_licenses(files)
	_test_checksums(files)
	_test_generator_is_deterministic()
	if _failures == 0:
		print("PASS test_audio_assets")
	quit(1 if _failures > 0 else 0)


func _test_catalog_files_exist() -> void:
	for cue: StringName in AudioCatalog.CUES:
		for path in AudioCatalog.cue_paths(cue):
			_check(FileAccess.file_exists(path), "%s exists" % path)
			_check(ResourceLoader.exists(path), "%s is imported" % path)


func _test_sizes_and_format(files: PackedStringArray) -> void:
	var total: int = 0
	var zone_total: int = 0
	var story_total: int = 0
	for path in files:
		var size: int = FileAccess.get_file_as_bytes(path).size()
		var zone: bool = path.get_file().get_basename() in ZONE_MUSIC
		if zone:
			zone_total += size
		elif path.get_file().begins_with("sto_"):
			story_total += size
		else:
			total += size
		_check(size < LFS_LIMIT, "%s under 10 MiB" % path)
		var info: WavInfo = WavInfo.read(path)
		_check(info.ok, "%s is 16-bit mono PCM" % path)
		if path.contains("/sfx/") or path.contains("/voices/"):
			_check(size <= MAX_SFX_BYTES, "%s is a short SFX (%d bytes)" % [path, size])
			_check(not info.has_loop, "%s does not loop" % path)
		else:
			var budget: int = MAX_ZONE_MUSIC_BYTES if zone else MAX_LOOP_BYTES
			_check(size <= budget, "%s within the loop budget (%d bytes)" % [path, size])
			var should_loop: bool = not path.contains("/music/song_")
			_check(info.has_loop == should_loop, "%s %s" % [path, "loops" if should_loop else "ends (Stopify song)"])
		_check(info.peak > 0.3 and info.peak <= 0.95, "%s is audible and not clipped (peak %.2f)" % [path, info.peak])
	_check(total <= MAX_TOTAL_BYTES, "all audio but the zone music weighs %d bytes (budget %d)" % [total, MAX_TOTAL_BYTES])
	_check(zone_total <= MAX_ZONE_TOTAL_BYTES, "the zone music weighs %d bytes (budget %d)" % [zone_total, MAX_ZONE_TOTAL_BYTES])
	_check(story_total <= MAX_STORY_TOTAL_BYTES, "the music of the animations weighs %d bytes (budget %d)" % [story_total, MAX_STORY_TOTAL_BYTES])


func _test_licenses(files: PackedStringArray) -> void:
	var text: String = FileAccess.get_file_as_string(LICENSES)
	_check(text.contains("make_sounds.py"), "LICENSES.md names the generator")
	for path in files:
		var relative: String = path.trim_prefix(ASSETS)
		_check(text.contains("`%s`" % relative), "%s registered in LICENSES.md" % relative)


func _test_checksums(files: PackedStringArray) -> void:
	var sums: Dictionary = {}
	for line in FileAccess.get_file_as_string(CHECKSUMS).split("\n", false):
		var parts: PackedStringArray = line.split("  ", false)
		if parts.size() == 2:
			sums[parts[1].strip_edges()] = parts[0]
	for path in files:
		var relative: String = path.trim_prefix(ASSETS)
		_check(sums.has(relative), "%s listed in checksums.sha256" % relative)
		if sums.has(relative):
			_check(FileAccess.get_sha256(path) == sums[relative], "%s matches its checksum" % relative)
	_check(sums.size() == files.size(), "no checksum for a missing file (%d vs %d)" % [sums.size(), files.size()])


## Runs the generator in --check mode: it renders twice and compares with the files.
func _test_generator_is_deterministic() -> void:
	var script_path: String = ProjectSettings.globalize_path(SCRIPT)
	for group in CHECK_GROUPS:
		var ran: bool = false
		for python in ["python", "python3"]:
			var output: Array = []
			var code: int = OS.execute(python, [script_path, "--check", "--only", group], output, true)
			if code in [-1, 127, 9009]:   # interpreter missing (9009: Windows store stub)
				continue
			ran = true
			var lines: PackedStringArray = "\n".join(PackedStringArray(output)).strip_edges().split("\n")
			_check(code == 0, "make_sounds.py --check --only %s: same bytes (%s)" % [group, lines[lines.size() - 1]])
			break
		if not ran:
			print("SKIP generator check: no python on PATH")


func _wav_files(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_wav_files(dir_path + sub + "/"))
	for file in dir.get_files():
		if file.get_extension() == "wav":
			out.append(dir_path + file)
	return out


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
