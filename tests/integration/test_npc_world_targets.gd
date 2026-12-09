extends SceneTree
## The real playtest map exposes the two vendors and the four pedestrians as
## talkable NPCs, and every one resolves to a dialogue bank.
##
##   godot --headless --path . -s res://tests/integration/test_npc_world_targets.gd

const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const DIALOGUE: NpcDialogueCatalogData = preload("res://game/content/characters/dialogue/npc_dialogue_catalog.tres")
const EXPECTED: Array[StringName] = [
	&"vendor_d2", &"vendor_ntronix",
	&"pedestrian_1", &"pedestrian_2", &"pedestrian_3", &"pedestrian_4",
]

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP.instantiate()
	root.add_child(map)
	await process_frame
	await create_timer(0.2).timeout

	var found: Dictionary = {}
	for node in map.find_children("*", "Area3D", true, false):
		if not node is WorldInteractable:
			continue
		if (node as WorldInteractable).interactable_id != &"npc_talk":
			continue
		var id := StringName(node.get_meta(&"character_id", &""))
		if id.is_empty():
			_check(false, "a talkable NPC has a character_id")
			continue
		found[id] = true
		_check(DIALOGUE.bank_for(id) != null, "%s has a dialogue bank" % id)

	for id in EXPECTED:
		_check(found.has(id), "the real map exposes %s" % id)
	_check(found.size() >= EXPECTED.size(), "the real map exposes every talkable NPC")

	map.free()
	if _failures == 0:
		print("PASS test_npc_world_targets: the playtest map exposes the six NPCs and their banks")
		quit(0)
		return
	printerr("FAIL test_npc_world_targets: %d check(s) failed" % _failures)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
