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
## The viewmodel lives in its own World3D, so the session copies the world
## sun/moon and ambient here. The blend keeps the 2 Hz sky steps from popping.
const LIGHTING_BLEND_RATE := 14.0
const LIGHTING_SNAP_EPSILON := 0.0005
const LIGHT_UP_FALLBACK := Vector3.BACK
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

@onready var _mount: Node3D = $Display/Viewport/ModelMount
@onready var _feed := $ScrollTok
@onready var _foley := $Foley
@onready var _focus_mask: ColorRect = $PhoneFocusMask
@onready var _key_light: DirectionalLight3D = $Display/Viewport/KeyLight
@onready var _environment: Environment = ($Display/Viewport/Lighting as WorldEnvironment).environment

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
var _bob_offset := Vector3.ZERO
var _bob_velocity := Vector3.ZERO
var _world_lighting_active := false
var _light_direction := Vector3.UP
var _light_color := Color.WHITE
var _light_energy := 1.0
var _light_ambient := Color.WHITE
var _light_ambient_energy := 1.0
var _light_exposure := 1.0
var _light_tonemap_mode := Environment.TONE_MAPPER_ACES
var _light_tonemap_white := 6.0
var _target_direction := Vector3.UP
var _target_color := Color.WHITE
var _target_energy := 1.0
var _target_ambient := Color.WHITE
var _target_ambient_energy := 1.0
var _target_exposure := 1.0
var _target_tonemap_mode := Environment.TONE_MAPPER_ACES
var _target_tonemap_white := 6.0
var _profile: Node = null
var _profile_sun: DirectionalLight3D = null
var _profile_moon: DirectionalLight3D = null
var _profile_environment: Environment = null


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
	# The display is a UI texture, not a lit surface: unshaded keeps it readable
	# at night. The body and the hands still take the world light.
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
	_mount.position = _bob_offset


## Copies the world sun/moon and ambient into the private viewmodel world.
## [param exposure] matches the world tonemapper so hands and items darken at
## night. The camera keeps the same filmic look as the world.
func set_world_lighting(
		direction: Vector3,
		color: Color,
		energy: float,
		ambient_color: Color,
		ambient_energy: float,
		exposure: float = 1.0,
		tonemap_mode: int = Environment.TONE_MAPPER_ACES,
		tonemap_white: float = 6.0,
		immediate: bool = false) -> void:
	if direction.length_squared() < 0.000001:
		direction = Vector3.UP
	_target_direction = direction.normalized()
	_target_color = color
	_target_energy = maxf(energy, 0.0)
	_target_ambient = ambient_color
	_target_ambient_energy = maxf(ambient_energy, 0.0)
	_target_exposure = maxf(exposure, 0.01)
	_target_tonemap_mode = tonemap_mode
	_target_tonemap_white = maxf(tonemap_white, 0.01)
	var first := not _world_lighting_active
	_world_lighting_active = true
	if first or immediate:
		_light_direction = _target_direction
		_light_color = _target_color
		_light_energy = _target_energy
		_light_ambient = _target_ambient
		_light_ambient_energy = _target_ambient_energy
		_light_exposure = _target_exposure
		_light_tonemap_mode = _target_tonemap_mode
		_light_tonemap_white = _target_tonemap_white
		_apply_lighting()


## Reads the live visual profile (Sun, Moon, WorldEnvironment) and applies the
## brightest active light plus its ambient. Caches the profile nodes so the
## per-frame sync costs three property reads. Returns false when the profile is
## not available yet.
func follow_visual_profile(profile: Node, immediate: bool = false) -> bool:
	if not is_instance_valid(profile):
		return false
	if _profile != profile or not is_instance_valid(_profile):
		_profile = profile
		_profile_sun = profile.find_child("Sun", true, false) as DirectionalLight3D
		_profile_moon = profile.find_child("Moon", true, false) as DirectionalLight3D
		var world_environment := profile.find_child("WorldEnvironment", true, false) as WorldEnvironment
		_profile_environment = world_environment.environment if world_environment != null else null
	if _profile_environment == null:
		return false
	var light := _active_profile_light()
	var direction := _profile_sun.global_basis.z if _profile_sun != null else Vector3.UP
	var color := Color.BLACK
	var energy := 0.0
	if light != null:
		direction = light.global_basis.z
		color = light.light_color
		energy = light.light_energy
	set_world_lighting(
		direction,
		color,
		energy,
		_profile_environment.ambient_light_color,
		_profile_environment.ambient_light_energy,
		_profile_environment.tonemap_exposure,
		_profile_environment.tonemap_mode,
		_profile_environment.tonemap_white,
		immediate)
	return true


## Snapshot used by the lighting tests, in effective (already blended) values.
func get_lighting_state() -> Dictionary:
	return {
		&"direction": _light_direction,
		&"color": _light_color,
		&"energy": _light_energy,
		&"ambient_color": _light_ambient,
		&"ambient_energy": _light_ambient_energy,
		&"exposure": _light_exposure,
		&"tonemap_mode": _light_tonemap_mode,
		&"tonemap_white": _light_tonemap_white,
		&"blended": _world_lighting_active,
	}


func _active_profile_light() -> DirectionalLight3D:
	var sun_energy := _profile_sun.light_energy if _profile_sun != null and _profile_sun.visible else -1.0
	var moon_energy := _profile_moon.light_energy if _profile_moon != null and _profile_moon.visible else -1.0
	if moon_energy > sun_energy:
		return _profile_moon
	if sun_energy >= 0.0:
		return _profile_sun
	return null


func _update_lighting(delta: float) -> void:
	if not _world_lighting_active:
		return
	var t := 1.0 - exp(-LIGHTING_BLEND_RATE * maxf(delta, 0.0))
	_light_direction = _light_direction.lerp(_target_direction, t)
	if _light_direction.length_squared() < 0.000001:
		# Sun and moon point opposite ways; never hand look_at a zero vector.
		_light_direction = _target_direction
	_light_direction = _light_direction.normalized()
	_light_color = _light_color.lerp(_target_color, t)
	_light_energy = lerpf(_light_energy, _target_energy, t)
	_light_ambient = _light_ambient.lerp(_target_ambient, t)
	_light_ambient_energy = lerpf(_light_ambient_energy, _target_ambient_energy, t)
	_light_exposure = lerpf(_light_exposure, _target_exposure, t)
	if absf(_light_energy - _target_energy) < LIGHTING_SNAP_EPSILON \
			and absf(_light_ambient_energy - _target_ambient_energy) < LIGHTING_SNAP_EPSILON \
			and absf(_light_exposure - _target_exposure) < LIGHTING_SNAP_EPSILON \
			and _light_color.is_equal_approx(_target_color):
		_light_direction = _target_direction
		_light_color = _target_color
		_light_energy = _target_energy
		_light_ambient = _target_ambient
		_light_ambient_energy = _target_ambient_energy
		_light_exposure = _target_exposure
	_light_tonemap_mode = _target_tonemap_mode
	_light_tonemap_white = _target_tonemap_white
	_apply_lighting()


func _apply_lighting() -> void:
	_key_light.visible = _light_energy > 0.0005
	_key_light.light_color = _light_color
	_key_light.light_energy = _light_energy
	if _light_energy > 0.0005 and _light_direction.length_squared() > 0.000001:
		var direction := _light_direction.normalized()
		var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else LIGHT_UP_FALLBACK
		_key_light.look_at(_key_light.global_position - direction, up)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = _light_ambient
	_environment.ambient_light_energy = _light_ambient_energy
	_environment.tonemap_mode = _light_tonemap_mode
	_environment.tonemap_white = _light_tonemap_white
	_environment.tonemap_exposure = _light_exposure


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
	_update_lighting(delta)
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
