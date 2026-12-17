extends "res://game/presentation/menus/scripts/boot_intro.gd"
## Loading look «La chispa salta» (3D): the boot intro's low-poly logo, driven by
## the real load. The letters start dim; the sparkle tile, small, hops from letter
## to letter and lights each one it passes (up to three per hop when it is behind,
## so it keeps up with a fast load). While a stage is still running it
## bounces in place, impatient. When all ten are lit it jumps back into its slot
## and the whole logo hops, sparks pop and the shine sweeps.
## Reduced motion: letters light at once, the sparkle waits in its slot, no hops.

const SLEEP_TINT := Color(0.42, 0.38, 0.58)
const STAR_SCALE := 0.58
const HOP_SECONDS := 0.34
const HOP_HEIGHT := 0.5
## Seconds from one hop to the next when it is behind (hops chain, no stop).
const HOP_GAP := 0.12
## Most letters one hop covers when the load is ahead of the sparkle.
const MAX_STRIDE := 3
const FINALE_SECONDS := 1.1

var _target := 0
var _lit := 0
var _colors: Array[Color] = []
var _t := 0.0
var _gap := 0.0
var _hopping := false
var _finale := false
var _finale_left := 0.0
var _star_tile: Node3D
var _star_bob: Node3D
var _star_squash: Node3D
var _hop_tween: Tween


func _ready() -> void:
	super._ready()
	(get_node(^"Backdrop") as ColorRect).visible = false
	# The intro's purple back light paints a purple edge on the tiles' sides
	# when they tilt mid hop: here it only lifts the shadows, neutral.
	for light in find_children("*", "DirectionalLight3D", true, false):
		var directional := light as DirectionalLight3D
		if directional.light_color.b > directional.light_color.r:
			directional.light_color = Color(1.0, 0.97, 0.92)
			directional.light_energy = 0.25
	skip()
	_camera_home = Vector3(0.0, 0.45, 8.6)
	_camera.position = _camera_home
	for material in _letter_materials:
		_colors.append(material.albedo_color)
	_star_tile = _tiles[1]
	_star_bob = _star_tile.get_node(^"Bob") as Node3D
	_star_squash = _star_tile.get_node(^"Bob/Squash") as Node3D
	reset()


## Back to the start of a load: dim letters, the sparkle at the first letter.
func reset() -> void:
	if _hop_tween != null:
		_hop_tween.kill()
	_target = 0
	_lit = 0
	_hopping = false
	_finale = false
	_finale_left = 0.0
	for i in _letters.size():
		_set_lit(i, 0.0)
		_letters[i].position = _letter_rest[i]
		_letters[i].scale = Vector3.ONE
	for spark in _sparks:
		spark.scale = Vector3.ONE * 0.01
	if reduce_motion:
		_star_home()
	else:
		_star_tile.scale = Vector3.ONE * STAR_SCALE
		_star_tile.rotation.z = 0.0
		_star_tile.position = _perch(0) + Vector3(-1.3, 0.0, 0.0)


func set_target(count: int) -> void:
	_target = clampi(count, 0, _letters.size())
	if reduce_motion:
		while _lit < _target:
			_set_lit(_lit, 1.0)
			_lit += 1


func get_lit_count() -> int:
	return _lit


func is_idle() -> bool:
	if _lit < _target or _hopping:
		return false
	return _target < _letters.size() or reduce_motion or (_finale and _finale_left <= 0.0)


## Where the sparkle stands on letter [param i]: just above it, in front of the row.
func _perch(i: int) -> Vector3:
	return _letter_rest[i] + Vector3(0.0, 0.92, 0.7)


func _star_home() -> void:
	_star_tile.position = _tile_rest[1]
	_star_tile.scale = Vector3.ONE
	_star_tile.rotation.z = -_tile_rest[1].x / TILE_RADIUS


func _set_lit(i: int, amount: float) -> void:
	var material := _letter_materials[i]
	material.albedo_color = SLEEP_TINT.lerp(_colors[i], amount)
	material.emission = material.albedo_color


func _lit_step(amount: float, i: int) -> void:
	_set_lit(i, amount)


func _process(delta: float) -> void:
	_t += delta
	_apply_shine()
	_float_tiles()
	if reduce_motion:
		return
	_camera.position = _camera_home + Vector3(sin(_t * 0.5) * 0.08, sin(_t * 0.7) * 0.04, 0.0)
	_gap -= delta
	if not _hopping and _lit < _target and _gap <= 0.0:
		_hop_to(mini(_target, _lit + MAX_STRIDE) - 1)
	if not _finale and not _hopping and _lit >= _letters.size():
		_finale = true
		_finale_left = FINALE_SECONDS
		_celebrate()
	if _finale:
		_finale_left -= delta
	elif not _hopping:
		_wait_bounce(delta)


func _float_tiles() -> void:
	for i in _tiles.size():
		if i == 1 and not _finale:
			continue
		var bob := _tile_bob[i]
		bob.position.y = 0.0 if reduce_motion else sin(_t * 1.8 + i * 1.4) * 0.05
		bob.rotation.z = 0.0 if reduce_motion else sin(_t * 1.3 + i * 2.1) * 0.05


## Small continuous bounce while the next stage runs: up on a sine, a soft squash
## near the floor. Eased from the current pose, so it never jumps.
func _wait_bounce(delta: float) -> void:
	var phase := fmod(_t * 2.2, 1.0)
	var height := sin(phase * PI)
	var target_y := height * 0.28
	_star_bob.position.y = lerpf(_star_bob.position.y, target_y, 1.0 - exp(-18.0 * delta))
	var squash := (1.0 - smoothstep(0.0, 0.25, height)) * 0.16
	var stretch := smoothstep(0.3, 1.0, height) * 0.06
	var goal := Vector3(1.0 + squash - stretch, 1.0 - squash + stretch, 1.0)
	_star_squash.scale = _star_squash.scale.lerp(goal, 1.0 - exp(-20.0 * delta))


func _hop_to(i: int) -> void:
	_hopping = true
	var first := _lit
	var stride := i - first + 1
	var from := _star_tile.position + Vector3(0.0, _star_bob.position.y, 0.0)
	_star_tile.position = from
	_star_bob.position.y = 0.0
	var to := _perch(i)
	_hop_tween = create_tween()
	_hop_tween.tween_property(_star_squash, ^"scale", Vector3(1.26, 0.72, 1.0), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hop_tween.tween_property(_star_squash, ^"scale", Vector3(0.84, 1.22, 1.0), 0.08).set_trans(Tween.TRANS_SINE)
	_hop_tween.parallel().tween_method(_arc.bind(from, to, first, i), 0.0, 1.0, HOP_SECONDS + 0.06 * (stride - 1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hop_tween.parallel().tween_property(_star_squash, ^"scale", Vector3.ONE, 0.16).set_delay(0.08)
	_hop_tween.tween_callback(_land_on.bind(i))
	_hop_tween.tween_property(_star_squash, ^"scale", Vector3(1.28, 0.74, 1.0), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hop_tween.tween_callback(func() -> void:
		_hopping = false
		_gap = HOP_GAP - 0.06)


func _arc(u: float, from: Vector3, to: Vector3, first: int, last: int) -> void:
	var p := from.lerp(to, u)
	var height := HOP_HEIGHT * (1.0 + 0.35 * (last - first))
	p.y += sin(u * PI) * height
	p.z += sin(u * PI) * 0.5
	_star_tile.position = p
	_star.rotation.z = -u * PI
	# Letters flown over light up as the sparkle passes them; the last one on landing.
	for k in range(first, last):
		if _lit <= k and p.x >= _letter_rest[k].x:
			_lit = k + 1
			_flash(k, false)


func _land_on(i: int) -> void:
	for k in range(_lit, i):
		_flash(k, false)
	_lit = maxi(_lit, i + 1)
	_flash(i, true)
	var glow := create_tween()
	glow.tween_property(_star_material, ^"emission_energy_multiplier", 2.0, 0.08)
	glow.tween_property(_star_material, ^"emission_energy_multiplier", 0.4, 0.3)
	# The squash after landing springs back while the next hop is prepared.
	var spring := create_tween()
	spring.tween_property(_star_squash, ^"scale", Vector3.ONE, 0.35).set_delay(0.06).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Lights letter [param i]; the one landed on also dips under the sparkle's weight.
func _flash(i: int, landed: bool) -> void:
	var letter := _letters[i]
	var depth := 0.16 if landed else 0.07
	var dip := create_tween().set_parallel(true)
	dip.tween_method(_lit_step.bind(i), 0.0, 1.0, 0.2)
	dip.tween_property(letter, ^"position", _letter_rest[i] + Vector3(0.0, -depth, 0.0), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	dip.tween_property(letter, ^"scale", Vector3(1.0 + depth, 1.0 - depth * 1.1, 1.0), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	dip.chain().tween_property(letter, ^"position", _letter_rest[i], 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	dip.parallel().tween_property(letter, ^"scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _celebrate() -> void:
	var home := _tile_rest[1]
	var from := _star_tile.position
	var back := create_tween().set_parallel(true)
	back.tween_method(func(u: float) -> void:
		var p := from.lerp(home, u)
		p.y += sin(u * PI) * 1.4
		_star_tile.position = p
		_star_tile.scale = Vector3.ONE * lerpf(STAR_SCALE, 1.0, u)
		_star_tile.rotation.z = lerpf(0.0, -home.x / TILE_RADIUS, u), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in _tiles.size():
		var tile := _tiles[i]
		var at := 0.42 + i * 0.06
		var rest := _tile_rest[i]
		back.tween_property(tile, ^"position", rest + Vector3(0.0, 0.6, 0.0), 0.2).set_delay(at).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		back.tween_property(tile, ^"position", rest, 0.2).set_delay(at + 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for i in _letters.size():
		var letter := _letters[i]
		var at := 0.48 + i * 0.03
		back.tween_property(letter, ^"position", _letter_rest[i] + Vector3(0.0, 0.3, 0.0), 0.16).set_delay(at).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		back.tween_property(letter, ^"position", _letter_rest[i], 0.18).set_delay(at + 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	back.tween_callback(_run_shine).set_delay(0.7)
	back.tween_callback(_pop_all_sparks).set_delay(0.75)


func _pop_all_sparks() -> void:
	for spark in _sparks:
		var pop := create_tween()
		spark.scale = Vector3.ONE * 0.01
		pop.tween_property(spark, ^"scale", Vector3.ONE * 1.2, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(spark, ^"scale", Vector3.ONE, 0.2)
