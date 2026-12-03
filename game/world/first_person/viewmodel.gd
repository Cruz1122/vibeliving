extends CanvasLayer
## Attach to the player Camera3D. The separate depth buffer keeps hands out of world geometry.

const MODELS := {
	&"hands": preload("res://game/world/first_person/models/hands.glb"),
	&"speedmin": preload("res://game/world/first_person/models/speedmin.glb"),
	&"potato_chips": preload("res://game/world/first_person/models/potato_chips.glb"),
	&"phone_tier1": preload("res://game/world/first_person/models/phone_tier1.glb"),
	&"phone_tier2": preload("res://game/world/first_person/models/phone_tier2.glb"),
	&"phone_tier3": preload("res://game/world/first_person/models/phone_tier3.glb"),
	&"vape_tier1": preload("res://game/world/first_person/models/vape_tier1.glb"),
	&"vape_tier2": preload("res://game/world/first_person/models/vape_tier2.glb"),
	&"vape_tier3": preload("res://game/world/first_person/models/vape_tier3.glb"),
}
## Time range of the matching poses at Blender frames 14 and 19, at 24 fps.
const HOLD_START := 13.0 / 24.0
const HOLD_END := 18.0 / 24.0

@export var long_sleeves := false:
	set(value):
		long_sleeves = value
		_apply_sleeves()

@onready var _mount: Node3D = $Display/Viewport/ModelMount
@onready var _feed := $ScrollTok

var _model: Node3D
var _animation: AnimationPlayer
var _item: StringName
var _holding := false
var _hold_seconds := 0.0
var _chips_open := false


func _ready() -> void:
	equip(&"hands")


func equip(item_id: StringName) -> bool:
	if not MODELS.has(item_id) or item_id == _item:
		return false
	_holding = false
	_feed.close_feed()
	if is_instance_valid(_model):
		_mount.remove_child(_model)
		_model.queue_free()

	_item = item_id
	_model = MODELS[item_id].instantiate()
	_mount.add_child(_model)
	_apply_sleeves()
	if _item == &"potato_chips":
		_apply_bag_state()
	_animation = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animation.animation_finished.connect(_on_animation_finished)
	# Imported resources are shared, so leave the original loop configuration intact.
	_animation.play(&"equip")
	_animation.advance(0.0)
	return true


func use_equipped(hold: bool = false) -> bool:
	if not is_instance_valid(_animation):
		return false
	if _animation.current_animation in [&"phone_read", &"phone_scroll"]:
		_feed.close_feed()
		_animation.play(&"phone_lower", 0.10)
		return true
	if _animation.current_animation != &"idle":
		return false
	if _item == &"potato_chips" and not _chips_open:
		_animation.play(&"open", 0.06)
		return true
	_hold_seconds = 0.0
	_holding = hold and (_item == &"speedmin" or _item.begins_with("vape_"))
	var vapor := _model.find_child("vapor_amount", true, false) as Node3D
	if vapor:
		vapor.scale = Vector3.ONE
	var playback_speed := 1.3 if _item == &"hands" else 1.0
	_animation.play(&"use", 0.08, playback_speed)
	if _holding:
		_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return true


func scroll_phone(forward: bool = true) -> bool:
	if not is_instance_valid(_animation) or _animation.current_animation != &"phone_read":
		return false
	if not _feed.begin_scroll(forward):
		return false
	if forward:
		_animation.play(&"phone_scroll", 0.04)
	else:
		_animation.play_backwards(&"phone_scroll", 0.04)
	return true


func release_use() -> void:
	if not _holding:
		return
	_holding = false
	var vapor := _model.find_child("vapor_amount", true, false) as Node3D
	if vapor:
		vapor.scale = Vector3.ONE * lerpf(1.0, 2.0, clampf(_hold_seconds / 2.0, 0.0, 1.0))
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func _process(delta: float) -> void:
	if is_instance_valid(_animation) and _animation.current_animation == &"phone_scroll":
		var progress := _animation.current_animation_position / _animation.current_animation_length
		if _animation.get_playing_speed() < 0.0:
			progress = 1.0 - progress
		_feed.update_scroll(progress)
	if not _holding:
		return
	var current := _animation.current_animation_position
	var next := current + delta
	_hold_seconds += maxf(0.0, next - maxf(current, HOLD_START))
	if next >= HOLD_END:
		_animation.advance(HOLD_END - current)
		_animation.seek(HOLD_START + fposmod(next - HOLD_START, HOLD_END - HOLD_START), true)
	else:
		_animation.advance(delta)


func _apply_sleeves() -> void:
	if not is_instance_valid(_model):
		return
	for sleeve_name in ["left_sleeve", "right_sleeve"]:
		var sleeve := _model.find_child(sleeve_name, true, false) as MeshInstance3D
		sleeve.visible = long_sleeves


func _apply_bag_state() -> void:
	_model.find_child("bag_seal", true, false).visible = not _chips_open
	var bag := _model.find_child("held_item", true, false) as MeshInstance3D
	bag.set_blend_shape_value(bag.find_blend_shape_by_name(&"seal_pinch"), 0.0 if _chips_open else 1.0)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == &"open":
		_chips_open = true
		_apply_bag_state()
		_animation.play(&"use", 0.06)
	elif animation_name == &"use" and _item.begins_with("phone_"):
		_feed.open_on(_model.find_child("phone_screen", true, false))
		_animation.play(&"phone_read", 0.08)
	elif animation_name == &"phone_scroll":
		_feed.update_scroll(1.0)
		_animation.play(&"phone_read", 0.06)
	elif animation_name == &"phone_read":
		_animation.play(&"phone_read")
	elif animation_name == &"idle":
		_animation.play(&"idle")
	else:
		_animation.play(&"idle", 0.06)
