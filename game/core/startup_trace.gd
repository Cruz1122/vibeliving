class_name StartupTrace
extends RefCounted
## Opt-in boot-time attribution behind `--startup-trace` (T-210).
##
## SessionFlow arms the trace at boot and records one section per startup
## subsystem; the world records the static-batch and avatar-dressing costs.
## When the flag is absent the trace is a no-op, so a normal boot prints
## nothing. `finish()` prints the table and records the total as `first_frame`.
##
## The flag is read from the process args (`-- --startup-trace` after a `-s`
## script, or `--startup-trace` on a plain run). A test can pin the flag before
## the session flow boots by calling `reset(["--startup-trace"])`, because
## `boot()` is idempotent: only the first call decides.

const FLAG := "--startup-trace"

static var enabled := false
static var _booted := false
static var _finished := false
static var _start_usec := 0
static var _sections: Array[Dictionary] = []


## Arms the trace from [param args], or from the real process args when empty.
## [param ignore_process_args] makes [param args] the whole story even when empty
## (a test that needs the trace off whatever flags launched the process).
## Idempotent: only the first call (the boot or a test pinning the flag) counts.
static func boot(args: PackedStringArray = PackedStringArray(), ignore_process_args := false) -> void:
	if _booted:
		return
	_booted = true
	_finished = false
	var effective := args if ignore_process_args or not args.is_empty() else _process_args()
	enabled = effective.has(FLAG)
	_start_usec = Time.get_ticks_usec()
	_sections.clear()


## Test hook: re-arm as if the process launched with [param args]. Production
## code never calls this.
static func reset(args: PackedStringArray, ignore_process_args := false) -> void:
	_booted = false
	boot(args, ignore_process_args)


## A start timestamp, or -1 when the trace is off (so section() stays a no-op).
static func mark() -> int:
	return Time.get_ticks_usec() if enabled else -1


## Records [param name] with the elapsed time since [param start_usec].
static func section(name: String, start_usec: int) -> void:
	if enabled and not _finished and start_usec >= 0:
		_sections.append({"name": name, "elapsed_usec": Time.get_ticks_usec() - start_usec})


## Adds the elapsed time since [param start_usec] to section [param name],
## creating it on first use. For costs spread over several call sites (the
## avatar dressing of clerks and pedestrians), so the name still appears once.
static func accumulate(name: String, start_usec: int) -> void:
	if not enabled or _finished or start_usec < 0:
		return
	var elapsed := Time.get_ticks_usec() - start_usec
	for entry: Dictionary in _sections:
		if entry["name"] == name:
			entry["elapsed_usec"] = int(entry["elapsed_usec"]) + elapsed
			return
	_sections.append({"name": name, "elapsed_usec": elapsed})


## Records the boot-to-first-frame total as `first_frame` and prints the table.
## Prints once per boot: a second session start (Continue after the title)
## finds the trace finished and does nothing.
static func finish() -> void:
	if not enabled or _finished:
		return
	_finished = true
	_sections.append({"name": "first_frame", "elapsed_usec": Time.get_ticks_usec() - _start_usec})
	for entry: Dictionary in _sections:
		print("[startup-trace] %-16s %7.1f ms" % [entry["name"], float(entry["elapsed_usec"]) / 1000.0])


## True when section [param name] was recorded exactly once.
static func has_once(name: String) -> bool:
	var count := 0
	for entry: Dictionary in _sections:
		if entry["name"] == name:
			count += 1
	return count == 1


## A copy of the recorded sections (for tests).
static func sections() -> Array[Dictionary]:
	return _sections.duplicate(true)


static func _process_args() -> PackedStringArray:
	var all := OS.get_cmdline_args()
	all.append_array(OS.get_cmdline_user_args())
	return all
