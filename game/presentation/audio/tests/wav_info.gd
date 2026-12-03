extends RefCounted
## Reads a 16-bit PCM WAV straight from disk (the import may compress it) and measures
## it, for the audio tests: length, brightness, peak and the "smpl" loop.

var ok: bool = false
var sample_rate: int = 0
var channels: int = 0
var bits: int = 0
var frames: int = 0
var seconds: float = 0.0
var zero_crossings_per_second: float = 0.0
var peak: float = 0.0
var rms: float = 0.0
## RMS of the loudest 50 ms in dBFS (how loud the sound feels, whatever its length).
## Only measured when read() is asked to.
var loudest_window_db: float = -120.0
var has_loop: bool = false
var loop_end: int = -1


static func read(path: String, measure_loudness: bool = false):
	var info = new()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return info
	var at: int = 12
	var data_start: int = -1
	var data_size: int = 0
	while at + 8 <= bytes.size():
		var id: String = bytes.slice(at, at + 4).get_string_from_ascii()
		var size: int = bytes.decode_u32(at + 4)
		var body: int = at + 8
		if id == "fmt ":
			info.channels = bytes.decode_u16(body + 2)
			info.sample_rate = bytes.decode_u32(body + 4)
			info.bits = bytes.decode_u16(body + 14)
		elif id == "data":
			data_start = body
			data_size = size
		elif id == "smpl":
			info.has_loop = bytes.decode_u32(body + 28) > 0
			if info.has_loop:
				info.loop_end = bytes.decode_u32(body + 36 + 12)
		at = body + size + (size % 2)
	if data_start < 0 or info.bits != 16 or info.channels != 1 or info.sample_rate <= 0:
		return info
	info.frames = data_size / 2
	info.seconds = float(info.frames) / info.sample_rate
	var crossings: int = 0
	var previous: int = 0
	var top: int = 0
	var energy: float = 0.0
	var window: int = maxi(1, int(info.sample_rate * 0.05))
	var squares := PackedFloat64Array()
	if measure_loudness:
		squares.resize(info.frames)
	var running: float = 0.0
	var loudest: float = 0.0
	for i in info.frames:
		var v: int = bytes.decode_s16(data_start + i * 2)
		if (v >= 0) != (previous >= 0):
			crossings += 1
		previous = v
		top = maxi(top, absi(v))
		energy += float(v) * float(v)
		if measure_loudness:
			squares[i] = float(v) * float(v)
			running += squares[i]
			if i >= window:
				running -= squares[i - window]
			loudest = maxf(loudest, running)
	info.zero_crossings_per_second = crossings / maxf(info.seconds, 0.001)
	info.peak = top / 32767.0
	info.rms = sqrt(energy / maxf(info.frames, 1)) / 32767.0
	if measure_loudness:
		var loudest_rms: float = sqrt(loudest / mini(window, maxi(info.frames, 1))) / 32767.0
		info.loudest_window_db = linear_to_db(maxf(loudest_rms, 0.000001))
	info.ok = true
	return info
