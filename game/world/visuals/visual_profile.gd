extends Node3D
## Mounts the shared VibeLiving look: sky, ambient light, tonemap and the
## day/night cycle that owns the shadow-casting sun and the moon.
##
## The profile is deliberately a singleton: a scene may instance it more than once
## (for example a world scene that already carries it plus a wrapper scene that
## also adds it), and only the first instance created may stay in the tree. A
## duplicate would register a second WorldEnvironment and a second
## DirectionalLight3D, doubling the sun and splitting the shadow atlas.

const GROUP: StringName = &"vibeliving_visual_profile"

static var _next_serial: int = 0
var _serial: int = 0


func _init() -> void:
	_next_serial += 1
	_serial = _next_serial


func _ready() -> void:
	if _winner() != self:
		queue_free()
		return
	# A profile created earlier can enter the tree after a newer one. Keep the
	# documented rule (the oldest creation wins) by retiring the duplicates that
	# already passed their own _ready().
	for node in get_tree().get_nodes_in_group(GROUP):
		if node != self and is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()


## Makes the profile's day/night cycle follow [param clock]. The composition
## root binds the live profile; a duplicate profile frees itself in `_ready()`.
func bind_clock(clock: GameClock) -> void:
	var cycle := get_node_or_null(^"DayNightCycle")
	if cycle != null:
		cycle.bind_clock(clock)


## Sets the shared directional shadow draw distance on the cycle. The cycle
## clamps it to its documented range and applies it to both the sun and moon, so
## graphics presets can scale shadow range from one call.
func set_shadow_distance(distance: float) -> void:
	var cycle := get_node_or_null(^"DayNightCycle") as DayNightCycle
	if cycle != null:
		cycle.shadow_max_distance = distance


## The oldest live profile owns the look. Creation order is stable even when two
## profiles enter the tree in the same frame, and queued nodes are skipped so a
## replacement in the same frame is not left without a profile.
func _winner() -> Node:
	var best: Node = null
	var best_serial := 0x7fffffff
	for node in get_tree().get_nodes_in_group(GROUP):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var serial := int(node.get(&"_serial"))
		if serial < best_serial:
			best_serial = serial
			best = node
	return best
