extends CanvasLayer
## Attach to the player Camera3D. The hands and held items render in the world
## pass, so world lights and shadows reach them like any other mesh. `Rig`
## follows the host camera every frame; its `Camera` never renders and only
## defines the viewmodel projection for the phone focus mask and screen picking.

signal action_finished(item: StringName)
## Emitted when the throw animation of an empty consumable ends.
signal throw_finished(item: StringName)
## Emitted while a held use stays in the drinking pose, once per completed
## [code]tick_seconds[/code] passed to [method use_equipped]. A partial tick on
## release emits nothing.
signal hold_ticked(item: StringName)
signal phone_raised()
signal flashlight_toggled(on: bool)

const CoplanarParts := preload("res://game/world/visuals/coplanar_parts.gd")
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
## Phone flashlight: a spot light riding the player camera, a little right of and
## below the eye where the phone sits in view, aimed straight ahead.
const FLASHLIGHT_OFFSET := Vector3(0.14, -0.12, -0.10)
const FLASHLIGHT_RANGE := 24.0
const FLASHLIGHT_ANGLE := 38.0
const FLASHLIGHT_ENERGY := 1.6
const FLASHLIGHT_COLOR := Color(0.9, 0.95, 1.0)
## Held items sit alone on render layer 20, which the flashlight does not cull in:
## the phone must not be floodlit by its own light, only by the world's.
const HELD_LAYER := 1 << 19
const FLASHLIGHT_LED_POSITION := Vector3(0.02, 0.066, -0.0066)
const FLASHLIGHT_LED_RADIUS := 0.0045
const FLASHLIGHT_ATTENUATION := 0.9
const FLASHLIGHT_ANGLE_ATTENUATION := 1.6
## Time range of the matching poses at Blender frames 14 and 19, at 24 fps.
const HOLD_START := 13.0 / 24.0
const HOLD_END := 18.0 / 24.0
## Code-built throw: wind-up, release, follow-through and settle.
const THROW_LENGTH := 0.88
const THROW_RELEASE := 0.33
const THROW_KEYS: Array[float] = [0.0, 0.20, THROW_RELEASE, 0.46, THROW_LENGTH]
## Instance-local library. Imported libraries are shared, so adding the clip to
## the default one would leak it into every other instance of the model.
const THROW_LIBRARY := &"throw"
const THROW_CLIP := &"throw/throw"
## Viewmodel materials squeeze their clip depth toward the near plane: any
## distance lands closer than near / (1 - DEPTH_SCALE), about 7 cm, so a wall the
## 0.35 m player capsule touches cannot cut through the hands.
const DEPTH_SCALE := 0.3
## Run cycle: 12 segments keep the wrist curves smooth at any refresh rate.
## The loop seam repeats the first key so both value and slope are continuous.
const RUN_LENGTH := 0.58
const RUN_SEGMENTS := 12
const RUN_SWING := 0.056
const RUN_LIFT := 0.012
const RUN_ALTERNATING_LIFT := 0.008
const RUN_SWAY := 0.010
const RUN_ROLL := 0.16
const RUN_ENTER_FADE := 0.18
const RUN_EXIT_FADE := 0.20
## Critically damped-ish spring for the hand/item mount: no snap on a run toggle.
const BOB_STIFFNESS := 120.0
const BOB_DAMPING := 18.0
const BOB_ITEM := Vector3(0.006, 0.007, 0.0)
const BOB_HANDS := Vector3(0.0035, 0.0042, 0.0)

@export var long_sleeves := false:
	set(value):
		long_sleeves = value
		_apply_sleeves()

@onready var _rig: Node3D = $Rig
@onready var _camera: Camera3D = $Rig/Camera
@onready var _mount: Node3D = $Rig/ModelMount
@onready var _feed := $ScrollTok
@onready var _foley := $Foley
@onready var _focus_mask: ColorRect = $PhoneFocusMask

var _model: Node3D
var _animation: AnimationPlayer
var _item: StringName
var _holding := false
var _hold_seconds := 0.0
var _hold_tick_seconds := 0.0
var _hold_ticks := 0
var _chips_open := false
var _use_on_equip := false
var _phone_ui := false
var _phone_raised := false
var _running := false
var _run_phase := 0.0
var _throwing := false
var _released_item: Node3D
var _release_pose := Transform3D.IDENTITY
var _release_velocity := Vector3.ZERO
var _bob_offset := Vector3.ZERO
var _bob_velocity := Vector3.ZERO
## Where the phone focus would put the eye, in rig space. The eye is the host
## camera and cannot move, so the mount moves by the inverse instead.
var _focus_pose := Transform3D.IDENTITY
var _projected_fov := 0.0
## Every material of the equipped model that carries the viewmodel projection, so a FOV change
## updates them directly instead of walking the model's subtree again.
var _fov_materials: Array[Material] = []
var _projection_walks := 0
var _projections: Dictionary[BaseMaterial3D, BaseMaterial3D] = {}
var _avatar_skin: StandardMaterial3D
## Swapped-out models waiting for queue_free; freed with the viewmodel if it goes first.
var _retired_models: Array[Node] = []
## The worn top's colour for the long sleeves; alpha 0 keeps the authored one.
var _sleeve_color := Color(0, 0, 0, 0)
var _flashlight: SpotLight3D
var _flashlight_led: MeshInstance3D
var _flashlight_shadows := false
var _flashlight_on := false


func _ready() -> void:
	# Run after the player controller so the rig copies this frame's camera pose.
	process_priority = 100
	visibility_changed.connect(_sync_rig_visibility)
	_sync_rig_visibility()
	# The host camera is already smoothed by the player, so the rig follows it live.
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow_host()
	# A sibling of the viewmodel under the host camera, not a child: the hands
	# take no private light, and this one lights the real world from the eye.
	_flashlight = _make_flashlight()
	get_parent().add_child.call_deferred(_flashlight)
	tree_exiting.connect(_flashlight.queue_free)
	equip(&"hands")


func equip(item_id: StringName) -> bool:
	if not MODELS.has(item_id) or item_id == _item:
		return false
	_holding = false
	_phone_ui = false
	_phone_raised = false
	_use_on_equip = false
	_throwing = false
	_released_item = null
	set_flashlight(false)
	_foley.reset()
	_feed.close_feed()
	if is_instance_valid(_model):
		_mount.remove_child(_model)
		_model.queue_free()
		_retired_models = _retired_models.filter(is_instance_valid)
		_retired_models.append(_model)

	_item = item_id
	_model = MODELS[item_id].instantiate()
	_mount.add_child(_model)
	CoplanarParts.apply(_model, item_id)
	if _item.begins_with("phone_"):
		# Hold the case below the display on all three models.
		for part in ["right_forearm", "right_sleeve"]:
			var mesh := _model.find_child(part, true, false) as MeshInstance3D
			mesh.position.y -= 0.024
			mesh.position.z -= 0.010
	_apply_sleeves()
	_apply_avatar_skin()
	if _item == &"potato_chips":
		# Every packet is a new instance: it starts sealed even if the previous
		# one was already open.
		_chips_open = false
		_apply_bag_state()
	_flashlight_led = _add_flashlight_led()
	_project_model()
	_animation = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _item == &"hands":
		_prepare_run()
	_animation.animation_finished.connect(_on_animation_finished)
	# Imported resources are shared, so leave the original loop configuration intact.
	_animation.play(&"equip")
	_animation.advance(0.0)
	return true


## Equips [param item_id], or returns to empty hands when it is already the
## equipped item (the same press puts it away).
func toggle_equip(item_id: StringName) -> bool:
	return equip(&"hands" if item_id == _item and item_id != &"hands" else item_id)


## Flips the phone flashlight. Does nothing (and returns false) unless a phone is
## equipped; the light is runtime state only and is never saved.
func toggle_flashlight() -> bool:
	if not _item.begins_with("phone_"):
		return false
	set_flashlight(not _flashlight_on)
	return true


func set_flashlight(on: bool) -> void:
	on = on and _item.begins_with("phone_")
	if on == _flashlight_on:
		return
	_flashlight_on = on
	_flashlight.visible = visible and on
	if is_instance_valid(_flashlight_led):
		_flashlight_led.visible = on
	flashlight_toggled.emit(on)


func is_flashlight_on() -> bool:
	return _flashlight_on


## A spot shadow is an extra depth pass; the session turns it off on the
## lower graphics presets.
func set_flashlight_shadows(enabled: bool) -> void:
	_flashlight_shadows = enabled
	_flashlight.shadow_enabled = enabled


func get_flashlight() -> SpotLight3D:
	return _flashlight


## A small emissive dot on the phone's back, near the top where the camera
## module is, so it rides the hand animation with the phone body.
func _add_flashlight_led() -> MeshInstance3D:
	var body := _model.find_child("held_item", true, false) as MeshInstance3D
	if body == null or not _item.begins_with("phone_"):
		return null
	var led := MeshInstance3D.new()
	led.name = "FlashlightLed"
	var dot := SphereMesh.new()
	dot.radius = FLASHLIGHT_LED_RADIUS
	dot.height = FLASHLIGHT_LED_RADIUS * 2.0
	dot.radial_segments = 8
	dot.rings = 4
	led.mesh = dot
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = FLASHLIGHT_COLOR
	material.emission_enabled = true
	material.emission = FLASHLIGHT_COLOR
	material.emission_energy_multiplier = 3.0
	led.material_override = material
	led.position = FLASHLIGHT_LED_POSITION
	led.visible = _flashlight_on
	body.add_child(led)
	return led


func _make_flashlight() -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = "PhoneFlashlight"
	light.position = FLASHLIGHT_OFFSET
	light.visible = false
	light.light_color = FLASHLIGHT_COLOR
	light.light_energy = FLASHLIGHT_ENERGY
	light.spot_range = FLASHLIGHT_RANGE
	light.spot_angle = FLASHLIGHT_ANGLE
	light.spot_attenuation = FLASHLIGHT_ATTENUATION
	light.spot_angle_attenuation = FLASHLIGHT_ANGLE_ATTENUATION
	light.light_cull_mask = 0xFFFFF & ~HELD_LAYER
	light.shadow_enabled = _flashlight_shadows
	light.shadow_bias = 0.05
	return light


func play_gesture(item_id: StringName) -> bool:
	if item_id == _item:
		return use_equipped()
	if not equip(item_id):
		return false
	_use_on_equip = true
	return true


## Seconds of the held model's equip and use clips: the most a play_gesture() takes.
func get_gesture_seconds() -> float:
	var seconds := 0.0
	if is_instance_valid(_animation):
		for clip: StringName in [&"equip", &"use"]:
			if _animation.has_animation(clip):
				seconds += _animation.get_animation(clip).length
	return seconds


func show_phone_ui(item: StringName, texture: Texture2D) -> MeshInstance3D:
	equip(item)
	_feed.close_feed()
	_phone_ui = true
	_phone_raised = false
	_model.position.y = 0.025
	_prepare_phone_tap()
	if _animation.current_animation != &"equip":
		_animation.play(&"use", 0.10)
	var screen := _model.find_child("phone_screen", true, false) as MeshInstance3D
	# The display is a UI texture, not a lit surface: unshaded keeps it readable
	# at night. The body and the hands still take the world light.
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	screen.material_override = _projected(_with_projection(material))
	show()
	return screen


func is_phone_ready() -> bool:
	return _phone_ui and _phone_raised


func lower_phone_ui(screen: MeshInstance3D) -> void:
	if not _phone_ui:
		return
	_phone_ui = false
	_model.position.y = 0.0
	if is_instance_valid(screen):
		screen.material_override = null
	_animation.play(&"phone_lower" if _phone_raised else &"idle", 0.10)
	_phone_raised = false


func set_phone_focus(screen: MeshInstance3D, amount: float, reduce_motion: bool) -> void:
	var camera := get_display_camera()
	_focus_mask.visible = is_instance_valid(screen) and amount > 0.0
	if not _focus_mask.visible:
		_focus_pose = Transform3D.IDENTITY
		_place_mount()
		return

	# Rig-space pose of the screen as the unfocused mount holds it, so the
	# focus never feeds back into its own target.
	var held := _bob_transform() * _mount.global_transform.affine_inverse() * screen.global_transform
	var face := screen.get_aabb()
	var basis := held.basis.orthonormalized()
	var height := (held.basis.y * face.size.y).length()
	var distance := height / (2.0 * tan(deg_to_rad(camera.fov * 0.5)) * 1.015)
	var focused := Transform3D(basis, held * face.get_center() + basis.z * distance)
	var zoom := (1.0 if amount >= 0.9 else 0.0) if reduce_motion else amount
	_focus_pose = Transform3D.IDENTITY.interpolate_with(focused, zoom)
	_place_mount()

	var center := screen.global_transform * face.get_center()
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
				touch += Vector3(-0.021, -0.019, -0.031)
				for key in swipe.track_get_key_count(track):
					var position: Vector3 = swipe.track_get_key_value(track, key)
					var phase := swipe.track_get_key_time(track, key) / swipe.length
					position += Vector3(-0.021, -0.019, -0.042) * sin(PI * phase)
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


## Viewmodel projection: same pose as the host camera, its own FOV. Writing its
## `fov` reaches every viewmodel material on the next frame.
func get_display_camera() -> Camera3D:
	return $Rig/Camera


func get_equipped_item() -> StringName:
	return _item


func is_equipping() -> bool:
	return is_instance_valid(_animation) and _animation.current_animation == &"equip"


## True while the empty consumable throw clip is playing.
func is_throwing() -> bool:
	return _throwing


func set_running(running: bool) -> void:
	_running = running


func _prepare_run() -> void:
	var idle := _animation.get_animation(&"idle")
	var run := Animation.new()
	run.length = RUN_LENGTH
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
		for key in RUN_SEGMENTS + 1:
			var time := key * run.length / RUN_SEGMENTS
			var phase := TAU * key / RUN_SEGMENTS
			var stride := sin(phase) * side
			var lift := cos(phase * 2.0)
			var ease := signf(stride) * pow(absf(stride), 0.85)
			if kind == Animation.TYPE_POSITION_3D:
				var rest := idle.position_track_interpolate(track, 0.045)
				# Forward/back swing, an alternating lift plus a small shared
				# double-frequency bob, and lateral drift read as a run instead of
				# a metronome. The alternating term is what makes one hand lead.
				var offset := Vector3(
					-side * RUN_SWAY * (0.55 + 0.45 * cos(phase)),
					RUN_LIFT * (0.30 + 0.35 * lift + 0.35 * absf(stride)) + stride * RUN_ALTERNATING_LIFT,
					-ease * RUN_SWING)
				run.position_track_insert_key(target, time, rest + offset)
			else:
				var rest := idle.rotation_track_interpolate(track, 0.045)
				var roll := -side * (0.05 + 0.11 * absf(stride))
				var swing := Quaternion.from_euler(Vector3(ease * RUN_ROLL, -side * 0.04, roll))
				run.rotation_track_insert_key(target, time, rest * swing)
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
	var side := -1.0 if left_hand else 1.0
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
		var target := throw.add_track(kind)
		throw.track_set_path(target, path)
		throw.track_set_interpolation_type(target, Animation.INTERPOLATION_CUBIC)
		for index in THROW_KEYS.size():
			var time := THROW_KEYS[index]
			if kind == Animation.TYPE_POSITION_3D:
				var rest := idle.position_track_interpolate(track, 0.045)
				var offset := _throw_offset(index, throwing)
				offset.x *= side
				throw.position_track_insert_key(target, time, rest + offset)
			else:
				var rest := idle.rotation_track_interpolate(track, 0.045)
				var tilt := _throw_tilt(index, throwing)
				tilt.y *= side
				tilt.z *= side
				throw.rotation_track_insert_key(target, time, rest * Quaternion.from_euler(tilt))
	var library := AnimationLibrary.new()
	library.add_animation(&"throw", throw)
	_animation.add_animation_library(THROW_LIBRARY, library)


## Hand offset at key [param index]: 0 rest, 1 wind-up, 2 release, 3 follow, 4 settle.
func _throw_offset(index: int, throwing: bool) -> Vector3:
	var arm: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.075, 0.04, 0.10), Vector3(-0.055, 0.055, -0.17),
		Vector3(-0.07, -0.06, -0.15), Vector3(0, -0.20, 0.03),
	]
	var support: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.04, -0.02, 0.025), Vector3(0.03, -0.08, 0.04),
		Vector3(0.02, -0.10, 0.04), Vector3(0, -0.20, 0.03),
	]
	return arm[index] if throwing else support[index]


func _throw_tilt(index: int, throwing: bool) -> Vector3:
	var arm: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.30, 0.12, 0.20), Vector3(-0.30, -0.08, -0.20),
		Vector3(-0.43, -0.12, -0.25), Vector3(-0.08, 0, 0),
	]
	var support: Array[Vector3] = [
		Vector3.ZERO, Vector3(0.10, 0, 0), Vector3(-0.12, 0, 0), Vector3.ZERO, Vector3.ZERO,
	]
	return arm[index] if throwing else support[index]


func _update_throw() -> void:
	var flight_time := _animation.current_animation_position - THROW_RELEASE
	if flight_time < 0.0:
		return
	var side := -1.0 if _item == &"potato_chips" else 1.0
	if _released_item == null:
		_released_item = _model.find_child("held_item", true, false) as Node3D
		if _released_item == null:
			return
		_release_pose = _released_item.global_transform
		_release_velocity = _rig.global_basis * Vector3(-side * 0.65, 0.65, -2.6)
		_released_item.top_level = true
	# Keep the item in world space during the follow-through. It leaves with
	# the model when the session finishes or interrupts the throw.
	var spin := Basis(Vector3(1.0, side, 0.45).normalized(), 10.0 * flight_time)
	var movement := _release_velocity * flight_time + Vector3.DOWN * (5.0 * flight_time * flight_time)
	_released_item.global_transform = Transform3D(_release_pose.basis * spin, _release_pose.origin + movement)


func _update_run(delta: float) -> void:
	var animation := _animation.current_animation
	if _item == &"hands":
		if _running and animation == &"idle":
			_run_phase = 0.0
			_animation.play(&"locomotion/run", RUN_ENTER_FADE)
		elif not _running and animation == &"locomotion/run":
			_animation.play(&"idle", RUN_EXIT_FADE)
	var target := Vector3.ZERO
	if _running and not _phone_ui and animation in [&"idle", &"locomotion/run"]:
		_run_phase = fposmod(_run_phase + delta * TAU / RUN_LENGTH, TAU)
		var amplitude := BOB_HANDS if _item == &"hands" else BOB_ITEM
		target = Vector3(sin(_run_phase) * amplitude.x, -cos(2.0 * _run_phase) * amplitude.y, 0.0)
	# A damped spring replaces the direct lerp: a run toggle cannot produce a
	# single-frame jump and the settle has a natural little overshoot. The step
	# is clamped so a loading spike cannot make the explicit spring explode.
	var step := minf(delta, 0.05)
	_bob_velocity += (target - _bob_offset) * BOB_STIFFNESS * step
	_bob_velocity *= exp(-BOB_DAMPING * step)
	_bob_offset += _bob_velocity * step
	_place_mount()


## Copies the host camera pose. The rig is a Node3D under a CanvasLayer, so its
## transform is already global and does not inherit the camera by itself.
func _follow_host() -> void:
	var host := get_parent() as Node3D
	if host != null and host.is_inside_tree():
		_rig.global_transform = host.global_transform.orthonormalized()


## CanvasLayer visibility does not reach 3D children: hidden hands must leave
## the world pass too.
func _sync_rig_visibility() -> void:
	_rig.visible = visible
	if _flashlight != null:
		_flashlight.visible = visible and _flashlight_on


func _bob_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, _bob_offset)


func _place_mount() -> void:
	_mount.transform = _focus_pose.affine_inverse() * _bob_transform()


## Gives every surface of the equipped model the viewmodel projection, and keeps
## the hands out of the world shadow map: their pose is framed for the viewmodel
## FOV, so a cast shadow would not match where they are drawn.
func _project_model() -> void:
	if not is_instance_valid(_model):
		return
	_projected_fov = _camera.fov
	_projection_walks += 1
	_fov_materials.clear()
	for geometry: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geometry.layers = HELD_LAYER
		if geometry.material_override != null:
			geometry.material_override = _projected(geometry.material_override)
		var mesh := geometry as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(surface)
			if material == null:
				material = mesh.mesh.surface_get_material(surface)
			if material != null:
				mesh.set_surface_override_material(surface, _projected(material))


## Imported materials are shared with every other instance of the model, so
## they get a projected copy. The copy is cached on the viewmodel: re-equipping
## reuses it, and it outlives the freed model node, whose render instance would
## otherwise briefly point at a freed material (headless renderer error).
func _projected(material: Material) -> Material:
	var shader := material as ShaderMaterial
	if shader != null:
		# Custom viewmodel shaders declare the same two uniforms.
		shader.set_shader_parameter(&"fov_override", _camera.fov)
		shader.set_shader_parameter(&"z_clip_scale", DEPTH_SCALE)
		_remember_projected(shader)
		return material
	var base := material as BaseMaterial3D
	if base == null:
		return material
	if not base.use_fov_override:
		if not _projections.has(base):
			_projections[base] = _with_projection(base.duplicate() as BaseMaterial3D)
		base = _projections[base]
	base.fov_override = _camera.fov
	_remember_projected(base)
	return base


func _remember_projected(material: Material) -> void:
	if not _fov_materials.has(material):
		_fov_materials.append(material)


## Pushes the display camera's FOV to the cached projected materials. Cheap enough to run
## every frame a FOV ramp lasts.
func _refresh_projection_fov() -> void:
	var fov := _camera.fov
	_projected_fov = fov
	for material: Material in _fov_materials:
		var shader := material as ShaderMaterial
		if shader != null:
			shader.set_shader_parameter(&"fov_override", fov)
		else:
			(material as BaseMaterial3D).fov_override = fov
	if _avatar_skin != null:
		_avatar_skin.fov_override = fov


## How many times the equipped model's subtree was walked to project its materials (tests).
func get_projection_walks() -> int:
	return _projection_walks


func get_projected_materials() -> Array[Material]:
	return _fov_materials


func _with_projection(material: BaseMaterial3D) -> BaseMaterial3D:
	material.use_fov_override = true
	material.use_z_clip_scale = true
	material.z_clip_scale = DEPTH_SCALE
	return material


func reset_chips_bag() -> void:
	_chips_open = false
	if _item == &"potato_chips":
		_apply_bag_state()


## Plays the use clip. With [param hold], a Speedmin or vaper loops its pose
## until [method release_use]; [param tick_seconds] above 0 emits
## [signal hold_ticked] for every completed tick of that held pose.
func use_equipped(hold: bool = false, tick_seconds: float = 0.0) -> bool:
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
	_hold_ticks = 0
	_hold_tick_seconds = maxf(tick_seconds, 0.0)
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


## True while a Speedmin or vaper pose loops until [method release_use]. Every other item
## finishes its use on its own, so a toggled use must not wait for a second press.
func is_use_holding() -> bool:
	return _holding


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
	elif what == NOTIFICATION_PREDELETE:
		# A model swapped out this frame is out of the tree and only queued: if
		# the viewmodel dies first it would outlive the renderer's materials and
		# log "material is null" at exit.
		for model: Node in _retired_models:
			if is_instance_valid(model):
				model.free()


func _process(delta: float) -> void:
	if not is_instance_valid(_animation):
		return
	_follow_host()
	if _camera.fov != _projected_fov:
		_refresh_projection_fov()
	_update_run(delta)
	if _throwing:
		_update_throw()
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
		# A handler may call release_use() (empty can), which ends the ticks.
		while _holding and _hold_tick_seconds > 0.0 and _hold_seconds >= (_hold_ticks + 1) * _hold_tick_seconds:
			_hold_ticks += 1
			hold_ticked.emit(_item)
	if _animation.is_playing():
		_foley.sync(_item, _animation.current_animation, _animation.current_animation_position, _holding)


func _apply_sleeves() -> void:
	if not is_instance_valid(_model):
		return
	for sleeve_name in ["left_sleeve", "right_sleeve"]:
		var sleeve := _model.find_child(sleeve_name, true, false) as MeshInstance3D
		sleeve.visible = long_sleeves


## Skin [param tone] on the forearms; [param sleeves] shows the long sleeves,
## dyed [param sleeve_color] (the worn top) when its alpha is above 0. Without
## it the models keep their authored charcoal sleeve.
func set_avatar_appearance(tone: Color, sleeves: bool, sleeve_color := Color(0, 0, 0, 0)) -> void:
	if _avatar_skin == null:
		_avatar_skin = StandardMaterial3D.new()
		_avatar_skin.roughness = 0.8
		_with_projection(_avatar_skin)
	_avatar_skin.albedo_color = tone
	_sleeve_color = sleeve_color
	long_sleeves = sleeves
	_apply_avatar_skin()


## The material the equipped model's sleeves render with (for tests).
func get_sleeve_material() -> BaseMaterial3D:
	if not is_instance_valid(_model):
		return null
	var sleeve := _model.find_child("left_sleeve", true, false) as MeshInstance3D
	return sleeve.get_surface_override_material(0) as BaseMaterial3D if sleeve != null else null


func _apply_avatar_skin() -> void:
	if _avatar_skin == null or not is_instance_valid(_model):
		return
	_avatar_skin.fov_override = _camera.fov
	for side in ["left", "right"]:
		var arm := _model.find_child(side + "_forearm", true, false) as MeshInstance3D
		if arm != null:
			arm.material_override = _avatar_skin
		var sleeve := _model.find_child(side + "_sleeve", true, false) as MeshInstance3D
		if sleeve != null and sleeve.mesh != null:
			# Tint the cached projected copy (see _projected), never an override:
			# it outlives the model, so teardown cannot leave a freed material.
			for surface in sleeve.mesh.get_surface_count():
				var authored := sleeve.mesh.surface_get_material(surface) as BaseMaterial3D
				if authored == null:
					continue
				# The fabric and the outer rib cuff take the top's colour; the cuff
				# lining keeps its authored shade.
				var part := authored.resource_name
				var color := authored.albedo_color
				if _sleeve_color.a > 0.0 and part.begins_with("Sleeve"):
					color = _sleeve_color
				elif _sleeve_color.a > 0.0 and part.begins_with("Cuff · rib"):
					color = _sleeve_color.darkened(0.15)
				var tinted := _projected(authored) as BaseMaterial3D
				tinted.albedo_color = color
				sleeve.set_surface_override_material(surface, tinted)


func _apply_bag_state() -> void:
	_model.find_child("bag_seal", true, false).visible = not _chips_open
	var bag := _model.find_child("held_item", true, false) as MeshInstance3D
	bag.set_blend_shape_value(bag.find_blend_shape_by_name(&"seal_pinch"), 0.0 if _chips_open else 1.0)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == THROW_CLIP:
		var held_item := _model.find_child("held_item", true, false) as Node3D
		if held_item != null:
			held_item.hide()
		_throwing = false
		throw_finished.emit(_item)
	elif animation_name == &"open":
		_chips_open = true
		_apply_bag_state()
		_animation.play(&"use", 0.06)
	elif animation_name == &"use" and _item.begins_with("phone_"):
		_animation.play(&"phone_read", 0.08)
		if _phone_ui:
			_phone_raised = true
			phone_raised.emit()
		else:
			_feed.open_on(_model.find_child("phone_screen", true, false))
			_project_model()
	elif animation_name == &"equip" and _phone_ui:
		_animation.play(&"use", 0.06)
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
