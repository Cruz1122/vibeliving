class_name SaveService
extends Node
## The single save file of the game (#111, SAV-001 to SAV-012).
##
## Stateful modules register as providers. The service asks each one for its
## state with `to_save()` and hands it back with `from_save()`. It owns the file,
## its version and its integrity, and never interprets a section.
##
## `game/app/` composes it (ADR-0001: no autoload) and decides when to save.
## Contract: `docs/contracts/core_save.md`.

## Emitted after a save is complete on disk.
signal saved()
## Emitted when [method save_now] returns anything but OK. The previous save is
## still on disk.
signal save_failed(error: Error)

## What the title menu needs to know about the save on disk.
enum Status {
	NO_SAVE,  ## No file. The menu shows no Continue entry.
	READY,  ## Loadable. The menu shows Continue.
	FINISHED,  ## Valid, but the run already ended (OQ-35). No Continue entry.
	CORRUPT,  ## Damaged. The menu warns and offers a new game.
	INCOMPATIBLE,  ## Another save version, or no section in common with this build. Same menu response as CORRUPT.
}

## Bump when a change to the layout or provider data breaks compatibility in
## either direction.
const SAVE_VERSION: int = 1
const FORMAT_ID: String = "vibeliving.save"
const DEFAULT_SAVE_PATH: String = "user://save_game.save"
const TEMP_SUFFIX: String = ".tmp"
const BACKUP_SUFFIX: String = ".bak"
const CORRUPT_SUFFIX: String = ".corrupt"
## Unusable primaries kept for diagnosis: `.corrupt`, `.corrupt.1`, `.corrupt.2`,
## oldest first. The oldest is dropped to make room.
const MAX_CORRUPT_ARCHIVES: int = 3

const _WARNING_PREFIX: String = "SaveService"
const _PROVIDER_METHODS: Array[StringName] = [&"to_save", &"from_save"]
## Values the binary Variant encoding cannot restore: it would write an instance
## id or an empty value in their place without reporting it.
const _UNSAVABLE_TYPES: Array[int] = [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID]
## Far above any real game state, far below the depth at which the encoder
## gives up and returns nothing.
const _MAX_NESTING: int = 32
const _LOAD_ERRORS: Dictionary[Status, Error] = {
	Status.NO_SAVE: ERR_FILE_NOT_FOUND,
	Status.FINISHED: ERR_UNAVAILABLE,
	Status.CORRUPT: ERR_FILE_CORRUPT,
	Status.INCOMPATIBLE: ERR_FILE_UNRECOGNIZED,
}

## Where the save lives. Tests inject their own path; the default is the only
## path the game uses.
@export var save_path: String = DEFAULT_SAVE_PATH:
	set(value):
		save_path = value
		_status_cached = false

## Optional `func() -> bool` that reports whether the run has ended. The save
## header copies its answer so the menu can hide Continue without loading the
## modules. The module that owns the ending stays the only source of truth.
var finished_source: Callable = Callable()

var _providers: Dictionary[StringName, Object] = {}
var _busy: bool = false
## SHA-256 of the primary file whose sections a provider rejected in this
## instance. Its checksum is fine, so only this mark keeps the next save from
## rotating it over the backup, which may be the only loadable checkpoint.
var _rejected_primary: String = ""
## Verdict kept for [method get_cached_status], so a menu that opens often does not
## parse and hash the file each time (A25-016).
var _cached_status: Status = Status.NO_SAVE
var _status_cached: bool = false


## One parsed save file: the verdict, and the sections when the verdict allows
## reading them.
class _Snapshot extends RefCounted:
	var status: Status
	var reason: String
	var sections: Dictionary
	var source: StringName = &"primary"

	func _init(new_status: Status, new_reason: String, new_sections: Dictionary = {}) -> void:
		status = new_status
		reason = new_reason
		sections = new_sections

	func is_valid() -> bool:
		return status == Status.READY or status == Status.FINISHED


## Adds a module to the save. [param provider] must implement
## `to_save() -> Dictionary` and `from_save(data: Dictionary) -> bool`.
## Providers are restored in registration order. Returns false, with a warning,
## for an empty or duplicate id or a provider without both methods.
func register_provider(section_id: StringName, provider: Object) -> bool:
	if section_id.is_empty():
		_warn("a provider needs a non-empty section id.")
		return false
	if _providers.has(section_id):
		_warn("section '%s' is already registered." % section_id)
		return false
	if not is_instance_valid(provider):
		_warn("the provider of section '%s' is not a live object." % section_id)
		return false
	for method: StringName in _PROVIDER_METHODS:
		if not provider.has_method(method):
			_warn("the provider of section '%s' lacks %s()." % [section_id, method])
			return false
	_providers[section_id] = provider
	_status_cached = false
	return true


## Verdict on the save on disk for the modules registered now. Register every
## provider first. A file may lack sections of newer providers or hold sections
## of retired ones; it is INCOMPATIBLE only when it shares no section with them.
## [method load_game] refuses every status but READY.
func get_status() -> Status:
	var snapshot: _Snapshot = _read()
	if snapshot.status == Status.CORRUPT or snapshot.status == Status.INCOMPATIBLE:
		_warn(snapshot.reason)
	return snapshot.status


## [method get_status] from the last read. A save, a load, a new provider or a new
## [member save_path] refreshes it; otherwise it reads no file. A change made to the
## file outside this service is seen only by [method get_status].
func get_cached_status() -> Status:
	if not _status_cached:
		_cached_status = get_status()
		_status_cached = true
	return _cached_status


## True when the menu must show Continue.
func can_continue() -> bool:
	return get_status() == Status.READY


func get_checkpoint_source() -> StringName:
	return _read().source


## Writes the state of every provider as one transaction. The file on disk is
## replaced only after the new one is complete, so a failed or interrupted save
## leaves the previous save loadable (SAV-001).
func save_now() -> Error:
	var error: Error = _save()
	if error == OK:
		saved.emit()
	else:
		save_failed.emit(error)
	return error


## Restores every provider from the save. Nothing is restored unless the whole
## file is valid, and loading never writes: any number of loads leaves the same
## state and the same file (SAV-010). If a provider rejects its section, every
## provider gets back the state it had before the load. A provider with no
## section in the file keeps its state, and a section with no provider is
## ignored.
func load_game() -> Error:
	_status_cached = false
	if _busy:
		_warn("load refused while another save or load is running.")
		return ERR_BUSY
	var freed: StringName = _first_freed_provider()
	if not freed.is_empty():
		_warn("load refused: the provider of section '%s' was freed." % freed)
		return ERR_INVALID_DATA
	var snapshot: _Snapshot = _read()
	if snapshot.status != Status.READY:
		_warn("load refused: %s" % snapshot.reason)
		return _LOAD_ERRORS[snapshot.status]
	_busy = true
	var error: Error = _restore(snapshot)
	_busy = false
	return error


func _restore(snapshot: _Snapshot) -> Error:
	var sections: Dictionary = snapshot.sections
	# from_save() cannot be undone, so the state before the load is kept to put
	# back. A game restored by halves would be saved as such at the next sleep.
	var previous: Dictionary[StringName, Dictionary] = {}
	for section_id: StringName in _providers:
		var state: Variant = _providers[section_id].call(&"to_save")
		if not state is Dictionary:
			_warn("load refused: section '%s' returned no Dictionary." % section_id)
			return ERR_INVALID_DATA
		# A copy: a provider may hand out its live containers and restore into them.
		previous[section_id] = state.duplicate(true)
	var touched: Array[StringName] = []
	for section_id: StringName in _providers:
		# Saved before this provider existed: it keeps its construction defaults.
		if not sections.has(section_id):
			continue
		touched.append(section_id)
		if _apply(section_id, sections[section_id]):
			continue
		_warn("load failed: section '%s' was not restored. Undoing the load." % section_id)
		if snapshot.source == &"primary":
			_rejected_primary = FileAccess.get_file_as_string(save_path).sha256_text()
		for touched_id: StringName in touched:
			if not _apply(touched_id, previous[touched_id]):
				_warn("section '%s' could not be put back." % touched_id)
		return ERR_INVALID_DATA
	return OK


## True only when the provider is alive and answered `true`. A script error, a
## missing return value and a coroutine all count as a section not restored.
func _apply(section_id: StringName, data: Dictionary) -> bool:
	var provider: Variant = _providers[section_id]
	if not is_instance_valid(provider):
		return false
	var applied: Variant = provider.call(&"from_save", data)
	return applied is bool and applied


func _save() -> Error:
	# A module that reacts to its own restore by ending the day would otherwise
	# save a half-restored game over the file being loaded.
	if _busy:
		_warn("save refused while another save or load is running.")
		return ERR_BUSY
	# An unwired service must not replace a real save with an empty one.
	if _providers.is_empty():
		_warn("save refused: no provider is registered.")
		return ERR_UNCONFIGURED
	var freed: StringName = _first_freed_provider()
	if not freed.is_empty():
		_warn("save refused: the provider of section '%s' was freed." % freed)
		return ERR_INVALID_DATA
	_busy = true
	var error: Error = _collect_and_write()
	_busy = false
	return error


func _collect_and_write() -> Error:
	var sections: Dictionary[StringName, Dictionary] = {}
	for section_id: StringName in _providers:
		var state: Variant = _providers[section_id].call(&"to_save")
		if not state is Dictionary:
			_warn("save refused: section '%s' returned no Dictionary." % section_id)
			return ERR_INVALID_DATA
		var unsavable: String = _find_unsavable(state, String(section_id), 0)
		if not unsavable.is_empty():
			_warn(
				"save refused: '%s' is an object, callable, signal or RID, or nests deeper than %d levels."
				% [unsavable, _MAX_NESTING]
			)
			return ERR_INVALID_DATA
		sections[section_id] = state
	var finished: bool = finished_source.is_valid() and bool(finished_source.call())
	var text: String = _encode(sections, finished)
	# Nothing replaces the previous save unless this build reads it back equal.
	var encoded: _Snapshot = _parse(text)
	if encoded.status == Status.CORRUPT or var_to_bytes(encoded.sections) != var_to_bytes(sections):
		_warn("save refused: the encoded state does not read back equal.")
		return ERR_INVALID_DATA
	var result: Error = _replace_file(text)
	if result == OK:
		_rejected_primary = ""
		if finished:
			_close_backup(text)
		# The file now holds exactly these sections, so its verdict is known without reading it.
		_cached_status = Status.FINISHED if finished else Status.READY
		_status_cached = true
	else:
		_status_cached = false
	return result


## A finished run is irreversible (OQ-35): the backup must not keep the
## pre-ending checkpoint, or a damaged primary would let `_read()` reopen it.
## Writing the backup in place is safe because the primary is already the
## finished save; a torn backup reads as CORRUPT and never overrides it.
func _close_backup(text: String) -> void:
	var file: FileAccess = FileAccess.open(save_path + BACKUP_SUFFIX, FileAccess.WRITE)
	if file == null or not file.store_string(text):
		_warn("could not close the backup after the ending (error %d)." % FileAccess.get_open_error())
	if file != null:
		file.close()


## Leaves a complete save in `save_path` or in its backup at every instant:
## the new file is written apart, checked, and only then swapped in.
func _replace_file(text: String) -> Error:
	var temp_path: String = save_path + TEMP_SUFFIX
	var directory: String = save_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(directory):
		if DirAccess.make_dir_recursive_absolute(directory) != OK:
			_warn("save failed: cannot create %s." % directory)
			return ERR_FILE_CANT_WRITE
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		_warn("save failed: cannot open %s (error %d)." % [temp_path, FileAccess.get_open_error()])
		return ERR_FILE_CANT_WRITE
	var stored: bool = file.store_string(text)
	file.close()
	# Reading it back catches a full disk or a short write before the swap.
	if not stored or FileAccess.get_file_as_string(temp_path) != text:
		DirAccess.remove_absolute(temp_path)
		_warn("save failed: %s was not written completely." % temp_path)
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(save_path) and not _retire_previous_save():
		DirAccess.remove_absolute(temp_path)
		_warn("save failed: cannot move the previous save aside.")
		return ERR_FILE_CANT_WRITE
	if DirAccess.rename_absolute(temp_path, save_path) != OK:
		_warn("save failed: cannot move the new save into place.")
		return ERR_FILE_CANT_WRITE
	return OK


## Frees `save_path` for the new file without ever leaving the disk with no
## valid save. No rename targets an existing file, because rename does not
## replace one atomically on every platform. If the game dies before the new
## file is in place, the backup is the previous save and _read() falls back to
## it.
func _retire_previous_save() -> bool:
	var backup_path: String = save_path + BACKUP_SUFFIX
	if not _read_file(save_path).is_valid() or _is_rejected_primary():
		return _archive_primary()
	if FileAccess.file_exists(backup_path) and DirAccess.remove_absolute(backup_path) != OK:
		return false
	return DirAccess.rename_absolute(save_path, backup_path) == OK


func _is_rejected_primary() -> bool:
	return not _rejected_primary.is_empty() and FileAccess.get_file_as_string(save_path).sha256_text() == _rejected_primary


## Moves the unusable primary to the first free archive slot. When every slot
## is taken, the oldest archive is dropped and the others shift down a slot.
func _archive_primary() -> bool:
	var archives: Array[String] = []
	for index: int in MAX_CORRUPT_ARCHIVES:
		archives.append(save_path + CORRUPT_SUFFIX + ("" if index == 0 else ".%d" % index))
	if archives.all(FileAccess.file_exists):
		if DirAccess.remove_absolute(archives[0]) != OK:
			_warn("could not drop the oldest archive %s." % archives[0])
		for index: int in range(1, archives.size()):
			if DirAccess.rename_absolute(archives[index], archives[index - 1]) != OK:
				_warn("could not shift the archive %s." % archives[index])
	for archive: String in archives:
		if not FileAccess.file_exists(archive):
			return DirAccess.rename_absolute(save_path, archive) == OK
	return false


func _read() -> _Snapshot:
	var primary: _Snapshot = _read_file(save_path)
	if primary.is_valid():
		return primary
	var backup: _Snapshot = _read_file(save_path + BACKUP_SUFFIX)
	if backup.status == Status.READY or (primary.status == Status.NO_SAVE and backup.status != Status.NO_SAVE):
		backup.source = &"backup"
		return backup
	return primary


func _read_file(path: String) -> _Snapshot:
	if not FileAccess.file_exists(path):
		return _Snapshot.new(Status.NO_SAVE, "there is no save at %s." % path)
	var snapshot: _Snapshot = _parse(FileAccess.get_file_as_string(path))
	if not snapshot.is_valid():
		return snapshot
	if not _shares_a_registered_section(snapshot.sections):
		return _Snapshot.new(
			Status.INCOMPATIBLE,
			"the save holds sections %s but this build registers none of them: %s." % [
				snapshot.sections.keys(), _providers.keys(),
			]
		)
	return snapshot


## BUG-D2: sections added or retired within one SAVE_VERSION do not make a save
## foreign. A file that shares no section with the providers is not a save of
## this game's state at all.
func _shares_a_registered_section(sections: Dictionary) -> bool:
	for section_id: StringName in _providers:
		if sections.has(section_id):
			return true
	return false


func _first_freed_provider() -> StringName:
	for section_id: StringName in _providers:
		if not is_instance_valid(_providers[section_id]):
			return section_id
	return &""


## File layout, version 1: two lines of UTF-8 text ending in "\n".
##   1. Header, a JSON object: format, version, finished, checksum.
##   2. Payload: Base64 of the binary Variant encoding of the section map.
## The payload is binary because it restores every value with its exact type
## (int stays int, floats keep all their digits, typed containers stay typed).
## JSON does not. The header is JSON so the version and the finished flag can be
## read before trusting the payload.
static func _encode(sections: Dictionary, finished: bool) -> String:
	var payload: String = Marshalls.raw_to_base64(var_to_bytes(sections))
	var header: Dictionary = {
		"format": FORMAT_ID,
		"version": SAVE_VERSION,
		"finished": finished,
		"checksum": _checksum(finished, payload),
	}
	return "%s\n%s\n" % [JSON.stringify(header, "", true), payload]


static func _parse(text: String) -> _Snapshot:
	var normalized: String = text.replace("\r\n", "\n")
	var header_end: int = normalized.find("\n")
	if header_end < 0:
		return _corrupt("it has no header line.")
	var json: JSON = JSON.new()
	if json.parse(normalized.left(header_end)) != OK or not json.data is Dictionary:
		return _corrupt("its header is not a JSON object.")
	var header: Dictionary = json.data
	var format: Variant = header.get("format")
	if typeof(format) != TYPE_STRING or format != FORMAT_ID:
		return _corrupt("it is not a VibeLiving save.")
	# JSON numbers parse as float; the version must still be a whole number.
	var version: Variant = header.get("version")
	if typeof(version) != TYPE_FLOAT or version != floorf(version):
		return _corrupt("its version is not a whole number.")
	# Checked before anything else in the file: another version may lay out or
	# sign the rest differently.
	if int(version) != SAVE_VERSION:
		return _Snapshot.new(
			Status.INCOMPATIBLE,
			"the save has version %d but this build reads version %d." % [version, SAVE_VERSION]
		)
	var finished: Variant = header.get("finished")
	var checksum: Variant = header.get("checksum")
	if typeof(finished) != TYPE_BOOL or typeof(checksum) != TYPE_STRING:
		return _corrupt("its header lacks the finished flag or the checksum.")
	var payload: String = normalized.substr(header_end + 1).strip_edges()
	# The checksum is the gate to the decoder: bytes_to_var() returns zeros and
	# nulls for damaged input instead of failing.
	if checksum != _checksum(finished, payload):
		return _corrupt("its checksum does not match its content.")
	var sections: Variant = bytes_to_var(Marshalls.base64_to_raw(payload))
	if not _is_section_map(sections):
		return _corrupt("its payload is not a map of sections.")
	if finished:
		return _Snapshot.new(Status.FINISHED, "the saved run already ended.", sections)
	return _Snapshot.new(Status.READY, "", sections)


static func _corrupt(detail: String) -> _Snapshot:
	return _Snapshot.new(Status.CORRUPT, "the save file is damaged: %s" % detail)


## Covers the version and the finished flag as well as the payload, so a
## damaged header cannot turn a finished run into one that continues.
static func _checksum(finished: bool, payload: String) -> String:
	return ("%d:%d:%s" % [SAVE_VERSION, int(finished), payload]).sha256_text()


static func _is_section_map(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for section_id: Variant in value:
		if typeof(section_id) != TYPE_STRING_NAME or not value[section_id] is Dictionary:
			return false
	return true


## Path of the first value under [param value] that cannot be saved, or "".
## Keys are walked like values, and a typed container is judged by its declared
## type, since an empty `Array[Node]` holds no object and still cannot be saved.
static func _find_unsavable(value: Variant, path: String, depth: int) -> String:
	if typeof(value) in _UNSAVABLE_TYPES or depth > _MAX_NESTING:
		return path
	# Pairs of [path, child].
	var children: Array[Array] = []
	if value is Dictionary:
		if value.get_typed_key_builtin() in _UNSAVABLE_TYPES or value.get_typed_value_builtin() in _UNSAVABLE_TYPES:
			return path
		for key: Variant in value:
			children.append(["%s/<key>" % path, key])
			children.append(["%s/%s" % [path, key], value[key]])
	elif value is Array:
		if value.get_typed_builtin() in _UNSAVABLE_TYPES:
			return path
		for index: int in value.size():
			children.append(["%s/%d" % [path, index], value[index]])
	for child: Array in children:
		var found: String = _find_unsavable(child[1], child[0], depth + 1)
		if not found.is_empty():
			return found
	return ""


func _warn(message: String) -> void:
	push_warning("%s: %s" % [_WARNING_PREFIX, message])
