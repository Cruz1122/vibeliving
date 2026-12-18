extends Node

const CSV_HEADER := "unix_us,frame,frame_us,process_us,physics_us,draw_calls,objects,primitives,memory_bytes,view"

var _file: FileAccess
var _unix_at_start_us: int
var _ticks_at_start_us: int
var _last_frame_us: int
var _last_flush_us: int
var _view: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var folder := OS.get_environment("VIBELIVING_CAPTURE_DIR")
	_file = FileAccess.open(folder.path_join("frames.csv"), FileAccess.WRITE)
	if _file == null:
		push_error("Playtest trace could not open frames.csv in " + folder)
		queue_free()
		return
	_ticks_at_start_us = Time.get_ticks_usec()
	_unix_at_start_us = roundi(Time.get_unix_time_from_system() * 1_000_000.0)
	_last_frame_us = _ticks_at_start_us
	_last_flush_us = _ticks_at_start_us
	_file.store_line(CSV_HEADER)
	get_tree().process_frame.connect(_record_frame)


func track_view(view: int) -> void:
	_view = view


func _record_frame() -> void:
	var now := Time.get_ticks_usec()
	_file.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [
		_unix_at_start_us + now - _ticks_at_start_us,
		Engine.get_process_frames(),
		now - _last_frame_us,
		roundi(Performance.get_monitor(Performance.TIME_PROCESS) * 1_000_000.0),
		roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1_000_000.0),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		_view,
	])
	_last_frame_us = now
	if now - _last_flush_us >= 1_000_000:
		_file.flush()
		_last_flush_us = now


func _exit_tree() -> void:
	if _file != null:
		_file.close()
