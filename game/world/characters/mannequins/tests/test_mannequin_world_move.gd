extends SceneTree
## A viewport that switches World3D under a built avatar (the creator shows its
## studio preview in the house) left the Compatibility renderer drawing the
## skinned pieces in their rest pose: the bones animated, the body did not, and
## the face on the animated head bone sank behind the skin. After the move the
## avatar binds every skinned piece to its skeleton again.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_world_move.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var avatar := Avatar.new()
	viewport.add_child(avatar)
	avatar.build(Avatar.normalize({"sex": "male", "glasses": 1}))
	await process_frame
	var before := _bindings(avatar)
	_check(before.size() >= 4, "the body and the wardrobe are skinned (%d pieces)" % before.size())
	await process_frame
	_check(_bindings(avatar) == before, "staying in its world keeps the bindings")

	var house := World3D.new()
	# As the creator does: point at the new scenario before dropping the own world.
	RenderingServer.viewport_set_scenario(viewport.get_viewport_rid(), house.get_scenario())
	viewport.own_world_3d = false
	viewport.world_3d = house
	await process_frame
	await process_frame
	var after := _bindings(avatar)
	_check(after.size() == before.size(), "every skinned piece is still bound")
	for piece: String in before:
		_check(after.get(piece, 0) != before[piece], "%s is bound again after the world move" % piece)

	viewport.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_world_move")
	quit(0)


## Skinned piece name -> the id of the skin binding it renders with.
func _bindings(avatar: Node3D) -> Dictionary:
	var out := {}
	for piece: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if piece.skin != null and piece.get_skin_reference() != null:
			out[String(piece.name)] = piece.get_skin_reference().get_instance_id()
	return out
