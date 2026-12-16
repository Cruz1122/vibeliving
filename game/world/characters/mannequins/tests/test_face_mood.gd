extends SceneTree
## Face moods: FaceMood picks the emotion from the bars by priority, with a hold
## margin; the avatar changes face through a blink; NPC moods only change near and
## on screen, react to events, and their face pieces never enter the static batch.
## Run: godot --headless --path . -s res://game/world/characters/mannequins/tests/test_face_mood.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const FaceMood := preload("res://game/world/characters/mannequins/face_mood.gd")
const Wander := preload("res://game/world/characters/mannequins/face_mood_wander.gd")
const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _bars(dopamine: float, sleep: float, stress: float, rumination: float, psychosis := 0.0) -> Dictionary:
	return {"dopamine": dopamine, "sleep": sleep, "stress": stress, "rumination": rumination, "psychosis": psychosis}


func _run() -> void:
	_check_pick()
	await _check_blink()
	await _check_wander()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_face_mood")
	quit(0)


func _check_pick() -> void:
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.3, 0.2)) == "", "calm bars keep the own face")
	_check(FaceMood.pick(_bars(0.7, 0.3, 0.3, 0.2)) == "feliz", "high dopamine is happy")
	_check(FaceMood.pick(_bars(0.7, 0.3, 0.95, 0.2)) == "furioso", "stress at the top wins over happy")
	_check(FaceMood.pick(_bars(0.7, 0.95, 0.95, 0.2, 1.0)) == "furioso", "furioso is first in the order")
	_check(FaceMood.pick(_bars(0.4, 0.8, 0.8, 0.2, 1.0)) == "mareado", "psychosis is dizzy")
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.75, 0.85)) == "asustado", "stress with rumination is scared")
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.7, 0.2)) == "estresado", "stress alone is stressed")
	_check(FaceMood.pick(_bars(0.4, 0.8, 0.3, 0.2)) == "cansado", "a sleepy bar is tired")
	_check(FaceMood.pick(_bars(0.1, 0.3, 0.3, 0.2)) == "triste", "empty dopamine is sad")
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.3, 0.65)) == "pensativo", "rumination is thoughtful")
	# Hold: stress just under its threshold keeps the stressed face, but not a new one.
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.62, 0.2), "estresado") == "estresado", "a shown emotion holds near its threshold")
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.62, 0.2)) == "", "the same bars do not start it")
	_check(FaceMood.pick(_bars(0.4, 0.3, 0.5, 0.2), "estresado") == "", "far below, it leaves")
	for id: String in Face.emotion_ids():
		_check(not FaceMood.parts(id).is_empty(), "every emotion has parts: %s" % id)
	_check(FaceMood.parts("").is_empty(), "no emotion, no parts")


func _check_blink() -> void:
	var avatar: Node3D = Avatar.new()
	root.add_child(avatar)
	avatar.build(Avatar.normalize({"sex": "male"}))
	var own: Dictionary = avatar.get_face()
	var start := Time.get_ticks_usec()
	avatar.blink_to_face(FaceMood.parts("sorprendido"))
	var spent_ms := (Time.get_ticks_usec() - start) / 1000.0
	print("  a face change (closed eyes) builds in %.1f ms" % spent_ms)
	_check(avatar.get_face()["eyes"] == Avatar.BLINK_EYES and avatar.get_face()["mouth"] == own["mouth"],
		"the blink closes the eyes and keeps the old mouth: %s" % avatar.get_face())
	await create_timer(Avatar.BLINK_SECONDS + 0.1).timeout
	_check(avatar.get_face()["eyes"] == "grandes" and avatar.get_face()["mouth"] == "oh", "then the new face opens")
	avatar.blink_to_face(FaceMood.parts("feliz"))
	avatar.blink_to_face(FaceMood.parts("triste"))
	await create_timer(Avatar.BLINK_SECONDS + 0.1).timeout
	_check(avatar.get_face()["mouth"] == "triste", "a newer change replaces a pending one")
	var face_meshes := avatar.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
		return m.is_in_group(&"mannequin_attachment") and _under_face(m))
	_check(not face_meshes.is_empty(), "the face has its pieces")
	var batchable := face_meshes.filter(func(m: MeshInstance3D) -> bool: return StaticMeshBatcher._is_eligible(m, avatar, false))
	_check(batchable.is_empty(), "the static batcher never merges face pieces (%d would)" % batchable.size())
	avatar.free()


func _under_face(node: Node) -> bool:
	while node != null:
		if node.name == &"Face":
			return true
		node = node.get_parent()
	return false


func _check_wander() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0.0, 1.5, 3.0)
	camera.current = true
	var avatar: Node3D = Avatar.new()
	stage.add_child(avatar)
	avatar.build(Avatar.normalize({"sex": "female"}))
	var own: Dictionary = avatar.get_face()
	var moods: Node = Wander.new()
	avatar.add_child(moods)
	await process_frame
	_check(moods.is_in_view(), "a near NPC in front of the camera is in view")
	camera.position = Vector3(0.0, 1.5, 30.0)
	_check(not moods.is_in_view(), "a far NPC is not")
	moods._wait = 0.0
	moods._process(0.1)
	await create_timer(Avatar.BLINK_SECONDS + 0.1).timeout
	_check(avatar.get_face() == own, "a far NPC keeps its face")
	moods.react("asustado", 0.3)
	await create_timer(Avatar.BLINK_SECONDS + 0.1).timeout
	_check(moods.get_mood() == "asustado" and avatar.get_face()["mouth"] == "grito", "an event shows its emotion even far")
	camera.position = Vector3(0.0, 1.5, 3.0)
	moods.set_seed(7)
	var changed := false
	for k in 12:
		moods._react_left = 0.0
		moods._wait = 0.0
		moods._process(0.1)
		changed = changed or moods.get_mood() != "asustado"
	_check(changed, "near and in view, the random moods go on")
	stage.free()
