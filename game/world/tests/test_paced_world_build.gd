extends SceneTree
## A world built over several frames (BuildPacer) ends like the one built in a single
## call: same nodes, same static batches, same trees. Callers that need an avatar at
## once still get it dressed while a paced build is open.
## Run: godot --headless --path . -s res://game/world/tests/test_paced_world_build.gd

const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var paced := await _build(true)
	var whole := await _build(false)
	_check(int(paced["frames"]) >= 20, "the paced build gives frames back: %s" % paced["frames"])
	_check(int(whole["frames"]) == 0, "without pacing the map is built in one call: %s" % whole["frames"])
	for key: String in ["batches", "trees", "kinds"]:
		_check(paced[key] == whole[key], "%s differ: %s / %s" % [key, paced[key], whole[key]])
	await _test_avatar_at_once()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_paced_world_build")
	quit(0)


func _build(pace: bool) -> Dictionary:
	if pace:
		BuildPacer.begin(self)
	var map := MAP.instantiate()
	root.add_child(map)
	var frames := 0
	while not map.is_built():
		await process_frame
		frames += 1
	while not map.is_batched():
		await process_frame
	BuildPacer.end()
	await process_frame
	var kinds := {}
	for node in map.find_children("*", "", true, false):
		var kind := node.get_class()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			kind += " %d" % (node as MeshInstance3D).mesh.get_faces().size()
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	var result := {
		"frames": frames,
		"batches": map.get_meta(&"static_batch_stats"),
		"trees": map.get_node("MeadowForest").get_tree_sites(),
		"kinds": kinds,
	}
	map.free()
	await process_frame
	return result


func _test_avatar_at_once() -> void:
	BuildPacer.begin(self)
	var avatar := Avatar.new()
	root.add_child(avatar)
	# Past the frame budget, so any wait inside the build would take effect.
	OS.delay_msec(BuildPacer.BUDGET_USEC / 1000 + 10)
	avatar.build(Avatar.normalize({"sex": "female"}))
	_check(avatar._equipped.has("hair") and avatar._equipped.has("shoes"), "build() leaves the avatar dressed at once")
	_check(BuildPacer.is_pacing(), "the paced build stays open after it")
	BuildPacer.end()
	avatar.free()
	await process_frame
