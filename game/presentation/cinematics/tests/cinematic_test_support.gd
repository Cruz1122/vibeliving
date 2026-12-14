extends RefCounted
## Shared helper for cinematic headless tests: caches the packed mannequin
## library so tests inject mannequins by default instead of building absent actors.

static var _cached_mannequins: Dictionary = {}


## Mannequin rig and cast PackedScenes (id -> PackedScene), cached per run.
static func mannequins() -> Dictionary:
	if _cached_mannequins.is_empty():
		_cached_mannequins = MannequinCast.scenes(PackedStringArray())
	return _cached_mannequins


## Injects the mannequin library into any cinematic view (ending or story).
static func inject_mannequins(cinematic: Node) -> void:
	cinematic.set_model_library(mannequins())


## Returns true if every actor recorded as absent in the stage's active set has
## its root node hidden.
static func absent_roots_are_hidden(stage: Node3D) -> bool:
	var set_id: StringName = stage.get_set_id()
	if set_id == &"":
		return true
	var set_data: Dictionary = stage._data.get(set_id, {})
	for actor: Dictionary in set_data.get("actors", []):
		if actor.get("absent", false):
			var actor_root := actor.get("root") as Node3D
			if actor_root == null or actor_root.visible:
				return false
	return true
