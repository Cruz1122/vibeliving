extends CanvasLayer
## Attach to the player Camera3D. The separate depth buffer keeps hands out of world geometry.

signal action_finished(item: StringName)
## Emitted when the throw animation of an empty consumable ends.
signal throw_finished(item: StringName)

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
	&"furniture_box": preload("res://game/world/first_person/models/furniture_box.tscn"),
	&"waste_station_controller": preload("res://game/world/first_person/models/waste_station_controller.tscn"),
}
## Time range of the matching poses at Blender frames 14 and 19, at 24 fps.
const HOLD_START := 13.0 / 24.0
const HOLD_END := 18.0 / 24.0
## Code-built throw: wind-up, release, follow-through and settle.
const THROW_LENGTH := 0.62
const THROW_KEYS: Array[float] = [0.0, 0.14, 0.26, 0.42, THROW_LENGTH]
## Instance-local library. Imported libraries are shared, so adding the clip to
## the default one would leak it into every other instance of the model.
const THROW_LIBRARY := &"throw"
const THROW_CLIP := &"throw/throw"

@export var long_sleeves := false:
	set(value):
		long_sleeves = value
		_apply_sleeves()

@onready var _mount: Node3D = $Display/Viewport/ModelMount
@onready var _feed := $ScrollTok
@onready var _foley := $Foley
@onready var _focus_mask: ColorRect = $PhoneFocusMask

var _model: Node3D
var _animation: AnimationPlayer
var _item: StringName
var _holding := false
var _hold_seconds := 0.0
var _chips_open := false
var _use_on_equip := false
var _phone_ui := false
var _running := false
var _run_phase := 0.0
var _throwing := false


func _ready() -> void:
	equip(&"hands")


func equip(item_id: StringName) -> bool:
	if not MODELS.has(item_id) or item_id == _item:
		return false
	_holding = false
	_phone_ui = false
	_use_on_equip = false
	_throwing = false
	_foley.reset()
	_feed.close_feed()
	if is_instance_valid(_model):
		_mount.remove_child(_model)
		_model.queue_free()

	_item = item_id
	_model = MODELS[item_id].instantiate()
	_mount.add_child(_model)
	_apply_sleeves()
	if _item == &"potato_chips":
		# Every packet is a new instance: it starts sealed even if the previous
		# one was already open.
		_chips_open = false
		_apply_bag_state()
	_animation = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _item == &"hands":
		_prepare_run()
	_animation.animation_finished.connect(_on_animation_finished)
	# Imported resources are shared, so leave the original loop configuration intact.
	_animation.play(&"equip")
	_animation.advance(0.0)
	return true


func play_gesture(item_id: StringName) -> bool:
	if item_id == _item:
		return use_equipped()
	if not equip(item_id):
		return false
	_use_on_equip = true
	return true


func show_phone_ui(item: StringName, texture: Texture2D) -> MeshInstance3D:
	equip(item)
	_feed.close_feed()
	_phone_ui = true
	_prepare_phone_tap()
	_animation.play(&"phone_read")
	_animation.advance(0.0)
	var screen := _model.find_child("phone_screen", true, false) as MeshInstance3D
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	screen.material_override = material
	show()
	return screen


func lower_phone_ui(screen: MeshInstance3D) -> void:
	if not _phone_ui:
		return
	_phone_ui = false
	if is_instance_valid(screen):
		screen.material_override = null
	_animation.play(&"phone_lower", 0.08)


func set_phone_focus(screen: MeshInstance3D, amount: float, reduce_motion: bool) -> void:
	var camera := get_display_camera()
	_focus_mask.visible = is_instance_valid(screen) and amount > 0.0
	if not _focus_mask.visible:
		camera.transform = Transform3D.IDENTITY
		return

	var face := screen.get_aabb()
	var center := screen.global_transform * face.get_center()
	var basis := screen.global_basis.orthonormalized()
	var height := (screen.global_basis.y * face.size.y).length()
	var distance := height / (2.0 * tan(deg_to_rad(camera.fov * 0.5)) * 1.015)
	var focused := Transform3D(basis, center + basis.z * distance)
	var zoom := (1.0 if amount >= 0.9 else 0.0) if reduce_motion else amount
	camera.transform = Transform3D.IDENTITY.interpolate_with(focused, zoom)

	var viewport_size := camera.get_viewport().get_visible_rect().size
	var aperture := Rect2(camera.unproject_position(center), Vector2.ZERO)
	for x in [face.position.x, face.end.x]:
		for y in [face.position.y, face.end.y]:
			var corner := screen.global_transform * Vector3(x, y, face.position.z)
			aperture = aperture.expand(camera.unproject_position(corner))
	var material := _focus_mask.material as ShaderMaterial
	material.set_shader_parameter(&"screen_min", aperture.position / viewport_size)
	material.set_shader_parameter(&"screen_max", aperture.end / viewport_size)
	material.set_shader_parameter(&"strength", amount)


func play_phone_swipe(forward: bool) -> void:
	if not _phone_ui:
		return
	var duration := _animation.get_animation(&"touch/swipe").length
	var speed := duration / 0.35
	_animation.play(&"touch/swipe", 0.04, speed if forward else -speed, not forward)
	_animation.seek(0.0 if forward else duration, true)


func play_phone_tap() -> void:
	if _phone_ui and _animation.current_animation != &"touch/swipe":
		_animation.play(&"touch/tap", 0.045)


func _prepare_phone_tap() -> void:
	if _animation.has_animation_library(&"touch"):
		return
	var swipe := _animation.get_animation(&"phone_scroll")
	var physical_swipe := swipe.duplicate() as Animation
	var tap := Animation.new()
	tap.length = 0.36
	var held_pose := _animation.get_animation(&"phone_read")
	for track in swipe.get_track_count():
		var path := swipe.track_get_path(track)
		var type := swipe.track_get_type(track)
		if type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			continue
		var target := tap.add_track(type)
		tap.track_set_path(target, path)
		tap.track_set_interpolation_type(target, Animation.INTERPOLATION_CUBIC)
		var wrist_left := String(path).contains("left_wrist")
		var idle_track := held_pose.find_track(path, type)
		var base := held_pose if idle_track >= 0 else swipe
		var base_track := idle_track if idle_track >= 0 else track
		var times := [0.0, 0.15, 0.205, tap.length]
		if type == Animation.TYPE_POSITION_3D:
			var rest := base.position_track_interpolate(base_track, 0.045)
			var touch := swipe.position_track_interpolate(track, 0.237) if wrist_left else rest
			if wrist_left:
				touch.z -= 0.031
				for key in swipe.track_get_key_count(track):
					var position: Vector3 = swipe.track_get_key_value(track, key)
					var phase := swipe.track_get_key_time(track, key) / swipe.length
					position.z -= sin(PI * phase) * 0.042
					physical_swipe.track_set_key_value(track, key, position)
			for i in times.size():
				tap.position_track_insert_key(target, times[i], touch if i in [1, 2] else rest)
		else:
			var rest := base.rotation_track_interpolate(base_track, 0.045)
			var touch := swipe.rotation_track_interpolate(track, 0.237) if wrist_left else rest
			for i in times.size():
				tap.rotation_track_insert_key(target, times[i], touch if i in [1, 2] else rest)
	var library := AnimationLibrary.new()
	library.add_animation(&"tap", tap)
	library.add_animation(&"swipe", physical_swipe)
	_animation.add_animation_library(&"touch", library)


func get_display_camera() -> Camera3D:
	return $Display/Viewport/Camera


func get_equipped_item() -> StringName:
	return _item


## True while the empty consumable throw clip is playing.
func is_throwing() -> bool:
	return _throwing


func set_running(running: bool) -> void:
	_running = running


func _prepare_run() -> void:
	var idle := _animation.get_animation(&"idle")
	var run := Animation.new()
	run.length = 0.54
	run.loop_mode = Animation.LOOP_LINEAR
	for track in idle.get_track_count():
		var path := idle.track_get_path(track)
		var joint := String(path)
		if not joint.contains("wrist"):
			continue
		var kind := idle.track_get_type(track)
		if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			continue
		var target := run.add_track(kind)
		run.track_set_path(target, path)
		run.track_set_interpolation_type(target, Animation.INTERPOLATION_CUBIC)
		var side := -1.0 if joint.contains("left_wrist") else 1.0
		for key in 9:
			var time := key * run.length / 8.0
			var stride := sin(TAU * key / 8.0) * side
			if kind == Animation.TYPE_POSITION_3D:
				var rest := idle.position_track_interpolate(track, 0.045)
				run.position_track_insert_key(target, time, rest + Vector3(-side * 0.025, 0.038 + stride * 0.036, -stride * 0.064))
			else:
				var rest := idle.rotation_track_interpolate(track, 0.045)
				run.rotation_track_insert_key(target, time, rest * Quaternion.from_euler(Vector3(stride * 0.23, 0, -side * 0.09)))
	var library := AnimationLibrary.new()
	library.add_animation(&"run", run)
	_animation.add_animation_library(&"locomotion", library)


## Builds the throw clip from the idle pose and caches it on the item's player.
## Imported models have no throw clip, so it is synthesized like the run loop.
func _prepare_throw() -> void:
	if _animation.has_animation(THROW_CLIP):
		return
	var idle := _animation.get_animation(&"idle")
	if idle == null:
		return
	var throw := Animation.new()
	throw.length = THROW_LENGTH
	var left_hand := _item == &"potato_chips"
	var wrist_path := ""
	for track in idle.get_track_count():
		var path := idle.track_get_path(track)
		var joint := String(path)
		# Idle also carries tracks for descendants of the wrist (bag seal,
		# chip). Only the hand root is a throw track.
		if not (joint.ends_with("left_wrist") or joint.ends_with("right_wrist")):
			continue
		var kind := idle.track_get_type(track)
		if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			continue
		var throwing := joint.ends_with("left_wrist") == left_hand
		if throwing and kind == Animation.TYPE_POSITION_3D:
			wrist_path = joint
		var target := throw.add_track(kind)
		throw.track_set_path(target, path)
		throw.track_set_interpolation_type(target, Animation.INTERPOLATION_CUBIC)
		for index in THROW_KEYS.size():
			var time := THROW_KEYS[index]
			if kind == Animation.TYPE_POSITION_3D:
				var rest := idle.position_track_interpolate(track, 0.045)
				throw.position_track_insert_key(target, time, rest + _throw_offset(index, throwing))
			else:
				var rest := idle.rotation_track_interpolate(track, 0.045)
				throw.rotation_track_insert_key(
					target, time, rest * Quaternion.from_euler(_throw_tilt(index, throwing))
				)
	var held := _model.find_child("held_item", true, false) as Node3D
	if held != null and not wrist_path.is_empty():
		_throw_item_tracks(throw, held, wrist_path + "/item_socket/held_item")
	var library := AnimationLibrary.new()
	library.add_animation(&"throw", throw)
	_animation.add_animation_library(THROW_LIBRARY, library)


## Hand offset at key [param index]: 0 rest, 1 wind-up, 2 release, 3 follow, 4 settle.
func _throw_offset(index: int, throwing: bool) -> Vector3:
	var arm: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.03, 0.07, 0.10), Vector3(-0.02, -0.01, -0.26),
		Vector3(0.0, -0.05, -0.12), Vector3.ZERO,
	]
	var support: Array[Vector3] = [
		Vector3.ZERO, Vector3(0, 0, 0.02), Vector3(0, 0, -0.03), Vector3(0, 0, -0.01), Vector3.ZERO,
	]
	return arm[index] if throwing else support[index]


func _throw_tilt(index: int, throwing: bool) -> Vector3:
	var arm: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.55, 0.15, 0), Vector3(-0.65, -0.12, 0),
		Vector3(-0.35, 0, 0), Vector3.ZERO,
	]
	var support: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.10, 0, 0), Vector3(-0.12, 0, 0), Vector3.ZERO, Vector3.ZERO,
	]
	return arm[index] if throwing else support[index]


## Sends the packet or can out of the hand and hides it at the release frame.
func _throw_item_tracks(throw: Animation, held: Node3D, path: String) -> void:
	var position := throw.add_track(Animation.TYPE_POSITION_3D)
	throw.track_set_path(position, path)
	throw.track_set_interpolation_type(position, Animation.INTERPOLATION_CUBIC)
	var rest := held.position
	throw.position_track_insert_key(position, 0.0, rest)
	throw.position_track_insert_key(position, 0.14, rest + Vector3(0, 0, 0.08))
	throw.position_track_insert_key(position, 0.26, rest + Vector3(0, 0, -0.55))
	throw.position_track_insert_key(position, 0.33, rest + Vector3(0, 0, -0.90))
	throw.position_track_insert_key(position, THROW_LENGTH, rest + Vector3(0, 0, -0.90))
	var scale := throw.add_track(Animation.TYPE_SCALE_3D)
	throw.track_set_path(scale, path)
	throw.track_set_interpolation_type(scale, Animation.INTERPOLATION_CUBIC)
	var size := held.scale
	throw.scale_track_insert_key(scale, 0.0, size)
	throw.scale_track_insert_key(scale, 0.26, size)
	throw.scale_track_insert_key(scale, 0.33, size * 0.001)
	throw.scale_track_insert_key(scale, THROW_LENGTH, size * 0.001)


func _update_run(delta: float) -> void:
	var animation := _animation.current_animation
	var offset := Vector3.ZERO
	if _item == &"hands":
		if _running and animation == &"idle":
			_animation.play(&"locomotion/run", 0.14)
		elif not _running and animation == &"locomotion/run":
			_animation.play(&"idle", 0.16)
	elif _running and animation == &"idle" and not _phone_ui:
		_run_phase = fposmod(_run_phase + delta * TAU / 0.54, TAU)
		offset = Vector3(sin(_run_phase) * 0.011, -cos(2.0 * _run_phase) * 0.010, 0)
	_mount.position = _mount.position.lerp(offset, 1.0 - exp(-15.0 * delta))


func reset_chips_bag() -> void:
	_chips_open = false
	if _item == &"potato_chips":
		_apply_bag_state()


func use_equipped(hold: bool = false) -> bool:
	if not is_instance_valid(_animation):
		return false
	if _animation.current_animation in [&"phone_read", &"phone_scroll"]:
		_feed.close_feed()
		_animation.play(&"phone_lower", 0.10)
		return true
	if _animation.current_animation not in [&"idle", &"locomotion/run"]:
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


## Plays the throw of an empty consumable packet or can. The owner removes the
## inventory instance when [signal throw_finished] arrives, so the count does
## not drop while the animation is still visible.
func play_throw() -> bool:
	if not is_instance_valid(_animation) or _throwing:
		return false
	if _item not in [&"potato_chips", &"speedmin"]:
		return false
	_holding = false
	_throwing = true
	_feed.close_feed()
	_prepare_throw()
	if not _animation.has_animation(THROW_CLIP):
		_throwing = false
		return false
	_animation.play(THROW_CLIP, 0.05)
	return true


func release_use() -> void:
	if not _holding:
		return
	_holding = false
	var vapor := _model.find_child("vapor_amount", true, false) as Node3D
	if vapor:
		vapor.scale = Vector3.ONE * lerpf(1.0, 2.0, clampf(_hold_seconds / 2.0, 0.0, 1.0))
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		release_use()


func _process(delta: float) -> void:
	if not is_instance_valid(_animation):
		return
	_update_run(delta)
	if _animation.current_animation == &"phone_scroll" and not _phone_ui:
		var progress := _animation.current_animation_position / _animation.current_animation_length
		if _animation.get_playing_speed() < 0.0:
			progress = 1.0 - progress
		_feed.update_scroll(progress)
	if _holding:
		var current := _animation.current_animation_position
		var next := current + delta
		_hold_seconds += maxf(0.0, next - maxf(current, HOLD_START))
		if next >= HOLD_END:
			_animation.advance(HOLD_END - current)
			_animation.seek(HOLD_START + fposmod(next - HOLD_START, HOLD_END - HOLD_START), true)
		else:
			_animation.advance(delta)
	if _animation.is_playing():
		_foley.sync(_item, _animation.current_animation, _animation.current_animation_position, _holding)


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
	if animation_name == THROW_CLIP:
		# The owner removes the inventory instance and equips hands.
		_throwing = false
		throw_finished.emit(_item)
	elif animation_name == &"open":
		_chips_open = true
		_apply_bag_state()
		_animation.play(&"use", 0.06)
	elif animation_name == &"use" and _item.begins_with("phone_"):
		_feed.open_on(_model.find_child("phone_screen", true, false))
		_animation.play(&"phone_read", 0.08)
	elif animation_name in [&"phone_scroll", &"touch/swipe", &"touch/tap"]:
		if not _phone_ui:
			_feed.update_scroll(1.0)
		_animation.play(&"phone_read", 0.06)
	elif animation_name == &"phone_read":
		_animation.play(&"phone_read")
	elif animation_name == &"idle":
		_animation.play(&"idle")
	else:
		_animation.play(&"idle", 0.06)
		if animation_name == &"equip" and _use_on_equip:
			_use_on_equip = false
			use_equipped()
		elif animation_name == &"use":
			action_finished.emit(_item)
