extends Node3D
## Advances the RGB phase for one prepared laptop and recolours its materials.
## Tier-2 uses StandardMaterial3D emission; the Behemoth emblem uses a
## ShaderMaterial driven by its `tint` uniform. Freed materials are dropped.

var _materials: Array[Material] = []
var _phase := 0.0
var _notifier: VisibleOnScreenNotifier3D


## [param seen_box] is the laptop's box in this node's space. The colours only animate while
## a camera can see it: a laptop off screen costs nothing (A21-018).
func setup(materials: Array[Material], offset: float, seen_box := AABB()) -> void:
	_materials = materials
	_phase = offset
	if seen_box.size == Vector3.ZERO:
		return
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.name = "SeenNotifier"
	_notifier.aabb = seen_box
	_notifier.screen_entered.connect(set_process.bind(true))
	_notifier.screen_exited.connect(set_process.bind(false))
	add_child(_notifier)
	set_process(false)  # Until a camera reports it on screen.


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * 0.28, 1.0)
	var color := Color.from_hsv(_phase, 0.85, 1.0)
	for index in range(_materials.size() - 1, -1, -1):
		var material := _materials[index]
		if not is_instance_valid(material):
			_materials.remove_at(index)
			continue
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter(&"tint", color)
		elif material is StandardMaterial3D:
			(material as StandardMaterial3D).emission = color
