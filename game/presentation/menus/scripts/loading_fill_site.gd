extends Control
## Loading look «El logo se llena» (2D): the title logo, drawn by code as separate
## pieces (title_icon.gd tiles, title_logo.gd wordmark), so each one moves on its
## own. The word fills with colour like a liquid as real stages finish; a tile hops
## with squash and stretch for every two letters filled; at the end the four tiles
## and the word jump together. Reduced motion: the fill steps and nothing hops.
##
## Site contract (loading_screen.gd): set_built, get_built, get_piece_count,
## get_lit_count, is_settled, reduce_motion.

const TitleIcon = preload("res://game/presentation/menus/scripts/title_icon.gd")
const TitleIcons = preload("res://game/presentation/menus/scripts/title_icons.gd")
const TitleLogo = preload("res://game/presentation/menus/scripts/title_logo.gd")
const FILL_SHADER: Shader = preload("res://game/presentation/menus/assets/shaders/logo_fill.gdshader")

const PIECES := 10
const TILE_SIZE := 140.0
const TILE_COLORS: Array[Color] = [
	Color(0.435, 0.839, 0.722), Color(0.639, 0.533, 0.937), Color(0.957, 0.537, 0.29), Color(0.239, 0.231, 0.267)]
## How fast the shown fill chases the real one (1/s): smooth, never ahead of it.
const FILL_RATE := 4.0
## Extra width the fill covers past the letters, so the sparks at both ends fill too.
const SPARK_MARGIN := 140.0
const HOP_GAP := 0.28
const FINALE_SECONDS := 1.0

var reduce_motion := false:
	set(value):
		reduce_motion = value
		if _logo != null:
			_logo.reduce_motion = value
		for icon in _icons:
			icon.reduce_motion = value

var _logo: Control
var _logo_holder: Control
var _icons: Array[Control] = []
var _fill_material: ShaderMaterial
var _built := 0
var _fill := 0.0
var _t := 0.0
var _hopped := 0
var _hop_wait := 0.0
var _finale := false
var _finale_left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(1300, 560)
	var stack := VBoxContainer.new()
	stack.name = "Stack"
	stack.add_theme_constant_override(&"separation", 0)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stack)
	var row := Container.new()
	row.name = "Icons"
	row.set_script(TitleIcons)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(row)
	for i in 4:
		# The row lays out and tilts the holder; the tile inside is free to hop.
		var holder := Control.new()
		holder.name = "Tile%d" % i
		holder.custom_minimum_size = Vector2(TILE_SIZE, TILE_SIZE)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(holder)
		var icon := Control.new()
		icon.set_script(TitleIcon)
		icon.set(&"kind", i)
		icon.set(&"tile_color", TILE_COLORS[i])
		icon.set(&"phase", i * 1.4)
		icon.size = Vector2(TILE_SIZE, TILE_SIZE)
		icon.pivot_offset = Vector2(TILE_SIZE * 0.5, TILE_SIZE)
		holder.add_child(icon)
		_icons.append(icon)
	_logo_holder = Control.new()
	_logo_holder.name = "Word"
	_logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(_logo_holder)
	_logo = Control.new()
	_logo.set_script(TitleLogo)
	_logo.set(&"font_size", 170)
	_logo_holder.add_child(_logo)


func _ready() -> void:
	# title_logo.gd sets its own shine material in _ready; swap in the fill one,
	# which keeps the shine uniforms it feeds.
	_fill_material = ShaderMaterial.new()
	_fill_material.shader = FILL_SHADER
	_logo.material = _fill_material
	var word_size := _logo.get_combined_minimum_size()
	_logo_holder.custom_minimum_size = word_size
	_logo.size = word_size
	_logo.pivot_offset = Vector2(word_size.x * 0.5, word_size.y)
	reduce_motion = reduce_motion


func set_built(count: int, _hurry: bool = false) -> void:
	var was := _built
	_built = clampi(count, 0, PIECES)
	if _built < was:  # a new load
		_fill = 0.0
		_hopped = 0
		_finale = false
		_finale_left = 0.0
	if reduce_motion:
		_fill = float(_built) / PIECES
		if is_node_ready():
			_apply_fill()


func get_built() -> int:
	return _built


func get_piece_count() -> int:
	return PIECES


## Letters the shown fill has fully covered.
func get_lit_count() -> int:
	return floori(_fill * PIECES + 0.001)


func is_settled() -> bool:
	if absf(_fill - float(_built) / PIECES) > 0.002:
		return false
	return _built < PIECES or reduce_motion or (_finale and _finale_left <= 0.0)


func _process(delta: float) -> void:
	_t += delta
	var target := float(_built) / PIECES
	if reduce_motion:
		_fill = target
	else:
		_fill = minf(target, _fill + (target - _fill) * (1.0 - exp(-FILL_RATE * delta)) + 0.05 * delta)
	_apply_fill()
	if reduce_motion:
		return
	_hop_wait -= delta
	var due := get_lit_count() / 2
	if not _finale and _hopped < due and _hop_wait <= 0.0:
		_hop(_icons[_hopped % _icons.size()], 1.0, 0.0)
		_hopped += 1
		_hop_wait = HOP_GAP
	if not _finale and _built >= PIECES and _fill >= 0.999:
		_finale = true
		_finale_left = FINALE_SECONDS
		_celebrate()
	if _finale:
		_finale_left -= delta
	else:
		# The word breathes, anchored at its feet.
		var b := sin(_t * 2.4) * 0.015
		_logo.scale = Vector2(1.0 - b, 1.0 + b)


func _apply_fill() -> void:
	var width := _logo.size.x
	var local_x := lerpf(-SPARK_MARGIN, width + SPARK_MARGIN, _fill)
	if _fill <= 0.0:
		local_x = -100000.0
	elif _fill >= 0.999:
		local_x = 100000.0
	var xform := _logo.get_global_transform()
	_fill_material.set_shader_parameter(&"fill_x", (xform * Vector2(local_x, 0.0)).x)
	_fill_material.set_shader_parameter(&"edge_wave", 10.0 * xform.get_scale().y)
	_fill_material.set_shader_parameter(&"time", _t)


## Anticipation squash, stretched rise, squashed landing, wobble back.
func _hop(piece: Control, height: float, delay: float) -> void:
	var rise := -70.0 * height
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(piece, ^"scale", Vector2(1.22, 0.76), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(piece, ^"scale", Vector2(0.86, 1.18), 0.1).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(piece, ^"position:y", rise, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(piece, ^"scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE)
	tw.tween_property(piece, ^"position:y", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(piece, ^"scale", Vector2(1.18, 0.82), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(piece, ^"scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _celebrate() -> void:
	for i in _icons.size():
		_hop(_icons[i], 1.3, i * 0.06)
	_logo.scale = Vector2.ONE
	_hop(_logo, 0.6, 0.12)
