extends Control
## Opening animation of the game, shown while the game scene loads.
##
## Everything is low-poly 3D in its own world (no 2D art): the «VibeLiving» letters
## drop and bounce into an arch, the four title characters jump in above them and
## each one does its bit: the robot winks, the octopus lowers its sunglasses and
## winks, the sparkle spins and leaps (its landing sends a wave through the name)
## and the code tile snaps its brackets. Then they all hop together, sparks pop and
## a shine sweeps the name. After that the logo idles (shine, bob, blinks) until
## leave() is called, which ends on a fade to the background purple.
##
## Any key, button or click skips straight to the idle pose.

## The choreography ended (by itself or skipped) and the logo is idling.
signal settled()
## leave() finished: the screen is plain background purple.
signal left()

const NativeStage = preload("res://game/presentation/theme/scripts/native_stage.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
const WORD_FONT: Font = preload("res://game/presentation/menus/assets/fonts/fredoka_bold.tres")

const BACKGROUND := Palette.BACKGROUND
const INK := Palette.OUTLINE
const CREAM := Color(1.0, 0.973, 0.925)
const YELLOW := Palette.BRAND_YELLOW
const ROBOT_TILE := Color(0.435, 0.839, 0.722)
const SPARKLE_TILE := Color(0.639, 0.533, 0.937)
const OCTOPUS_TILE := Color(0.957, 0.537, 0.29)
const CODE_TILE := Color(0.239, 0.231, 0.267)
const FACE_INK := Color(0.169, 0.157, 0.2)
const STAR_PURPLE := Color(0.357, 0.247, 0.769)
const CODE_GREEN := Palette.BUTTON

const WORD := "VibeLiving"
const FIRST_WORD_LENGTH := 4
const FONT_SIZE := 112
const PIXEL := 0.012
## Semitones over C5 of each landing letter: the name plays a little rising tune.
const LETTER_TUNE: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 24]
## Radius of the arch the letters sit on, and of the tighter one of the tiles.
const WORD_RADIUS := 15.0
const TILE_RADIUS := 6.0
const TILE_SIZE := 1.4
const TILE_GAP := 0.32
const WORD_Y := -0.7
const TILE_Y := 1.35
## Seconds the full choreography lasts before the logo idles.
const LENGTH := 6.6
const SHINE_PERIOD := 2.6
const SHINE_SECONDS := 0.9
const LEAVE_SECONDS := 0.45
## Seconds the idle float takes to fade in after the show, so it does not start with a jolt.
const IDLE_BLEND_SECONDS := 1.6

var reduce_motion: bool = false
## Sounds of the show (cues intro_*). The boot turns them on once the saved volumes are set.
var sounds: bool = false

var _camera: Camera3D
var _camera_home: Vector3
var _letters: Array[Node3D] = []
var _letter_rest: Array[Vector3] = []
var _letter_materials: Array[StandardMaterial3D] = []
var _tiles: Array[Node3D] = []
var _tile_rest: Array[Vector3] = []
var _tile_bob: Array[Node3D] = []
var _sparks: Array[Node3D] = []
var _fade: ColorRect
# Parts the bits animate.
var _robot_eyes: Array[Node3D] = []
## Closed happy eyes (∩ ∩) of the logo; the robot ends with these.
var _robot_closed: Array[Node3D] = []
var _antenna: Node3D
var _octo_eyes: Array[Node3D] = []
var _glasses: Node3D
var _star: Node3D
var _star_material: StandardMaterial3D
var _brackets: Array[Node3D] = []
var _slash: Node3D

var _show: Tween
var _voices: Array[AudioStreamPlayer] = []
var _shine_tween: Tween
var _shine_u: float = -10.0
var _time: float = 0.0
var _idle_time: float = 0.0
var _next_shine: float = 0.0
var _next_blink: float = 1.2
var _blink_turn: int = 0
var _settled: bool = false
var _leaving: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


## Starts the show. Call once, after adding it to the tree.
func play() -> void:
	if reduce_motion:
		_fade.color.a = 1.0
		var reveal := create_tween()
		reveal.tween_property(_fade, ^"color:a", 0.0, 0.4)
		_settle()
		return
	_hide_everything()
	_show = create_tween().set_parallel(true)
	_drop_letters(0.15)
	_jump_tiles_in(1.1)
	_robot_wink(2.4)
	_octopus_bit(2.7)
	_sparkle_bit(3.0)
	_code_bit(4.2)
	_group_hop(5.1)
	if sounds:
		_score()
	_pop_sparks(5.35)
	_show.tween_callback(_run_shine).set_delay(5.5)
	_show.tween_callback(_settle.bind(true)).set_delay(LENGTH)


## Jumps to the idle pose. Safe to call any time.
func skip() -> void:
	if _settled or _leaving:
		return
	if _show != null:
		_show.kill()
	_silence()
	_settle()


## Ends the idle: a last hop and a fade to the background purple, then `left`.
func leave() -> void:
	if _leaving:
		return
	skip()
	_leaving = true
	var out := create_tween().set_parallel(true)
	if not reduce_motion:
		for i in _tiles.size():
			var tile := _tiles[i]
			out.tween_property(tile, ^"position:y", _tile_rest[i].y + 0.35, 0.16).set_delay(i * 0.04).set_ease(Tween.EASE_OUT)
		out.tween_property(_camera, ^"position:z", _camera_home.z - 1.6, LEAVE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	out.tween_property(_fade, ^"color:a", 1.0, LEAVE_SECONDS).set_delay(0.08)
	out.chain().tween_callback(left.emit)


func is_settled() -> bool:
	return _settled


func is_leaving() -> bool:
	return _leaving


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		accept_event()
		skip()


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		skip()


func _process(delta: float) -> void:
	_time += delta
	_apply_shine()
	if not _settled or reduce_motion:
		return
	_idle_time += delta
	# The float eases in from nothing: amplitude ramps up smoothly from the still pose.
	var blend := smoothstep(0.0, IDLE_BLEND_SECONDS, _idle_time)
	for i in _tile_bob.size():
		var bob := _tile_bob[i]
		bob.position.y = sin(_idle_time * 1.8 + i * 1.4) * 0.05 * blend
		bob.rotation.z = sin(_idle_time * 1.3 + i * 2.1) * 0.05 * blend
	for i in _letters.size():
		_letters[i].position.y = _letter_rest[i].y + sin(_idle_time * 2.2 - i * 0.45) * 0.035 * blend
	if _idle_time >= _next_shine:
		_next_shine = _idle_time + SHINE_PERIOD
		_run_shine()
	if _idle_time >= _next_blink:
		_next_blink = _idle_time + 1.7
		_idle_blink()


func _exit_tree() -> void:
	_silence()


# --- Sounds --------------------------------------------------------------------

## Every sound of the show, on the same clock as the moves it belongs to.
func _score() -> void:
	for i in _letters.size():
		_sound(&"intro_letter", 0.15 + i * 0.07 + 0.22, LETTER_TUNE[i % LETTER_TUNE.size()])
	for i in _tiles.size():
		_sound(&"intro_jump", 1.1 + i * 0.15, i * 2)
		_sound(&"intro_letter", 1.1 + i * 0.15 + 0.56, [-12, -8, -5, 0][i % 4])
	_sound(&"intro_wink", 2.4)
	_sound(&"intro_glasses_down", 2.7)
	_sound(&"intro_wink", 3.1, 5)
	_sound(&"intro_glasses_up", 3.6)
	_sound(&"intro_spin", 3.0)
	_sound(&"intro_jump", 3.9, 5)
	for i in _letters.size():
		_sound(&"intro_letter", 4.4 + i * 0.05, LETTER_TUNE[i % LETTER_TUNE.size()], -5.0)
	_sound(&"intro_snap", 4.68)
	_sound(&"intro_jump", 5.1, 3)
	_sound(&"intro_finale", 5.5)


## Plays [param cue] at [param at] seconds of the show, [param semitones] higher.
func _sound(cue: StringName, at: float, semitones: int = 0, quieter_db: float = 0.0) -> void:
	var entry: Dictionary = AudioCatalog.CUES[cue]
	var player := AudioStreamPlayer.new()
	player.stream = load(AudioCatalog.ASSETS_DIR + String(entry["files"][0]))
	player.bus = entry["bus"]
	player.volume_db = float(entry["gain_db"]) + quieter_db
	player.pitch_scale = pow(2.0, semitones / 12.0)
	add_child(player)
	_voices.append(player)
	_show.tween_callback(player.play).set_delay(at)


## Cuts the sounds of the show (skipped, or the scene leaves).
func _silence() -> void:
	for player in _voices:
		player.stop()
		player.queue_free()
	_voices.clear()


# --- Choreography --------------------------------------------------------------

func _hide_everything() -> void:
	for i in _letters.size():
		_letters[i].position = _letter_rest[i] + Vector3(0.0, 7.0, 0.0)
		_letters[i].rotation.z = randf_range(-0.6, 0.6)
	for i in _tiles.size():
		_tiles[i].position = _tile_rest[i] + Vector3(0.0, -6.0, 0.0)
	for spark in _sparks:
		spark.scale = Vector3.ONE * 0.01
	for eye in _robot_eyes:
		eye.visible = true
	for arc in _robot_closed:
		# Hidden, not just flattened: a flat arc still shows as a thin line.
		arc.visible = false
		arc.scale = Vector3(1.0, 0.01, 1.0)
	_camera.position = _camera_home + Vector3(0.0, 0.3, 1.2)
	_show_camera_dolly()


func _show_camera_dolly() -> void:
	var dolly := create_tween()
	dolly.tween_property(_camera, ^"position", _camera_home, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _drop_letters(start: float) -> void:
	for i in _letters.size():
		var letter := _letters[i]
		var at := start + i * 0.07
		_show.tween_property(letter, ^"position", _letter_rest[i], 0.6).set_delay(at).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_show.tween_property(letter, ^"rotation:z", _letter_rest_angle(i), 0.5).set_delay(at).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_squash(letter, at + 0.32, 0.18)


func _jump_tiles_in(start: float) -> void:
	for i in _tiles.size():
		var tile := _tiles[i]
		var at := start + i * 0.15
		var peak := _tile_rest[i] + Vector3(0.0, 1.4, 0.0)
		_show.tween_property(tile, ^"position", peak, 0.32).set_delay(at).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_show.tween_property(tile, ^"position", _tile_rest[i], 0.24).set_delay(at + 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var spin := tile.get_node(^"Bob/Squash") as Node3D
		_show.tween_property(spin, ^"rotation:y", TAU, 0.56).from(0.0).set_delay(at).set_trans(Tween.TRANS_SINE)
		_squash(spin, at + 0.56, 0.22)


## Squash on landing, stretch back with a wobble.
func _squash(node: Node3D, at: float, amount: float) -> void:
	_show.tween_property(node, ^"scale", Vector3(1.0 + amount, 1.0 - amount, 1.0), 0.07).set_delay(at)
	_show.tween_property(node, ^"scale", Vector3.ONE, 0.35).set_delay(at + 0.07).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _robot_wink(at: float) -> void:
	var eye := _robot_eyes[1]
	_show.tween_property(eye, ^"scale:y", 0.15, 0.08).set_delay(at)
	_show.tween_property(eye, ^"scale:y", 1.0, 0.12).set_delay(at + 0.38)
	_show.tween_property(_antenna, ^"rotation:z", 0.0, 0.9).from(0.6).set_delay(at).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var squash := _tiles[0].get_node(^"Bob/Squash") as Node3D
	_show.tween_property(squash, ^"rotation:z", 0.0, 0.6).from(-0.18).set_delay(at).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Then both eyes close into the happy arcs of the logo, and stay that way.
	var close := at + 0.75
	for round_eye in _robot_eyes:
		_show.tween_property(round_eye, ^"scale:y", 0.05, 0.08).set_delay(close)
		_show.tween_callback(round_eye.hide).set_delay(close + 0.08)
	for arc in _robot_closed:
		_show.tween_callback(arc.show).set_delay(close + 0.06)
		_show.tween_property(arc, ^"scale:y", 1.0, 0.25).set_delay(close + 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.tween_property(_antenna, ^"rotation:z", 0.0, 0.8).from(-0.4).set_delay(close).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _octopus_bit(at: float) -> void:
	# The camera leans toward the octopus for its moment.
	var lean := _camera_home + Vector3(0.55, 0.35, -0.9)
	_show.tween_property(_camera, ^"position", lean, 0.45).set_delay(at - 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_show.tween_property(_camera, ^"position", _camera_home, 0.55).set_delay(at + 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Glasses slide down the nose, tilted, the eyes peek over them...
	_show.tween_property(_glasses, ^"position:y", -0.15, 0.25).set_delay(at).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.tween_property(_glasses, ^"rotation:x", 0.45, 0.25).set_delay(at)
	# ...one eye winks...
	var eye := _octo_eyes[1]
	_show.tween_property(eye, ^"scale:y", 0.12, 0.08).set_delay(at + 0.4)
	_show.tween_property(eye, ^"scale:y", 1.0, 0.12).set_delay(at + 0.72)
	var head := _tiles[2].get_node(^"Bob/Squash") as Node3D
	_show.tween_property(head, ^"rotation:z", -0.12, 0.15).set_delay(at + 0.4)
	_show.tween_property(head, ^"rotation:z", 0.0, 0.4).set_delay(at + 0.75).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# ...and the glasses go back up, cool again.
	_show.tween_property(_glasses, ^"position:y", 0.0, 0.2).set_delay(at + 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.tween_property(_glasses, ^"rotation:x", 0.0, 0.2).set_delay(at + 0.9)


func _sparkle_bit(at: float) -> void:
	_show.tween_property(_star, ^"rotation:z", -TAU, 0.6).from(0.0).set_delay(at).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.tween_property(_star_material, ^"emission_energy_multiplier", 2.4, 0.2).set_delay(at)
	_show.tween_property(_star_material, ^"emission_energy_multiplier", 0.4, 0.5).set_delay(at + 0.3)
	# A big leap; the landing shakes the name.
	var tile := _tiles[1]
	var rest := _tile_rest[1]
	var leap := at + 0.9
	_show.tween_property(tile, ^"position:y", rest.y + 1.6, 0.28).set_delay(leap).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_show.tween_property(tile, ^"position:y", rest.y, 0.22).set_delay(leap + 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var squash := tile.get_node(^"Bob/Squash") as Node3D
	_show.tween_property(squash, ^"rotation:x", TAU, 0.5).from(0.0).set_delay(leap)
	_squash(squash, leap + 0.5, 0.25)
	_letter_wave(leap + 0.5)


func _letter_wave(at: float) -> void:
	for i in _letters.size():
		var letter := _letters[i]
		var start := at + i * 0.05
		_show.tween_property(letter, ^"position:y", _letter_rest[i].y + 0.4, 0.14).set_delay(start).set_ease(Tween.EASE_OUT)
		_show.tween_property(letter, ^"position:y", _letter_rest[i].y, 0.3).set_delay(start + 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _code_bit(at: float) -> void:
	for side in 2:
		var bracket := _brackets[side]
		var home := bracket.position.x
		var out := home + (-0.1 if side == 0 else 0.1)
		_show.tween_property(bracket, ^"position:x", out, 0.15).set_delay(at).set_ease(Tween.EASE_OUT)
		_show.tween_property(bracket, ^"position:x", home, 0.3).set_delay(at + 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show.tween_property(_slash, ^"rotation:z", -TAU, 0.5).from(0.0).set_delay(at + 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_squash(_tiles[3].get_node(^"Bob/Squash") as Node3D, at + 0.55, 0.15)


func _group_hop(at: float) -> void:
	for i in _tiles.size():
		var start := at + i * 0.06
		_show.tween_property(_tiles[i], ^"position:y", _tile_rest[i].y + 0.55, 0.2).set_delay(start).set_ease(Tween.EASE_OUT)
		_show.tween_property(_tiles[i], ^"position:y", _tile_rest[i].y, 0.2).set_delay(start + 0.2).set_ease(Tween.EASE_IN)
		_squash(_tiles[i].get_node(^"Bob/Squash") as Node3D, start + 0.4, 0.15)


func _pop_sparks(at: float) -> void:
	for i in _sparks.size():
		_show.tween_property(_sparks[i], ^"scale", Vector3.ONE, 0.35).set_delay(at + i * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _run_shine() -> void:
	if reduce_motion:
		return
	if _shine_tween != null:
		_shine_tween.kill()
	_shine_tween = create_tween()
	_shine_tween.tween_method(func(u: float) -> void: _shine_u = u, -0.3, 1.3, SHINE_SECONDS).set_trans(Tween.TRANS_SINE)
	_shine_tween.tween_callback(func() -> void: _shine_u = -10.0)


## Each letter glows while the sweep crosses it; the sparks glow with the ends.
func _apply_shine() -> void:
	var count := _letter_materials.size()
	for i in count:
		var u := float(i) / float(maxi(count - 1, 1))
		var glow := clampf(1.0 - absf(u - _shine_u) / 0.18, 0.0, 1.0)
		_letter_materials[i].emission_energy_multiplier = 0.08 + glow * 0.9


func _idle_blink() -> void:
	_blink_turn = (_blink_turn + 1) % 3
	var blink := create_tween()
	match _blink_turn:
		0:
			# The robot keeps its eyes closed; its antenna does the talking.
			blink.tween_property(_antenna, ^"rotation:z", 0.0, 0.9).from(0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		1:
			blink.tween_property(_glasses, ^"position:y", -0.06, 0.12)
			blink.tween_property(_glasses, ^"position:y", 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_:
			blink.tween_property(_star_material, ^"emission_energy_multiplier", 1.6, 0.15)
			blink.tween_property(_star_material, ^"emission_energy_multiplier", 0.4, 0.4)


## Final pose: everything in place, the logo idles from here.
## `natural` is true when the show played out (a shine just ran), false when skipped.
func _settle(natural: bool = false) -> void:
	for i in _letters.size():
		_letters[i].position = _letter_rest[i]
		_letters[i].rotation.z = _letter_rest_angle(i)
		_letters[i].scale = Vector3.ONE
	for i in _tiles.size():
		_tiles[i].position = _tile_rest[i]
		var squash := _tiles[i].get_node(^"Bob/Squash") as Node3D
		squash.scale = Vector3.ONE
		squash.rotation = Vector3.ZERO
	for spark in _sparks:
		spark.scale = Vector3.ONE
	for eye in _robot_eyes + _octo_eyes:
		eye.scale = Vector3.ONE
	for eye in _robot_eyes:
		eye.visible = false
	for arc in _robot_closed:
		arc.visible = true
		arc.scale = Vector3.ONE
	_glasses.position.y = 0.0
	_glasses.rotation.x = 0.0
	_star.rotation.z = 0.0
	_star_material.emission_energy_multiplier = 0.4
	_antenna.rotation.z = 0.0
	if not _leaving:
		_camera.position = _camera_home
	_settled = true
	_idle_time = 0.0
	_next_shine = SHINE_PERIOD if natural else 0.3
	settled.emit()


# --- Building ------------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = BACKGROUND
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var container := NativeStage.new()
	container.name = "View3D"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	container.add_child(viewport)
	var world := Node3D.new()
	world.name = "World"
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	viewport.add_child(world)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(BACKGROUND, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.55, 0.85)
	environment.ambient_light_energy = 0.75
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = 34.0
	_camera_home = Vector3(0.0, 0.3, 10.2)
	_camera.position = _camera_home
	world.add_child(_camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30.0, -25.0, 0.0)
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 1.0
	world.add_child(key)
	# A soft neutral back light: purple, it painted a purple edge on the tiles' sides.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10.0, 150.0, 0.0)
	rim.light_color = Color(1.0, 0.97, 0.92)
	rim.light_energy = 0.25
	world.add_child(rim)

	_build_word(world)
	_build_tiles(world)
	_build_sparks(world)


func _letter_rest_angle(index: int) -> float:
	return -_letter_rest[index].x / WORD_RADIUS


func _build_word(world: Node3D) -> void:
	var widths: Array[float] = []
	var total := 0.0
	for ch in WORD:
		var width := WORD_FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * PIXEL
		widths.append(width)
		total += width
	var cursor := -total * 0.5
	for i in WORD.length():
		var along := cursor + widths[i] * 0.5
		cursor += widths[i]
		var theta := along / WORD_RADIUS
		var rest := Vector3(WORD_RADIUS * sin(theta), WORD_Y + WORD_RADIUS * (cos(theta) - 1.0), 0.0)
		var letter := Node3D.new()
		letter.name = "Letter%d" % i
		letter.position = rest
		letter.rotation.z = -theta
		world.add_child(letter)
		var text := TextMesh.new()
		text.text = WORD[i]
		text.font = WORD_FONT
		text.font_size = FONT_SIZE
		text.pixel_size = PIXEL
		text.depth = 0.2
		text.curve_step = 2.0
		var color := CREAM if i < FIRST_WORD_LENGTH else YELLOW
		var face := _mesh("Face", text, color, Vector3.ZERO)
		var material := face.get_surface_override_material(0) as StandardMaterial3D
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.08
		letter.add_child(face)
		# Chunky dark extrusion behind, like the 2D wordmark.
		letter.add_child(_mesh("Shadow", text, INK, Vector3(0.05, -0.09, -0.16)))
		_letters.append(letter)
		_letter_rest.append(rest)
		_letter_materials.append(material)


func _build_tiles(world: Node3D) -> void:
	var span := TILE_SIZE * 4.0 + TILE_GAP * 3.0
	var builders: Array[Callable] = [_build_robot, _build_sparkle, _build_octopus, _build_code]
	var colors: Array[Color] = [ROBOT_TILE, SPARKLE_TILE, OCTOPUS_TILE, CODE_TILE]
	for i in 4:
		var along := -span * 0.5 + TILE_SIZE * 0.5 + i * (TILE_SIZE + TILE_GAP)
		var theta := along / TILE_RADIUS
		var rest := Vector3(TILE_RADIUS * sin(theta), TILE_Y + TILE_RADIUS * (cos(theta) - 1.0), 0.3)
		var tile := Node3D.new()
		tile.name = ["Robot", "Sparkle", "Octopus", "Code"][i]
		tile.position = rest
		tile.rotation.z = -theta
		world.add_child(tile)
		var bob := Node3D.new()
		bob.name = "Bob"
		tile.add_child(bob)
		var squash := Node3D.new()
		squash.name = "Squash"
		bob.add_child(squash)
		_tile_body(squash, colors[i])
		var face := Node3D.new()
		face.name = "Face"
		face.position.z = 0.19
		if i != 3:
			face.scale = Vector3.ONE * 1.2  # Drawn for a 1.15 tile; the code glyph scales itself.
		squash.add_child(face)
		builders[i].call(face)
		_tiles.append(tile)
		_tile_rest.append(rest)
		_tile_bob.append(bob)


## A low-poly rounded square slab with a dark rim behind it, like the 2D tiles.
func _tile_body(parent: Node3D, color: Color) -> void:
	var half := TILE_SIZE * 0.5
	parent.add_child(_solid("Tile", _extruded(_rounded_square(half, half * 0.42), 0.34), color, Vector3.ZERO))
	var rim := _solid("Rim", _extruded(_rounded_square(half + 0.07, half * 0.42 + 0.07), 0.26), INK, Vector3(0.0, -0.05, -0.07))
	# Flat ink, as on the 2D tiles: lit, the side of a tilted tile's rim caught a
	# grey edge that the other tiles did not have.
	(rim.get_surface_override_material(0) as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	parent.add_child(rim)


## Outline of a square with rounded corners, three facets per corner.
static func _rounded_square(half: float, corner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centers := [Vector2(half - corner, half - corner), Vector2(-half + corner, half - corner),
		Vector2(-half + corner, -half + corner), Vector2(half - corner, -half + corner)]
	for k in 4:
		for step in 4:
			var angle := (k + step / 3.0) * PI * 0.5
			points.append(centers[k] + Vector2(cos(angle), sin(angle)) * corner)
	return points


## A box from a to b on the face plane: one stroke of a glyph.
func _stroke(parent: Node3D, a: Vector2, b: Vector2, width: float, color: Color) -> MeshInstance3D:
	var bar := BoxMesh.new()
	bar.size = Vector3(a.distance_to(b) + width, width, width)
	var mid := (a + b) * 0.5
	var piece := _mesh("Stroke", bar, color, Vector3(mid.x, mid.y, 0.0))
	piece.rotation.z = (b - a).angle()
	parent.add_child(piece)
	return piece


func _build_robot(face: Node3D) -> void:
	var head := BoxMesh.new()
	head.size = Vector3(0.62, 0.44, 0.1)
	face.add_child(_mesh("Head", head, FACE_INK, Vector3(0.0, -0.04, 0.0)))
	_antenna = Node3D.new()
	_antenna.name = "Antenna"
	_antenna.position = Vector3(0.0, 0.18, 0.0)
	face.add_child(_antenna)
	var stick := CylinderMesh.new()
	stick.top_radius = 0.025
	stick.bottom_radius = 0.025
	stick.height = 0.18
	stick.radial_segments = 6
	_antenna.add_child(_mesh("Stick", stick, FACE_INK, Vector3(0.0, 0.09, 0.0)))
	var knob := SphereMesh.new()
	knob.radius = 0.06
	knob.height = 0.12
	knob.radial_segments = 8
	knob.rings = 4
	_antenna.add_child(_mesh("Knob", _faceted(knob), FACE_INK, Vector3(0.0, 0.2, 0.0)))
	for side in [-1.0, 1.0]:
		var eye := _mesh("Eye", _faceted(_ball(0.065)), ROBOT_TILE, Vector3(side * 0.13, 0.0, 0.06))
		eye.scale = Vector3.ONE
		_glow_material(eye, ROBOT_TILE, 0.5)
		face.add_child(eye)
		_robot_eyes.append(eye)
		var closed := Node3D.new()
		closed.name = "ClosedEye"
		closed.position = Vector3(side * 0.13, -0.02, 0.06)
		face.add_child(closed)
		var arc := PackedVector2Array()
		for k in 7:
			var angle := deg_to_rad(10.0 + k * 26.67)
			arc.append(Vector2(cos(angle), sin(angle)) * 0.065)
		for k in 6:
			_glow_material(_stroke(closed, arc[k], arc[k + 1], 0.038, ROBOT_TILE), ROBOT_TILE, 0.5)
		_robot_closed.append(closed)
	_smile(face, Vector3(0.0, -0.13, 0.06), 0.09, ROBOT_TILE)


func _build_sparkle(face: Node3D) -> void:
	_star = Node3D.new()
	_star.name = "Star"
	face.add_child(_star)
	var big := 0.36
	var thin := 0.1
	var points := PackedVector2Array([
		Vector2(0, big), Vector2(thin, thin), Vector2(big, 0), Vector2(thin, -thin),
		Vector2(0, -big), Vector2(-thin, -thin), Vector2(-big, 0), Vector2(-thin, thin),
	])
	var star := _solid("Shape", _extruded(points, 0.1), STAR_PURPLE, Vector3.ZERO)
	_star_material = _glow_material(star, SPARKLE_TILE, 0.4)
	_star.add_child(star)
	for p in [Vector2(0.27, 0.27), Vector2(-0.29, -0.22), Vector2(0.25, -0.29)]:
		for vertical in [false, true]:
			var bar := BoxMesh.new()
			bar.size = Vector3(0.03, 0.1, 0.03) if vertical else Vector3(0.1, 0.03, 0.03)
			face.add_child(_mesh("Twinkle", bar, Color.WHITE, Vector3(p.x, p.y, 0.02)))


func _build_octopus(face: Node3D) -> void:
	var body := OCTOPUS_TILE.darkened(0.2)
	var head := _mesh("Head", _faceted(_ball(0.28)), body, Vector3(0.0, 0.03, 0.0))
	head.scale = Vector3(1.0, 0.95, 0.55)
	face.add_child(head)
	for i in 4:
		var leg := _mesh("Leg%d" % i, _faceted(_ball(0.08)), body, Vector3(-0.24 + i * 0.16, -0.22, 0.0))
		leg.scale.z = 0.6
		face.add_child(leg)
	for side in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.name = "Eye"
		eye.position = Vector3(side * 0.11, 0.06, 0.15)
		face.add_child(eye)
		eye.add_child(_mesh("White", _faceted(_ball(0.065)), Color.WHITE, Vector3.ZERO))
		eye.add_child(_mesh("Pupil", _faceted(_ball(0.032)), FACE_INK, Vector3(0.0, -0.005, 0.05)))
		_octo_eyes.append(eye)
	_smile(face, Vector3(0.0, -0.1, 0.16), 0.06, FACE_INK)
	_glasses = Node3D.new()
	_glasses.name = "Glasses"
	_glasses.position = Vector3.ZERO
	face.add_child(_glasses)
	var shades := Node3D.new()
	shades.position = Vector3(0.0, 0.06, 0.24)
	_glasses.add_child(shades)
	var bridge := BoxMesh.new()
	bridge.size = Vector3(0.6, 0.05, 0.04)
	shades.add_child(_mesh("Bridge", bridge, FACE_INK, Vector3(0.0, 0.04, 0.0)))
	for side in [-1.0, 1.0]:
		var lens := BoxMesh.new()
		lens.size = Vector3(0.23, 0.13, 0.05)
		var glass := _mesh("Lens", lens, FACE_INK, Vector3(side * 0.13, 0.0, 0.0))
		(glass.get_surface_override_material(0) as StandardMaterial3D).roughness = 0.15
		shades.add_child(glass)


func _build_code(face: Node3D) -> void:
	var r := TILE_SIZE
	for side in [-1.0, 1.0]:
		var bracket := Node3D.new()
		bracket.name = "Bracket"
		face.add_child(bracket)
		var tip := Vector2(side * r * 0.33, 0.0)
		var top := Vector2(side * r * 0.19, r * 0.15)
		var bottom := Vector2(side * r * 0.19, -r * 0.15)
		_glow_material(_stroke(bracket, tip, top, r * 0.06, CODE_GREEN), CODE_GREEN, 0.5)
		_glow_material(_stroke(bracket, tip, bottom, r * 0.06, CODE_GREEN), CODE_GREEN, 0.5)
		_brackets.append(bracket)
	_slash = Node3D.new()
	_slash.name = "Slash"
	face.add_child(_slash)
	_glow_material(_stroke(_slash, Vector2(r * 0.05, r * 0.17), Vector2(-r * 0.05, -r * 0.17), r * 0.06, CODE_GREEN), CODE_GREEN, 0.5)


## Three yellow rays at each end of the name, like the 2D wordmark.
func _build_sparks(world: Node3D) -> void:
	var first := _letter_rest[0]
	var last := _letter_rest[_letter_rest.size() - 1]
	var ends := [
		{"at": first + Vector3(-0.75, 0.35, 0.0), "base": PI * 0.85},
		{"at": last + Vector3(0.6, -0.15, 0.0), "base": -PI * 0.12},
	]
	for end: Dictionary in ends:
		var burst := Node3D.new()
		burst.name = "Sparks"
		burst.position = end["at"]
		world.add_child(burst)
		for k in 3:
			var angle: float = end["base"] + (k - 1) * 0.55
			var ray := CapsuleMesh.new()
			ray.radius = 0.05
			ray.height = 0.34
			ray.radial_segments = 6
			ray.rings = 1
			var dir := Vector2(cos(angle), sin(angle))
			var piece := _mesh("Ray", ray, YELLOW, Vector3(dir.x, dir.y, 0.0) * 0.3)
			piece.rotation.z = angle - PI / 2.0
			_glow_material(piece, YELLOW, 0.6)
			burst.add_child(piece)
		_sparks.append(burst)


func _smile(parent: Node3D, center: Vector3, radius: float, color: Color) -> void:
	for k in 3:
		var angle := PI * 1.25 + k * PI * 0.25
		var dot := BoxMesh.new()
		dot.size = Vector3(0.07, 0.035, 0.03)
		var piece := _mesh("Smile", dot, color, center + Vector3(cos(angle), sin(angle), 0.0) * radius)
		piece.rotation.z = angle + PI / 2.0
		parent.add_child(piece)


static func _ball(radius: float) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 8
	ball.rings = 4
	return ball


func _glow_material(instance: MeshInstance3D, color: Color, energy: float) -> StandardMaterial3D:
	var material := instance.get_surface_override_material(0) as StandardMaterial3D
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## A flat polygon (star-shaped around the origin) extruded along z, flat shaded.
static func _extruded(points: PackedVector2Array, depth: float) -> ArrayMesh:
	var front := depth * 0.5
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var count := points.size()
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		for face_z in [front, -front]:
			_add_facing(vertices, normals, Vector3(0, 0, face_z), Vector3(a.x, a.y, face_z),
				Vector3(b.x, b.y, face_z), Vector3(0, 0, signf(face_z)))
		var edge := (b - a).normalized()
		var out := Vector2(edge.y, -edge.x)
		if out.dot((a + b) * 0.5) < 0.0:
			out = -out
		var side := Vector3(out.x, out.y, 0.0)
		_add_facing(vertices, normals, Vector3(a.x, a.y, front), Vector3(b.x, b.y, front), Vector3(b.x, b.y, -front), side)
		_add_facing(vertices, normals, Vector3(a.x, a.y, front), Vector3(b.x, b.y, -front), Vector3(a.x, a.y, -front), side)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Adds a triangle whose front side faces `normal` (Godot fronts wind clockwise).
static func _add_facing(vertices: PackedVector3Array, normals: PackedVector3Array,
		a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	for vertex in [a, b, c]:
		vertices.append(vertex)
		normals.append(normal)


## A mesh drawn from both sides (for the extruded shapes).
func _solid(mesh_name: String, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := _mesh(mesh_name, mesh, color, at)
	(instance.get_surface_override_material(0) as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return instance


## Flat-shaded copy of a primitive: one normal per triangle, so the facets read as low poly.
static func _faceted(source: PrimitiveMesh) -> ArrayMesh:
	var arrays := source.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out_vertices := PackedVector3Array()
	var out_normals := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot(normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]) < 0.0:
			normal = -normal
		for vertex in [a, b, c]:
			out_vertices.append(vertex)
			out_normals.append(normal)
	var flat := []
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX] = out_vertices
	flat[Mesh.ARRAY_NORMAL] = out_normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, flat)
	return mesh


func _mesh(mesh_name: String, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic_specular = 0.5
	instance.set_surface_override_material(0, material)
	return instance
