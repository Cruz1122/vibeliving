extends Node
## NPC face moods: put it under a MannequinAvatar. Every WAIT seconds (random within
## the range) the avatar blinks into a weighted random emotion, or back to its own
## face, but only while it is near the camera and on screen; a far, hidden or
## disabled (sleeping) NPC never rebuilds its face. [method react] shows an event's
## emotion (caught by the boss, a chat) for a while, then the wander resumes.

## Seconds between two random moods.
const WAIT := Vector2(8.0, 20.0)
## Farther than this from the camera, the face does not change.
const NEAR := 12.0
## [emotion, weight]; "" is the avatar's own face.
const MOODS: Array = [["", 4.0], ["feliz", 3.0], ["pensativo", 2.0], ["cansado", 1.5],
	["sorprendido", 1.0], ["estresado", 1.0], ["triste", 0.5]]

const FaceMood := preload("res://game/world/characters/mannequins/face_mood.gd")

var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _react_left := 0.0
var _own_face: Dictionary = {}
var _mood := ""


func _ready() -> void:
	_rng.randomize()
	_wait = _rng.randf_range(WAIT.x, WAIT.y)
	var avatar := get_parent()
	if avatar != null and avatar.has_method(&"get_face"):
		_own_face = avatar.call(&"get_face")


## Shows [param emotion_id] now (with a blink) for [param seconds], then lets the
## random moods go on. Works even far away: the event is the reason to look.
func react(emotion_id: String, seconds: float = 3.0) -> void:
	_react_left = seconds
	_show(emotion_id)


## The emotion shown now ("" = the avatar's own face).
func get_mood() -> String:
	return _mood


## Seeds the random moods (tests).
func set_seed(value: int) -> void:
	_rng.seed = value


func _process(delta: float) -> void:
	if _react_left > 0.0:
		_react_left -= delta
		if _react_left <= 0.0:
			_wait = _rng.randf_range(WAIT.x, WAIT.y)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _rng.randf_range(WAIT.x, WAIT.y)
	if is_in_view():
		_show(_roll())


## True when the avatar is close to the camera and inside its view.
func is_in_view() -> bool:
	var avatar := get_parent() as Node3D
	if avatar == null or not avatar.is_visible_in_tree():
		return false
	var camera := avatar.get_viewport().get_camera_3d()
	if camera == null:
		return false
	var at := avatar.global_position + Vector3.UP * 1.5
	return camera.global_position.distance_to(at) <= NEAR and camera.is_position_in_frustum(at)


func _roll() -> String:
	var total := 0.0
	for entry: Array in MOODS:
		total += float(entry[1])
	var pick := _rng.randf() * total
	for entry: Array in MOODS:
		pick -= float(entry[1])
		if pick <= 0.0:
			return entry[0]
	return ""


func _show(emotion_id: String) -> void:
	_mood = emotion_id
	var avatar := get_parent()
	if avatar == null or not avatar.has_method(&"blink_to_face"):
		return
	var parts := FaceMood.parts(emotion_id)
	avatar.call(&"blink_to_face", parts if not parts.is_empty() else _own_face)
