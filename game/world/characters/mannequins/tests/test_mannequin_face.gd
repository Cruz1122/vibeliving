extends SceneTree
## The emotion catalog only uses piece ids that exist.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_face.gd

const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")

const EXPECTED_EMOTIONS: PackedStringArray = [
	"feliz", "enamorado", "sorprendido", "estresado", "furioso",
	"cansado", "pensativo", "triste", "mareado", "asustado",
]


func _initialize() -> void:
	var failed := false
	var ids := Face.emotion_ids()
	if ids.size() != EXPECTED_EMOTIONS.size():
		push_error("emotion count %d" % ids.size())
		failed = true
	for id in EXPECTED_EMOTIONS:
		if not ids.has(id):
			push_error("missing emotion %s" % id)
			failed = true
			continue
		var parts: Dictionary = Face.emotion(id)
		if not Face.BROWS.has(String(parts["brows"])):
			push_error("%s brows" % id)
			failed = true
		if not Face.EYES.has(String(parts["eyes"])):
			push_error("%s eyes" % id)
			failed = true
		if not Face.MOUTHS.has(String(parts["mouth"])):
			push_error("%s mouth" % id)
			failed = true
		for extra: String in parts["extras"]:
			if not Face.EXTRAS.has(extra):
				push_error("%s extra %s" % [id, extra])
				failed = true
	if not Face.emotion("no-existe").is_empty():
		push_error("unknown emotion should be empty")
		failed = true
	if failed:
		quit(1)
		return
	print("PASS test_mannequin_face")
	quit(0)
