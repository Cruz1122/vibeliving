extends HBoxContainer
## One HUD row: icon, outlined name and a pill bar with the percentage inside.
## Compact rows (show_labels off: the HUD since 12/12) drop the name and the percentage:
## the reactive icon (hud_bar_icon.gd) sits on a glass figure over the left end of the bar,
## which is cut around it, and the bar's right tip (and its fill's) takes the figure's sides. Any row can show a debuff ([method set_debuff]).
## Internal to hud.tscn; the HUD root is the only public API
## (docs/contracts/presentation_hud.md). Effect parameters come from HudStyle.
## Effects: RAINBOW grows with the value (dopamine, team 1/12); PULSE throbs more and
## faster as the value grows and the bar turns red at 100 % (stress, as before 1/12,
## user 2/12); FULL_SHINE plays for a while when the HUD turns it on and the bar shows
## 100 % (rumination; glow and sparkles only at 100 %). The rumination bar is always
## drawn as a liquid with a wavy surface that sloshes when the level changes (its design
## since #10, user 6/12). Sleep has no
## bar effect (its effect is on the screen). The icons keep their first colors.
## A row can also draw a thin tick at a threshold, lit once the shown value reaches it
## (stress: where the vibecoding zone starts shrinking, #179). Colors do not change.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PillBarShader: Shader = preload("res://game/presentation/hud/assets/shaders/pill_bar.gdshader")
const BarIcon = preload("res://game/presentation/hud/scripts/hud_bar_icon.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")

## The FULL_SHINE effect started (true) or stopped (false) on screen. It starts only once
## the shown value reaches 100 %, so the HUD syncs the sparkles with it.
signal full_shown_changed(on: bool)

## Animated effect of this bar. Its parameters live in HudStyle.
enum Effect { NONE, RAINBOW, FULL_SHINE, PULSE }

## Compact row: icon badge side, how much it overlaps the bar and the bar size. The bar
## is cut around the badge (a round notch NOTCH_GAP wider than the badge) so it never
## shows behind it (user, 8/12). Sizes are 80 % of the 12/12 row (user, 8/12).
const COMPACT_ICON: float = 46.0
const COMPACT_OVERLAP: int = 19
const COMPACT_BAR := Vector2(336, 24)
const NOTCH_GAP: float = 3.0
## Seconds for a debuff to fade in or out.
const DEBUFF_FADE: float = 0.35
## Seconds for the capacity limit to slide to a new value, and for its flash to fade.
const CAPACITY_SLIDE: float = 0.6
const CAPACITY_FLASH: float = 0.9
## Seconds the threshold tick flashes after [method flash_marker].
const MARKER_FLASH: float = 0.9
## Compact rows draw their name and percentage inside the bar, and a danger glyph at its
## right end that is not colour (UIX-010). The percentage keeps clear of the glyph.
const LABEL_INSET: float = 6.0
const ALERT_SLOT: float = 36.0
const ALERT_INSET: float = 14.0
const ALERT_GLYPH: String = "!"

@export var display_name: String = ""
@export var icon_kind: BarIcon.Kind = BarIcon.Kind.BRAIN
@export var fill_color: Color = Color.WHITE
@export var effect: Effect = Effect.NONE
## Bar color while the row is critical (stress at 100 %; transparent = no change).
## The icon keeps fill_color.
@export var critical_color: Color = Color(0, 0, 0, 0)
## Icon colour when it differs from the bar (transparent = fill_color). Sleep uses a
## lighter blue so the moon reads on the dark disc (user, 7/12).
@export var icon_color: Color = Color(0, 0, 0, 0)
## Name and percentage (employee panel). Off: compact HUD row, icon on the bar's end.
@export var show_labels: bool = true

var _style: HudStyle
var _shown: float = 0.0
var _alert: bool = false
var _critical: bool = false
var _full_left: float = 0.0
var _full_requested: bool = false
var _full: bool = false
var _tween: Tween
var _material: ShaderMaterial
var _time: float = 0.0
var _phase: float = 0.0
var _intensity: float = 0.0
var _marker: float = -1.0
var _marker_reached: bool = false
var _marker_flash: float = 0.0
var _slosh: float = 0.0
var _debuff_target: float = 0.0
var _debuff: float = 0.0
var _debuff_time: float = 0.0
var _capacity: float = 1.0
var _capacity_shown: float = 1.0
var _capacity_flash: float = 0.0
var _capacity_tween: Tween
var _labels_left: float = 0.0
var _pulse_hz: float = 0.0
var _labels_pinned: bool = false
var _alert_glyph: Label

@onready var _icon: Control = $Icon
@onready var _name_label: Label = $Name
@onready var _bar: ColorRect = $Bar
@onready var _percent_label: Label = $Bar/Percent


func _ready() -> void:
	_name_label.text = display_name
	_icon.kind = icon_kind
	_material = ShaderMaterial.new()
	_material.shader = PillBarShader
	_material.set_shader_parameter(&"track_color", Palette.TRACK)
	_material.set_shader_parameter(&"border_color", Palette.BAR_BORDER)
	_bar.material = _material
	# The panel rows hold the percentage inside the bar: a denser glass keeps it legible.
	_material.set_shader_parameter(&"glass_alpha", 0.9 if show_labels else 0.62)
	if not show_labels:
		_setup_compact_labels()
		add_theme_constant_override(&"separation", -COMPACT_OVERLAP)
		_icon.custom_minimum_size = Vector2.ONE * COMPACT_ICON
		_icon.z_index = 1
		_icon.badge = true
		_bar.custom_minimum_size = COMPACT_BAR
		# The bar's tip echoes its badge: same number of sides (user, 8/12).
		_material.set_shader_parameter(&"tip_sides", QuickShape.SIDES[BarIcon.FIGURES[icon_kind]])
	_bar.resized.connect(_on_bar_resized)
	_on_bar_resized()
	_refresh_fill()
	_set_capacity_shown(_capacity_shown)
	_apply(_shown)


## The name and the percentage live inside the bar of a compact row, hidden until the HUD
## asks for them; the alert glyph sits at the bar's right end.
func _setup_compact_labels() -> void:
	_name_label.reparent(_bar, false)
	_name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.custom_minimum_size = Vector2.ZERO
	_name_label.add_theme_constant_override(&"outline_size", 3)
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_percent_label.offset_right = -ALERT_SLOT
	_percent_label.add_theme_constant_override(&"outline_size", 3)
	_alert_glyph = Label.new()
	_alert_glyph.name = "AlertGlyph"
	_alert_glyph.text = ALERT_GLYPH
	_alert_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_glyph.theme_type_variation = &"BoldLabel"
	_alert_glyph.add_theme_color_override(&"font_color", Palette.TEXT)
	_alert_glyph.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_alert_glyph.add_theme_constant_override(&"outline_size", 4)
	_alert_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_alert_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_alert_glyph.visible = false
	_bar.add_child(_alert_glyph)
	_alert_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_alert_glyph.offset_right = -ALERT_INSET
	_apply_label_font(16)
	_refresh_labels()


func _apply_label_font(size: int) -> void:
	for label: Label in [_name_label, _percent_label]:
		label.add_theme_font_size_override(&"font_size", size)
	if _alert_glyph != null:
		_alert_glyph.add_theme_font_size_override(&"font_size", size + 4)


## Applies the shared HUD style (font size, effect parameters).
func apply_style(style: HudStyle) -> void:
	_style = style
	if is_node_ready():
		_icon.reduce_motion = style.reduce_motion
		if show_labels:
			_percent_label.add_theme_font_size_override(&"font_size", style.percent_font_size)
		else:
			_apply_label_font(style.bar_labels_font_size)
		if effect == Effect.RAINBOW:
			var texture: GradientTexture1D = style.make_iridescent_texture()
			_material.set_shader_parameter(&"fill_gradient", texture)
			_icon.gradient = texture.gradient  # the dopamine sparkle takes the bar's colours (team, 7/12)
		_refresh_marker()


## Moves the shown value to [param target] over [param duration] seconds (0 = instant).
func show_value(target: float, duration: float) -> void:
	if effect == Effect.FULL_SHINE and absf(target - _shown) > 0.001:
		_slosh = 1.0  # the liquid sloshes when the level changes
	if _tween != null:
		_tween.kill()
		_tween = null
	if duration <= 0.0 or not is_inside_tree():
		_apply(target)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, _shown, target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Alert level of a danger bar. The colours and icons stay as decided on 2/12; a compact
## row adds a "!" at the right end of its bar, a cue that does not rely on colour.
func set_alert(alert: bool) -> void:
	_alert = alert
	if _alert_glyph != null:
		_alert_glyph.visible = alert
		_refresh_labels()


## Critical level (stress at 100 %, as before 1/12): the bar takes critical_color.
func set_critical(critical: bool) -> void:
	_critical = critical and critical_color.a > 0.0
	_refresh_fill()


func is_critical() -> bool:
	return _critical


func is_alert() -> bool:
	return _alert


## True while the "!" of a danger bar above its threshold is drawn (compact rows).
func is_alert_glyph_shown() -> bool:
	return _alert_glyph != null and _alert_glyph.visible


## Shows the name and percentage of a compact row for [param seconds] (UX-D7). A newer
## call restarts the time.
func flash_labels(seconds: float) -> void:
	_labels_left = maxf(seconds, 0.0)
	_refresh_labels()


## Keeps the labels of a compact row on while [param pinned] (always-on option, or the
## inventory open) and hands them back to the timer when it turns off.
func set_labels_pinned(pinned: bool) -> void:
	_labels_pinned = pinned
	_refresh_labels()


func are_labels_shown() -> bool:
	return _labels_pinned or _labels_left > 0.0


func _refresh_labels() -> void:
	if show_labels or _alert_glyph == null:
		return
	var shown: bool = are_labels_shown()
	_name_label.visible = shown
	_percent_label.visible = shown
	# The percentage keeps clear of the "!" only while that is drawn.
	_percent_label.offset_right = -ALERT_SLOT if _alert_glyph.visible else -LABEL_INSET


## Shows (or hides) a debuff on this bar: dark stripes and chevrons flowing backwards
## over the fill, a red-purple pulse on the border and a down-arrow badge on the icon.
## [param strength] 0-1 scales it; it fades in and out over DEBUFF_FADE.
func set_debuff(active: bool, strength: float = 1.0) -> void:
	_debuff_target = clampf(strength, 0.0, 1.0) if active else 0.0
	if not is_inside_tree() or (_style != null and _style.reduce_motion):
		_debuff = _debuff_target
		_refresh_debuff()


## Limits the bar to [param capacity] (0-1; 1 = no limit). A debuff can drain a bar
## ([method set_debuff]) or cap it: the lost share becomes a red-purple glass segment
## eating the bar from its right end, round at both ends (afflictions of a climbing
## game's stamina bar, user 8/12), and the icon shows a padlock. The edge slides to a new limit
## with a flash; with reduce motion it jumps.
func set_capacity(capacity: float) -> void:
	var target: float = clampf(capacity, 0.0, 1.0)
	if is_equal_approx(target, _capacity):
		return
	_capacity = target
	if _capacity_tween != null:
		_capacity_tween.kill()
		_capacity_tween = null
	if not is_inside_tree() or (_style != null and _style.reduce_motion):
		_set_capacity_shown(target)
		return
	_capacity_flash = 1.0
	_capacity_tween = create_tween()
	_capacity_tween.tween_method(_set_capacity_shown, _capacity_shown, target, CAPACITY_SLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func get_capacity() -> float:
	return _capacity


## True while the bar shows a capacity limit.
func is_capped() -> bool:
	return _capacity < 0.999


func _set_capacity_shown(value: float) -> void:
	_capacity_shown = value
	if _material != null:
		_material.set_shader_parameter(&"capacity", value)
	_icon.capped = is_capped()


func is_debuffed() -> bool:
	return _debuff_target > 0.0


## Debuff strength drawn right now (tests).
func get_debuff_strength() -> float:
	return _debuff


func _refresh_debuff() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"debuff", _debuff)
	_material.set_shader_parameter(&"debuff_time", _debuff_time)
	_icon.debuff = _debuff


## Draws a thin tick across the track at [param at] (0-1); a negative value removes it.
## The tick is faint below it and lit once the shown value reaches it.
func set_marker(at: float) -> void:
	_marker = at if at >= 0.0 else -1.0
	_refresh_marker()


func get_marker() -> float:
	return _marker


## Brightens the tick once, then fades it back (the stress zone just shrank). With
## reduce_motion the tick stays lit and static, so the information stays.
func flash_marker() -> void:
	if _marker < 0.0 or _style == null or _style.reduce_motion:
		return
	_marker_flash = 1.0
	_refresh_marker()


## How bright the tick flash is now (0-1).
func get_marker_flash() -> float:
	return _marker_flash


## True while the shown value is at or above the tick.
func is_marker_reached() -> bool:
	return _marker_reached


## Allows the FULL_SHINE effect (the HUD does it only at 100 %). It starts when the bar
## also shows 100 %, lasts style.rumination_full_seconds and fades; turning it off
## stops it at once. Other rows ignore it.
func set_full_effect(on: bool) -> void:
	_full_requested = on and effect == Effect.FULL_SHINE
	_update_full()


func is_full_effect_shown() -> bool:
	return _full


func _update_full() -> void:
	var active: bool = _full_requested and _shown >= 1.0
	if active == _full:
		return
	_full = active
	_phase = 0.0
	_intensity = 1.0 if _full else 0.0
	_full_left = _full_seconds() if _full else 0.0
	if _material != null:
		_material.set_shader_parameter(&"glow", 0.0)
	_refresh_fill()
	full_shown_changed.emit(_full)


func get_shown_value() -> float:
	return _shown


func get_percent_text() -> String:
	return _percent_label.text


## Beats per second of this row's stress pulse right now (tests).
func get_current_pulse_hz() -> float:
	return _pulse_hz


## Current strength (0-1) of this row's animated effect.
func get_effect_intensity() -> float:
	return _intensity


## Fill color drawn right now.
func get_current_fill_color() -> Color:
	return _material.get_shader_parameter(&"fill_color")


func _process(delta: float) -> void:
	if _labels_left > 0.0:
		_labels_left = maxf(_labels_left - delta, 0.0)
		if _labels_left == 0.0:
			_refresh_labels()
	if _debuff != _debuff_target or _debuff > 0.0 or is_capped():
		_debuff = move_toward(_debuff, _debuff_target, delta / DEBUFF_FADE)
		# The same clock drives the drain chevrons and the creeping affliction bands.
		if _style == null or not _style.reduce_motion:
			_debuff_time += delta
		_refresh_debuff()
	if _marker_flash > 0.0:
		_marker_flash = move_toward(_marker_flash, 0.0, delta / MARKER_FLASH)
		_refresh_marker()
	if _capacity_flash > 0.0:
		_capacity_flash = move_toward(_capacity_flash, 0.0, delta / CAPACITY_FLASH)
		_material.set_shader_parameter(&"capacity_flash", _capacity_flash)
	if _style == null:
		return
	match effect:
		Effect.RAINBOW:
			_process_rainbow(delta)
		Effect.FULL_SHINE:
			_process_liquid(delta)
			_process_full_shine(delta)
		Effect.PULSE:
			_process_pulse(delta)


## Stress pulse as before 1/12: from style.stress_pulse_start the bar throbs, bigger,
## brighter, redder and faster as the value grows.
func _process_pulse(delta: float) -> void:
	if _style.reduce_motion:
		if _intensity > 0.0:
			_intensity = 0.0
			_set_motion(0.0, 0.0, 0.0, 0.0)
			_bar.scale = Vector2.ONE
			_icon.beat = 0.0
			_refresh_fill()
		return
	_time += delta
	_intensity = _ramp(_style.stress_pulse_start)
	_pulse_hz = lerpf(_style.stress_pulse_min_hz, _style.stress_pulse_max_hz, _intensity)
	_phase += delta * _pulse_hz
	var beat: float = pow(0.5 + 0.5 * sin(_phase * TAU), 3.0) * _intensity
	# A heartbeat, not a stretch: the bar swells in thickness only, so its length (and
	# the value it shows) never changes (user, 8/12).
	_bar.scale = Vector2(1.0, 1.0 + 2.0 * _style.stress_pulse_scale * beat)
	_set_motion(0.0, 0.0, 0.0, _style.stress_pulse_glow * beat)
	# Redden in sync with the beat, from the current base color (orange, or red at 100 %).
	var base: Color = critical_color if _critical else fill_color
	var live: Color = base.lerp(_style.stress_pulse_color, _style.stress_pulse_redden * beat)
	_material.set_shader_parameter(&"fill_color", live)
	# The thermometer throbs and reddens with the bar (team, 7/12).
	_icon.beat = beat
	_icon.color = live if icon_color.a <= 0.0 else icon_color.lerp(live, beat)


func _process_rainbow(delta: float) -> void:
	if _style.reduce_motion:
		if _intensity > 0.0:
			_intensity = 0.0
			_set_motion(0.0, 0.0, 0.0, 0.0)
			_icon.beat = 0.0
		return
	_time += delta
	_intensity = _ramp(_style.rainbow_start)
	_phase += delta * lerpf(_style.rainbow_speed_min, _style.rainbow_speed_max, _intensity)
	_set_motion(_phase, _style.rainbow_wobble_max * _intensity, _style.rainbow_shimmer_max * _intensity, 0.0)
	# The sparkle's colours slide and shimmer with the bar's.
	_icon.gradient_phase = _phase * 0.1
	_icon.beat = _intensity * pow(0.5 + 0.5 * sin(_phase * TAU), 2.0) * 0.7


func _process_full_shine(delta: float) -> void:
	if not _full or _intensity <= 0.0:
		return
	# It lasts a while and fades (user, 2/12); it comes back after dropping below 100 %.
	_full_left = maxf(_full_left - delta, 0.0)
	var fade: float = maxf(_style.rumination_full_fade, 0.001)
	_intensity = clampf(_full_left / fade, 0.0, 1.0)
	if _intensity <= 0.0:
		_material.set_shader_parameter(&"glow", 0.0)
		_icon.beat = 0.0
		_refresh_fill()
		return
	if _style.reduce_motion:
		# A still glow: the information stays, nothing moves.
		_material.set_shader_parameter(&"glow", _style.rumination_full_glow * 0.6 * _intensity)
		return
	_phase += delta * _style.rumination_shine_speed * 0.5
	var shine: float = 0.5 + 0.5 * sin(_phase * TAU)
	_material.set_shader_parameter(&"glow", _style.rumination_full_glow * (0.35 + 0.65 * shine) * _intensity)
	_icon.beat = shine * _intensity
	_icon.gradient_phase = _phase * 0.15  # the sparks turn slowly with the shine


## Liquid surface of the rumination bar at every level. With reduce motion the wavy
## surface stays, it just does not move.
func _process_liquid(delta: float) -> void:
	if not _style.reduce_motion:
		_time += delta * _style.liquid_wave_speed
		_slosh = move_toward(_slosh, 0.0, delta * 1.2)
	_material.set_shader_parameter(&"liquid_time", _time)
	_material.set_shader_parameter(&"liquid_amp_px", _style.liquid_wave_px + _style.liquid_slosh_px * _slosh)


func _full_seconds() -> float:
	return _style.rumination_full_seconds if _style != null else 5.0


## 0 below [param start], rising smoothly to 1 at a full bar.
func _ramp(start: float) -> float:
	if _shown <= start:
		return 0.0
	return smoothstep(start, 1.0, _shown) if start < 1.0 else 1.0


func _set_motion(scroll: float, wobble: float, shimmer: float, glow: float) -> void:
	_material.set_shader_parameter(&"anim_time", _time)
	_material.set_shader_parameter(&"scroll_offset", scroll)
	_material.set_shader_parameter(&"wobble", wobble)
	_material.set_shader_parameter(&"shimmer", shimmer)
	_material.set_shader_parameter(&"glow", glow)


func _apply(value: float) -> void:
	_shown = value
	if not is_node_ready():
		return
	_material.set_shader_parameter(&"value", value)
	_percent_label.text = "%d%%" % roundi(value * 100.0)
	_icon.level = value
	_update_full()
	_refresh_marker()


func _refresh_marker() -> void:
	_marker_reached = _marker >= 0.0 and _shown >= _marker - 0.0001
	if _material == null:
		return
	_material.set_shader_parameter(&"tick_pos", _marker)
	_material.set_shader_parameter(&"tick_color", Palette.BAR_BORDER)
	var dim: float = _style.stress_zone_tick_dim_alpha if _style != null else 0.35
	var lit: float = _style.stress_zone_tick_lit_alpha if _style != null else 0.95
	_material.set_shader_parameter(&"tick_alpha", lerpf(lit if _marker_reached else dim, 1.0, _marker_flash))


func _refresh_fill() -> void:
	if _material == null:
		return
	var color: Color = critical_color if _critical else fill_color
	_material.set_shader_parameter(&"fill_color", color)
	_material.set_shader_parameter(&"use_gradient", effect == Effect.RAINBOW)
	_material.set_shader_parameter(&"liquid", 1.0 if effect == Effect.FULL_SHINE else 0.0)
	_icon.color = icon_color if icon_color.a > 0.0 else fill_color
	_refresh_debuff()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and not show_labels and is_node_ready():
		_refresh_notch.call_deferred()


## Cuts the bar around the badge, in the bar's local pixels, and starts the fill at the
## cut so a low value never hides under the badge.
func _refresh_notch() -> void:
	if _material == null or show_labels:
		return
	var center: Vector2 = _icon.position + _icon.size * 0.5 - _bar.position
	var radius: float = minf(_icon.size.x, _icon.size.y) * 0.5 + NOTCH_GAP
	_name_label.offset_left = maxf(center.x + radius, 0.0) + LABEL_INSET
	_material.set_shader_parameter(&"notch_center", center)
	_material.set_shader_parameter(&"notch_radius", radius)
	_material.set_shader_parameter(&"lead_px", maxf(center.x + radius, 0.0))


func _on_bar_resized() -> void:
	_material.set_shader_parameter(&"rect_size", _bar.size)
	_refresh_notch()
	_bar.pivot_offset = _bar.size * 0.5  # the stress heartbeat swells from the middle line
