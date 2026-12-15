extends Control
## Always-visible HUD: the four well-being bars, the hour, the balance, the 04:00 notice
## and the quick access. It only displays values it receives; its single intent is
## [signal quick_slot_select_requested].
## Contract: docs/contracts/presentation_hud.md (#9, #136, status: proposed).
## Look and feel comes from [member style]. Team decisions of 1/12 (R5 must record them
## against the GDD): dopamine effect grows with the value, only the hour is shown, the
## balance has its own pill, the HUD can be scaled, and slots can show 3D models.
## User decisions of 2/12: sleep and stress keep their effects of before 1/12, growing
## with the value (dark blue screen and eyelids; red edge glow, bar pulse and red tint
## at 100 %), and rumination shines only at 100 %, for a while.
## #189: a notice when an unexpected event starts or ends (and a chip under the clock
## while it lasts), and the panel that E opens on an employee (state, assign, fire).
## Screen effects by well-being (#179): extreme sleep (from style.sleep_extreme_start)
## adds slower, heavier eyelids and a darker vignette; dopamine flashes briefly each time
## it reaches 100 %; a tick on the stress bar marks where the vibecoding zone shrinks;
## and no overlay hides the band of the vibecoding timing bar (style.timing_band_*).

## The player asked for another quick access slot (wheel or keys 1-4). The HUD does not
## select it: the composition answers with [method set_selected_quick_slot].
signal quick_slot_select_requested(slot_id: StringName)
## Employee panel (#189, EMP-007): the player chose a project for the employee (`&""` =
## none). The panel waits ("Enviando…") until [method show_employee_panel] arrives again.
signal employee_assign_requested(employee_id: StringName, project_id: StringName)
## The player pressed "Despedir" and confirmed it. Same pending rule; R1 closes the panel
## with [method close_employee_panel] when the employee is gone.
signal employee_fire_requested(employee_id: StringName)
## The player closed the employee panel (Cerrar or Esc). The panel is already hidden;
## R1 gives the mouse back to the first-person view.
signal employee_panel_closed(employee_id: StringName)

## Upper bound of the doze eyelid, whatever a style resource says (A12-013).
const SLEEP_DOZE_EYELID_CAP: float = 0.9

const StatusRow = preload("res://game/presentation/hud/scripts/hud_status.gd")
const BalancePill = preload("res://game/presentation/hud/scripts/hud_balance.gd")
const LockNotice = preload("res://game/presentation/hud/scripts/hud_lock_notice.gd")
const QuickAccess = preload("res://game/presentation/hud/scripts/hud_quick_access.gd")
const ItemWheel = preload("res://game/presentation/hud/scripts/hud_item_wheel.gd")
const EventNotice = preload("res://game/presentation/hud/scripts/hud_event_notice.gd")
const EventChips = preload("res://game/presentation/hud/scripts/hud_event_chips.gd")
const EmployeePanel = preload("res://game/presentation/hud/scripts/hud_employee_panel.gd")
const ShaderParams = preload("res://game/presentation/hud/scripts/hud_shader_params.gd")
## Unexpected events of the GDD (CON-026, OQ-13). Other ids are shown with a generic title.
const EVENT_IDS: Array[StringName] = [&"ai_outage", &"employee_absence", &"requirements_change", &"connectivity"]
const LAST_HOUR: int = 23
## Hard ceiling of the full-screen edge pulse, whatever the style says (A12-012).
const MAX_EDGE_PULSE_HZ: float = 2.0
## Kind of the event notice that announces the day-end cue (an unknown kind draws "!").
const DAY_END_CUE_KIND: StringName = &"day_end_near"
const LAST_MINUTE: int = 59
const FIRST_DAY: int = 1
const NO_SLOT: StringName = &""
## The rumination effect only plays at a full bar (decision of 1/12, not a tunable).
const RUMINATION_FULL: float = 1.0
## Dopamine "full" for its one-shot flash (#179), like the rumination threshold.
const DOPAMINE_FULL: float = 1.0
## Shortest time between two dopamine flashes (T-324: at most two per second).
const DOPAMINE_FLASH_MIN_INTERVAL: float = 0.5
## Distance of the notice to the top edge, and to whatever it has to dodge, at scale 1.
const NOTICE_TOP: float = 24.0
const NOTICE_GAP: float = 16.0
## Height of the notice in hud_lock_notice.tscn; its minimum size can make it taller.
const NOTICE_BASE_HEIGHT: float = 100.0
## Half the width of the event notice in hud.tscn (offsets -330 / 330).
const EVENT_NOTICE_HALF_WIDTH: float = 330.0

## When the bars show their name and percentage (UX-D7). ON_CHANGE: for
## style.bar_labels_seconds after a bar moved by style.bar_labels_change. ALWAYS: the
## "Mostrar valores de barras" option.
enum BarLabelsMode { ON_CHANGE, ALWAYS }

## Canonical bar ids shared with the vitals contract (#35) and AppRoot (#78).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]
const DANGER_IDS: Array[StringName] = [&"sleep", &"stress"]
const STRESS_ID: StringName = &"stress"
## Stress where the vibecoding zone shrinks a second time (state modifiers, row 33).
const STRESS_ZONE_SECOND_STEP: float = 0.9
const SLEEP_ID: StringName = &"sleep"
const DOPAMINE_ID: StringName = &"dopamine"
const RUMINATION_ID: StringName = &"rumination"
const DEFAULT_STYLE: HudStyle = preload("res://game/presentation/hud/hud_style_default.tres")

## Tunable parameters. Assign a duplicate before changing values at runtime,
## because the default .tres is shared by every HUD instance.
@export var style: HudStyle = DEFAULT_STYLE:
	set(value):
		style = value if value != null else DEFAULT_STYLE
		if is_node_ready():
			_apply_style()

var _placing_event_notice: bool = false
var _notice_placements: int = 0
var _layout_queued: bool = false
var _layout_frame: int = -1
var _clock_minutes: int = -1   # last time shown, in minutes since 00:00; -1 before the first
var _values: Dictionary[StringName, float] = {}
var _labelled_values: Dictionary[StringName, float] = {}   # value when the labels last showed
var _labels_mode: BarLabelsMode = BarLabelsMode.ON_CHANGE
var _labels_held: bool = false
var _debuffs: Dictionary[StringName, float] = {}
var _capacities: Dictionary[StringName, float] = {}
var _ui_scale: float = 1.0
var _dopamine_strength: float = 0.0
var _dopamine_time: float = 0.0
var _breath_phase: float = 0.0
var _wave_phase: float = 0.0
var _sparkle_armed: bool = true
var _sparkle_bursts: int = 0
var _events: Array[Dictionary] = []   # events going on: {id, title, detail}
var _sleep_strength: float = 0.0
var _blink_phase: float = 0.0
var _stress_edge: float = 0.0
var _stress_phase: float = 0.0
var _stress_pulse_hz: float = 0.0
var _sleep_extreme: float = 0.0
var _dopamine_armed: bool = true
var _dopamine_flash_left: float = 0.0
var _dopamine_cooldown_left: float = 0.0
var _dopamine_flash: float = 0.0
var _dopamine_flashes: int = 0
var _reticle: Control = null
var _reticle_view_active: bool = false
var _reticle_focus_text: String = ""

@onready var _stress_tint: ColorRect = $StressTint
@onready var _sleep_tint: ColorRect = $SleepTint
@onready var _dopamine_aura: ColorRect = $DopamineAura
@onready var _sparkles: CPUParticles2D = $SparkleBurst
@onready var _rows: Dictionary[StringName, Node] = {
	&"dopamine": $Margin/Rows/DopamineRow,
	&"sleep": $Margin/Rows/SleepRow,
	&"stress": $Margin/Rows/StressRow,
	&"rumination": $Margin/Rows/RuminationRow,
}


var _item_wheel: Control
var _doze: float = 0.0
var _band_active: bool = false
var _panels_shown: bool = true
var _quick_access_shown: bool = true
var _psychosis: bool = false
var _stress_zone_step: int = 0   # 0 below the first zone step, 1 at 70 %, 2 at 90 %
## False until the stress bar has had its first value: a load that starts at 80 % stress
## is the state the player left, not a climb, so the first sync never flashes the mark.
var _stress_zone_seeded: bool = false
var _psychosis_lift: float = 0.0   # 0-1: how far psychosis holds the eyelids open


func _init() -> void:
	for bar_id in BAR_IDS:
		_values[bar_id] = 0.0
		_labelled_values[bar_id] = 0.0


func _ready() -> void:
	_sparkles.texture = _make_sparkle_texture()
	_sparkles.visible = false
	_reticle = get_node_or_null("Reticle") as Control
	_apply_reticle_state()
	_rows[RUMINATION_ID].full_shown_changed.connect(_on_rumination_full_shown)
	resized.connect(_place_sparkles)
	_place_sparkles()
	_quick().select_requested.connect(quick_slot_select_requested.emit)
	_item_wheel = ItemWheel.new()
	_item_wheel.name = "ItemWheel"
	add_child(_item_wheel)
	_employee_panel().assign_pressed.connect(employee_assign_requested.emit)
	_employee_panel().fire_pressed.connect(employee_fire_requested.emit)
	_employee_panel().closed.connect(employee_panel_closed.emit)
	_event_chips().show_events(_events)
	_apply_style()
	_refresh_bar_labels_pin()
	for bar_id in BAR_IDS:
		_rows[bar_id].show_value(_values[bar_id], 0.0)
		if _debuffs.get(bar_id, 0.0) > 0.0:
			_rows[bar_id].set_debuff(true, _debuffs[bar_id])
		_rows[bar_id].set_capacity(_capacities.get(bar_id, 1.0))
		_refresh_level(bar_id)
	# Keep every group on its corner when a size changes (text, screen, scale).
	for group: Control in [self, _margin(), _balance(), _notice(), _quick(), _event_notice(), _employee_panel()]:
		group.resized.connect(_queue_layout)
	# Wrapped chip texts settle a frame late: the event notice dodges their final size.
	_event_chips().resized.connect(_queue_layout)
	_employee_panel().visibility_changed.connect(_queue_layout)
	_apply_ui_scale()


## Shows [param value] (normalized 0.0-1.0, display only) for [param bar_id].
## Out-of-range values are clamped; NaN and unknown ids are ignored with a warning.
func set_bar_value(bar_id: StringName, value: float) -> void:
	if not _values.has(bar_id):
		push_warning("Hud.set_bar_value: unknown bar id '%s'." % bar_id)
		return
	if is_nan(value):
		push_warning("Hud.set_bar_value: NaN for '%s' ignored." % bar_id)
		return
	var clamped: float = clampf(value, 0.0, 1.0)
	_values[bar_id] = clamped
	if not is_node_ready():
		_labelled_values[bar_id] = clamped   # a value that was already there is no change
		if bar_id == STRESS_ID:
			_stress_zone_step = _stress_zone_step_of(clamped)
			_stress_zone_seeded = true
		return
	if absf(clamped - _labelled_values[bar_id]) >= style.bar_labels_change - 0.0001:
		_labelled_values[bar_id] = clamped
		_rows[bar_id].flash_labels(style.bar_labels_seconds)
	_rows[bar_id].show_value(clamped, style.transition_duration)
	_refresh_level(bar_id)
	if bar_id == STRESS_ID:
		_refresh_stress_zone_mark()


## Chooses when the bars show their name and percentage: after a change of 10 points or
## more ([constant BarLabelsMode.ON_CHANGE], the default) or always (the option
## "Mostrar valores de barras"). Display only; the session passes the saved option.
func set_bar_labels_mode(mode: BarLabelsMode) -> void:
	_labels_mode = mode
	_refresh_bar_labels_pin()


func get_bar_labels_mode() -> BarLabelsMode:
	return _labels_mode


## The session holds the labels on while the inventory is open (the player's "show
## details" moment) and releases them when it closes.
func set_bar_labels_held(held: bool) -> void:
	_labels_held = held
	_refresh_bar_labels_pin()


func _refresh_bar_labels_pin() -> void:
	if not is_node_ready():
		return
	var pinned: bool = _labels_held or _labels_mode == BarLabelsMode.ALWAYS
	for bar_id in BAR_IDS:
		_rows[bar_id].set_labels_pinned(pinned)


## Last accepted (target) value for [param bar_id]; 0.0 for unknown ids.
func get_bar_value(bar_id: StringName) -> float:
	return _values.get(bar_id, 0.0)


## Marks a debuff on [param bar_id] (a negative modifier is active): the bar shows dark
## stripes and chevrons flowing backwards over the fill and a red-purple pulse on its
## border, and its icon a small down-arrow badge. [param strength] (0-1) scales the
## look. Display only; unknown ids are ignored with a warning.
func set_bar_debuff(bar_id: StringName, active: bool, strength: float = 1.0) -> void:
	if not _values.has(bar_id):
		push_warning("Hud.set_bar_debuff: unknown bar id '%s'." % bar_id)
		return
	_debuffs[bar_id] = clampf(strength, 0.0, 1.0) if active else 0.0
	if is_node_ready():
		_rows[bar_id].set_debuff(active, strength)


## Limits [param bar_id] to [param capacity] (0-1, 1 = no limit): the end of the bar
## past it is hatched and locked, and its icon shows a padlock (a debuff that caps the
## bar instead of draining it). AppRoot pushes it from VitalsState. Display only.
func set_bar_capacity(bar_id: StringName, capacity: float) -> void:
	if not _values.has(bar_id):
		push_warning("Hud.set_bar_capacity: unknown bar id '%s'." % bar_id)
		return
	if is_nan(capacity):
		return
	_capacities[bar_id] = clampf(capacity, 0.0, 1.0)
	if is_node_ready():
		_rows[bar_id].set_capacity(_capacities[bar_id])


## Capacity shown for [param bar_id] (1.0 = no limit).
func get_bar_capacity(bar_id: StringName) -> float:
	return _capacities.get(bar_id, 1.0)


## True while [param bar_id] shows a debuff.
func is_bar_debuffed(bar_id: StringName) -> bool:
	return _debuffs.get(bar_id, 0.0) > 0.0


## True at full stress (style.stress_tint_threshold): red cast and red bar.
func is_stress_tint_active() -> bool:
	return _values[STRESS_ID] >= style.stress_tint_threshold


## Current strength (0-1) of the red glow around the screen edges. It grows with
## stress from style.stress_edge_start and is 1 at the full tint.
func get_stress_edge_strength() -> float:
	return _stress_edge


## Beats per second of the full-screen red edge pulse right now; 0 at rest or with
## reduce_motion. Never above 2 (A12-012).
func get_stress_edge_pulse_hz() -> float:
	return _stress_pulse_hz


## Current strength (0-1) of the dark blue sleep effect.
func get_sleep_effect_strength() -> float:
	return _sleep_strength


## Current strength (0-1) of the extreme sleep extra (slower, heavier eyelids and a
## darker vignette), from style.sleep_extreme_start ("psicosis ficticia", #179).
func get_sleep_extreme_strength() -> float:
	return _sleep_extreme


## R1, from WellbeingCycle psychosis_started / psychosis_ended (state modifiers §5):
## while psychosis is on the eyelids lift and stay open, so the hallucinations at the
## edge of the view are seen. The blue tint, the vignette and the doze timer stay.
## The HUD never infers psychosis from the bars, because the domain owns the trigger.
func set_psychosis_active(active: bool) -> void:
	_psychosis = active


func is_psychosis_active() -> bool:
	return _psychosis


## Reduce visual effects (the accessibility option), applied to the HUD, the item wheel
## and the quick access. The default style is a shared resource, so the first change
## swaps in a private copy instead of editing the shared one.
func set_reduce_motion(reduced: bool) -> void:
	if style.reduce_motion == reduced:
		return
	if style.resource_path != "":
		var own: HudStyle = style.duplicate()
		own.reduce_motion = reduced
		style = own   # the setter applies it when the node is ready
		return
	style.reduce_motion = reduced
	if is_node_ready():
		_apply_style()


func is_reduce_motion() -> bool:
	return style.reduce_motion


## True while stress is at or above style.stress_zone_penalty_start, where the
## vibecoding zone shrinks (#179). The stress bar draws a tick there, faint below it and
## lit from it, and the tick flashes each time stress climbs past a zone step.
func is_stress_zone_marked() -> bool:
	return get_bar_value(STRESS_ID) >= style.stress_zone_penalty_start - 0.0001


## Current strength (0-1) of the brief dopamine flash at 100 % (#179).
func get_dopamine_full_flash() -> float:
	return _dopamine_flash


## How many times dopamine reached 100 % (once per reach; with reduce_motion it counts
## but does not flash).
func get_dopamine_full_count() -> int:
	return _dopamine_flashes


## How many times the rumination sparkles have appeared (once per reach of 100 %, when
## the bar shows it).
func get_sparkle_burst_count() -> int:
	return _sparkle_bursts


## Scales the HUD for the interface size option (the option lives in the menus). Each
## group grows or shrinks from its own corner: bars and hour top left, balance top
## right, notice top center, quick access bottom center. The value is clamped to
## style.ui_scale_min - style.ui_scale_max; NaN is ignored with a warning.
func set_ui_scale(ui_scale: float) -> void:
	if is_nan(ui_scale):
		push_warning("Hud.set_ui_scale: NaN ignored.")
		return
	_ui_scale = clampf(ui_scale, style.ui_scale_min, style.ui_scale_max)
	if is_node_ready():
		_apply_ui_scale()


func get_ui_scale() -> float:
	return _ui_scale


## Shows the reticle only while the world view owns the mouse and the interaction
## raycast. Outside [code]View.WORLD[/code] (phone, computer, shop, waste station or any
## menu) it is hidden and reset to neutral, so no stale prompt comes back.
func set_reticle_view_active(active: bool) -> void:
	_reticle_view_active = active
	if not active:
		_reticle_focus_text = ""
	_apply_reticle_state()


## Expands the ring for the focused [WorldInteractable].
## The session displays the interaction text below the ring.
func set_reticle_focus(prompt_text: String) -> void:
	_reticle_focus_text = prompt_text if _reticle_view_active else ""
	_apply_reticle_state()


## Returns the reticle to its neutral dot and ring (no focused object).
func clear_reticle_focus() -> void:
	_reticle_focus_text = ""
	_apply_reticle_state()


## True while the reticle is allowed to show (only [code]View.WORLD[/code]).
func is_reticle_visible() -> bool:
	return _reticle_view_active


## Last focus text received while the world view was active; empty while neutral or
## hidden.
func get_reticle_focus_text() -> String:
	return _reticle_focus_text


## The mounted reticle (game/presentation/hud/reticle.tscn), or null before ready.
func get_reticle() -> Control:
	return _reticle


func _apply_reticle_state() -> void:
	if not is_instance_valid(_reticle):
		return
	_reticle.visible = _reticle_view_active
	if _reticle_view_active and not _reticle_focus_text.is_empty():
		_reticle.show_focused(_reticle_focus_text)
	else:
		_reticle.show_neutral()


## Shows the balance in lucas. A negative balance always carries a minus sign.
func set_balance(balance: int) -> void:
	_balance().show_balance(balance)


## Last balance received; 0 before the first one.
func get_balance() -> int:
	return _balance().get_balance()


## Stores the day number. It is not shown (decision of 1/12: the day lives on the
## phone), but the method stays so GameClock.day_changed can keep connecting here.
## Days below 1 are ignored with a warning.
func set_day(day: int) -> void:
	if day < FIRST_DAY:
		push_warning("Hud.set_day: day %d ignored." % day)
		return
	_status().show_day(day)


## Last day received; 0 before the first one.
func get_day() -> int:
	return _status().get_day()


## Shows the wall-clock time in the clock pill below the bars (UX-D3). The 04:00 notice
## uses it too. When the clock crosses style.day_end_cue_hour (03:00) on its way to the
## lock, a one-time notice says the time limit is near. [param minute] is optional, so
## GameClock.hour_changed can connect here directly. Times outside 00:00-23:59 are
## ignored with a warning.
func set_time(hour: int, minute: int = 0) -> void:
	if hour < 0 or hour > LAST_HOUR or minute < 0 or minute > LAST_MINUTE:
		push_warning("Hud.set_time: time %d:%d ignored." % [hour, minute])
		return
	_status().show_time(hour, minute)
	_notice().show_time(_status().get_time_text())
	_cue_day_end(hour * 60 + minute)


## The first time shown (a load) is never a crossing, and neither is a jump to the next
## morning or a jump of more than an hour (a load into the same HUD), so the cue plays
## once per night and never on a replay. The clock ticks at most an hour at a time.
func _cue_day_end(minutes: int) -> void:
	var cue_at: int = style.day_end_cue_hour * 60
	var previous: int = _clock_minutes
	_clock_minutes = minutes
	if previous < 0 or previous >= cue_at or minutes < cue_at or minutes >= cue_at + 60 or minutes - previous > 60:
		return
	_event_notice().show_notice(DAY_END_CUE_KIND, style.day_end_cue_title, style.day_end_cue_body.format({"key": LockNotice.interact_key_text()}),
		"", false, style.event_notice_seconds, 0.0 if style.reduce_motion else style.lock_notice_fade, style.event_notice_queue_max, true)
	_queue_layout()


## Shows or hides the notice of the 04:00 limit. The HUD never infers it from the hour.
func set_day_locked(locked: bool) -> void:
	_notice().set_locked(locked)
	if is_node_ready():
		_queue_layout()   # the event notice moves below the 04:00 notice (#189)


## How many times the notices were laid out since the HUD was created (tests).
func get_notice_placement_count() -> int:
	return _notice_placements


func is_lock_notice_visible() -> bool:
	return _notice().is_locked()


## Text of the 04:00 notice as shown (tests).
func get_lock_notice_text() -> String:
	return _notice().get_text()


## Quick access slot ids in order: the keys 1 to 5.
func get_quick_slot_ids() -> Array[StringName]:
	return _quick().get_slot_ids()


func configure_quick_slot(slot_id: StringName, title: String, show_count: bool = false,
		stand_flat: bool = false) -> void:
	var slot := _quick().get_slot(slot_id)
	if slot != null:
		slot.configure_item(title, show_count, stand_flat)


## Shows how many units of a consumable are left. Slots that are not consumables keep the
## value but do not show it. Negative counts are shown as 0; unknown ids are ignored.
func set_quick_slot_count(slot_id: StringName, count: int) -> void:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	if slot == null:
		push_warning("Hud.set_quick_slot_count: unknown slot id '%s'." % slot_id)
		return
	slot.set_count(count)


## Last count received for [param slot_id]; 0 for unknown ids.
func get_quick_slot_count(slot_id: StringName) -> int:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	return slot.get_count() if slot != null else 0


## Shows [param model] spinning slowly in the slot. It takes a [Mesh] or a [PackedScene]
## whose root is a [Node3D] (R3 provides the models); null leaves the slot empty (no 2D
## fallback). Only slots with a model render a (small) SubViewport.
## Unknown ids and other resources are ignored with a warning.
func set_slot_preview(slot_id: StringName, model: Resource) -> void:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	if slot == null:
		push_warning("Hud.set_slot_preview: unknown slot id '%s'." % slot_id)
		return
	if model != null and not QuickAccess.QuickSlot.is_valid_model(model):
		push_warning("Hud.set_slot_preview: '%s' is not a Mesh or a 3D scene." % model)
		return
	slot.set_preview(model)


## Tints the glass figure of [param slot_id] with [param color] (the item's colour). By
## default the tint comes from the model's main material, or stays neutral when empty; a
## transparent colour goes back to that. Unknown ids are ignored with a warning.
func set_quick_slot_color(slot_id: StringName, color: Color) -> void:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	if slot == null:
		push_warning("Hud.set_quick_slot_color: unknown slot id '%s'." % slot_id)
		return
	slot.set_tint(color)


## Tint of the figure of [param slot_id] right now; transparent for unknown ids.
func get_quick_slot_color(slot_id: StringName) -> Color:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	return slot.get_tint() if slot != null else Color(0, 0, 0, 0)


## The vibecoding timing bar is on screen (computer open): the overlays keep its band
## readable. Elsewhere they do not (the sleep eyelids close to the middle).
func set_timing_band_active(active: bool) -> void:
	_band_active = active
	for overlay: ColorRect in [_stress_tint, _sleep_tint, _dopamine_aura]:
		if overlay != null:
			(overlay.material as ShaderMaterial).set_shader_parameter(&"band_active", 1.0 if active else 0.0)


## Doze progress at extreme sleep, 0-1 (tests).
func get_doze_progress() -> float:
	return _doze


## Opens the item wheel (user, 7/12): a ring with every variant
## the player owns. [param options]: dictionaries with id, label and model (Mesh or
## PackedScene, or null). [param current] starts selected. Display only: the composer
## feeds [method point_item_wheel] and reads [method close_item_wheel].
func open_item_wheel(options: Array, current: StringName) -> void:
	_item_wheel.reduce_motion = style.reduce_motion
	_item_wheel.open(options, current)


## Points the wheel from its centre: [param direction] with length 0-1.
func point_item_wheel(direction: Vector2) -> void:
	_item_wheel.point(direction)


## Closes the wheel and returns the id pointed at (&"" if it was closed).
func close_item_wheel() -> StringName:
	return _item_wheel.close() if _item_wheel.is_open() else &""


func is_item_wheel_open() -> bool:
	return _item_wheel != null and _item_wheel.is_open()


func get_item_wheel_hovered() -> StringName:
	return _item_wheel.get_hovered_id() if is_item_wheel_open() else &""


## Model spinning in [param slot_id], or null (empty slot, or unknown id).
func get_slot_preview(slot_id: StringName) -> Resource:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	return slot.get_preview_model() if slot != null else null


func has_slot_preview(slot_id: StringName) -> bool:
	var slot: QuickAccess.QuickSlot = _quick().get_slot(slot_id)
	return slot != null and slot.has_preview()


## Marks [param slot_id] as selected; an empty id marks none. Unknown ids are ignored.
func set_selected_quick_slot(slot_id: StringName) -> void:
	if slot_id != NO_SLOT and _quick().get_slot(slot_id) == null:
		push_warning("Hud.set_selected_quick_slot: unknown slot id '%s'." % slot_id)
		return
	_quick().select(slot_id)


## Slot shown as selected, or an empty id.
func get_selected_quick_slot() -> StringName:
	return _quick().get_selected()


## Shows or hides the quick access. While hidden it also ignores the wheel and the keys.
## Hide it while El Aserrador uses the bottom strip of the screen.
func set_quick_access_visible(shown: bool) -> void:
	_quick_access_shown = shown
	_quick().visible = shown and _panels_shown


func is_quick_access_visible() -> bool:
	return _quick().visible


## Shows or hides the HUD panels (bars and hour, balance, quick access) while the
## full-screen well-being effects keep showing. R1 hides the panels around the held
## physical phone, where a tired protagonist still has to see tired.
func set_panels_visible(shown: bool) -> void:
	_panels_shown = shown
	$Margin.visible = shown
	$BalancePill.visible = shown
	_quick().visible = shown and _quick_access_shown


## Lets the wheel and the keys 1-4 reach the quick access. Turn it off while the phone or
## another screen owns the input (CTL-009, CTL-011); the slots stay visible.
func set_quick_access_input_enabled(enabled: bool) -> void:
	_quick().set_input_enabled(enabled)


## An unexpected event started (CON-026; R2 emits `event_started(event_id)`, #164). The
## HUD shows a notice at the top center for style.event_notice_seconds and a chip under
## the clock until [method show_event_ended]. [param event_id]: `&"ai_outage"`,
## `&"employee_absence"`, `&"requirements_change"`, `&"connectivity"`; another id is
## shown as "Suceso inesperado" with a warning. [param detail] is the domain's own line
## (who is absent, until when). A repeated start only refreshes the detail. Notices that
## arrive while another one is on screen wait and show one after another, in arrival order.
func show_event_started(event_id: StringName, detail: String = "") -> void:
	var title: String = _track_event(event_id, detail, "show_event_started")
	_event_notice().show_notice(event_id, title, style.event_bodies.get(event_id, ""), detail, false,
		style.event_notice_seconds, 0.0 if style.reduce_motion else style.lock_notice_fade, style.event_notice_queue_max)
	_queue_layout()


## Puts an event that was already going on back under the clock without any notice (a
## loaded game or a remounted view replays the events that are running, A12-010). Same
## rules as [method show_event_started] otherwise.
func restore_event(event_id: StringName, detail: String = "") -> void:
	_track_event(event_id, detail, "restore_event")


func _track_event(event_id: StringName, detail: String, caller: String) -> String:
	if not EVENT_IDS.has(event_id):
		push_warning("Hud.%s: unknown event '%s'; shown as a generic event." % [caller, event_id])
	var title: String = _event_title(event_id)
	var found: bool = false
	for event in _events:
		if event["id"] == event_id:
			event["detail"] = detail
			found = true
	if not found:
		_events.append({"id": event_id, "title": title, "detail": detail})
	_event_chips().show_events(_events)
	return title


## The event ended (R2 emits `event_ended(event_id)`): the chip goes away and a short
## notice says so. An event that is not going on is ignored with a warning.
func show_event_ended(event_id: StringName) -> void:
	var index: int = -1
	for i in _events.size():
		if _events[i]["id"] == event_id:
			index = i
	if index < 0:
		push_warning("Hud.show_event_ended: event '%s' is not going on." % event_id)
		return
	var title: String = _events[index]["title"]
	_events.remove_at(index)
	_event_chips().show_events(_events)
	_event_notice().show_notice(event_id, style.event_end_title.format({"title": title}), style.event_end_body, "", true,
		style.event_end_seconds, 0.0 if style.reduce_motion else style.lock_notice_fade, style.event_notice_queue_max)
	_queue_layout()


## Ids of the events going on, in start order.
func get_active_events() -> Array[StringName]:
	var ids: Array[StringName] = []
	for event in _events:
		ids.append(event["id"])
	return ids


## Texts of the chips under the clock (tests).
func get_event_chip_texts() -> PackedStringArray:
	return _event_chips().get_texts()


func is_event_notice_visible() -> bool:
	return _event_notice().visible


## Text of the event notice as shown (tests).
func get_event_notice_text() -> String:
	return _event_notice().get_text()


## Opens (or refreshes) the panel of a hired employee when the player presses E on them
## (EMP-007). Three tabs: Estado, Asignar tarea, Despedir. [param state] (everything
## optional; what is missing shows "—"): `name`, `role`, `level`, `status` (ids of the
## phone's team view), `salary` (lucas), `station_label`, `project_id` (`&""` = none),
## `project_label`, `projects` (Array of {id, label}: the active projects it can take),
## `bars` ({dopamine, sleep, stress, rumination}: 0.0-1.0 as in [method set_bar_value],
## WEL-001), `experience` (worked hours, EMP-011) and `quality_effect` (int, the change of the
## project's quality after its last workday, EMP-012). A new call is the domain's answer
## to a pending assign or fire request.
func show_employee_panel(employee_id: StringName, state: Dictionary) -> void:
	_employee_panel().open(employee_id, state)


## Hides the employee panel without a signal (the employee left, or R1 changes screen).
func close_employee_panel() -> void:
	_employee_panel().close_panel()


func is_employee_panel_open() -> bool:
	return _employee_panel().visible


## Employee shown in the panel, `&""` while closed.
func get_employee_panel_id() -> StringName:
	return _employee_panel().get_employee_id()


## Current strength (0-1) of the dopamine "mystical lucidity" screen effect.
func get_dopamine_effect_strength() -> float:
	return _dopamine_strength


## Laps travelled so far by the dopamine border waves.
func get_dopamine_wave_phase() -> float:
	return _wave_phase


# Plain lookups instead of @onready, so values sent before _ready() are kept.
func _margin() -> Control:
	return $Margin as Control


func _status() -> StatusRow:
	return $Margin/Rows/Status as StatusRow


func _balance() -> BalancePill:
	return $BalancePill as BalancePill


func _notice() -> LockNotice:
	return $LockNotice as LockNotice


func _quick() -> QuickAccess:
	return $QuickAccess as QuickAccess


func _event_notice() -> EventNotice:
	return $EventNotice as EventNotice


func _event_chips() -> EventChips:
	return $Margin/Rows/EventChips as EventChips


func _employee_panel() -> EmployeePanel:
	return $EmployeePanel as EmployeePanel


## The bars and the clock, without the event chips under them: the notices at the top
## center only have to dodge what reaches their height.
func _bars_rect() -> Rect2:
	var rect: Rect2 = ($Margin/Rows/DopamineRow as Control).get_global_rect()
	for node: Control in [$Margin/Rows/SleepRow, $Margin/Rows/StressRow, $Margin/Rows/RuminationRow, $Margin/Rows/Status]:
		rect = rect.merge(node.get_global_rect())
	return rect


func get_bar_tour_rect(bar_id: StringName) -> Rect2:
	var row := _rows.get(bar_id) as Control
	return row.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, row.size) if row != null else Rect2()


func _event_title(event_id: StringName) -> String:
	return style.event_titles.get(event_id, style.event_unknown_title)


## Resizes of the groups and notice changes all end here. Placing the notices writes
## offsets, which resizes them and used to re-enter the placement on every group (A12-016).
## The placement now runs once per frame: at the end of this frame when none ran yet, and
## otherwise at the start of the next one, so late resizes still settle.
func _queue_layout() -> void:
	if _layout_queued or not is_node_ready():
		return
	_layout_queued = true
	if _layout_frame == Engine.get_process_frames():
		get_tree().process_frame.connect(_run_queued_layout, CONNECT_ONE_SHOT)
	else:
		_run_queued_layout.call_deferred()


func _run_queued_layout() -> void:
	_layout_queued = false
	_apply_ui_scale()


func _apply_ui_scale() -> void:
	_layout_frame = Engine.get_process_frames()
	var scale_vector := Vector2.ONE * _ui_scale
	var margin: Control = _margin()
	margin.pivot_offset = Vector2.ZERO
	margin.scale = scale_vector
	var balance: Control = _balance()
	balance.pivot_offset = Vector2(balance.size.x, 0.0)
	balance.scale = scale_vector
	var notice: Control = _notice()
	notice.pivot_offset = Vector2(notice.size.x * 0.5, 0.0)
	notice.scale = scale_vector
	var quick: Control = _quick()
	quick.pivot_offset = Vector2(quick.size.x * 0.5, quick.size.y)
	quick.scale = scale_vector
	quick.set_ui_scale(_ui_scale)
	var event_notice: Control = _event_notice()
	event_notice.pivot_offset = Vector2(event_notice.size.x * 0.5, 0.0)
	event_notice.scale = scale_vector
	var panel: Control = _employee_panel()
	panel.pivot_offset = Vector2(panel.size.x, 0.0)
	panel.scale = scale_vector
	_place_notice()


## The notice sits at the top center; when a large scale makes it touch the bars or the
## balance, it moves down below them.
func _place_notice() -> void:
	_notice_placements += 1
	var notice: Control = _notice()
	var top: float = NOTICE_TOP
	_set_notice_top(top)
	for blocker: Rect2 in [_bars_rect(), _balance().get_global_rect()]:
		var rect: Rect2 = notice.get_global_rect()
		if rect.intersects(blocker):
			top += blocker.end.y + NOTICE_GAP * _ui_scale - rect.position.y
			_set_notice_top(top)
	_place_event_notice()


## The event notice sits at the top center too, below the 04:00 notice when that one is
## shown. When a large scale makes it touch the bars or the event chips, it slides to
## their right (it stays at the top); then it moves down below the balance if it touches
## it. It may cover the open employee panel for its few seconds, never the bars, the
## chips, the balance or the quick access.
func _place_event_notice() -> void:
	# Moving the notice sideways resizes it for a moment, and a resize places it again.
	if _placing_event_notice:
		return
	_placing_event_notice = true
	var event_notice: Control = _event_notice()
	var top: float = NOTICE_TOP
	if _notice().visible:
		top = _notice().get_global_rect().end.y + NOTICE_GAP * _ui_scale - get_global_rect().position.y
	event_notice.offset_left = -EVENT_NOTICE_HALF_WIDTH
	event_notice.offset_right = EVENT_NOTICE_HALF_WIDTH
	event_notice.offset_top = top
	event_notice.offset_bottom = top + NOTICE_BASE_HEIGHT
	var column: Rect2 = _bars_rect()
	if _event_chips().visible:
		column = column.merge(_event_chips().get_global_rect())
	var rect: Rect2 = event_notice.get_global_rect()
	if rect.intersects(column):
		var limit: float = get_global_rect().end.x - NOTICE_TOP * _ui_scale - rect.end.x
		var shift: float = minf(column.end.x + NOTICE_GAP * _ui_scale - rect.position.x, limit)
		event_notice.offset_left += shift
		event_notice.offset_right += shift
	for blocker: Rect2 in [column, _balance().get_global_rect()]:
		rect = event_notice.get_global_rect()
		if rect.intersects(blocker):
			top += blocker.end.y + NOTICE_GAP * _ui_scale - rect.position.y
			event_notice.offset_top = top
			event_notice.offset_bottom = top + NOTICE_BASE_HEIGHT
	_placing_event_notice = false


## Only offsets are written: position or size would freeze the huge height that the
## wrapped labels ask for before their first layout.
func _set_notice_top(top: float) -> void:
	var notice: Control = _notice()
	notice.offset_top = top
	notice.offset_bottom = top + NOTICE_BASE_HEIGHT


func _refresh_level(bar_id: StringName) -> void:
	var value: float = _values[bar_id]
	if bar_id in DANGER_IDS:
		_rows[bar_id].set_alert(value >= style.danger_alert_start)
		if bar_id == STRESS_ID:
			_refresh_stress_tint()
	elif bar_id == RUMINATION_ID:
		if value < RUMINATION_FULL:
			_sparkle_armed = true  # Re-arm only after the bar drops below 100 %.
		_rows[bar_id].set_full_effect(value >= RUMINATION_FULL)
	elif bar_id == DOPAMINE_ID:
		_refresh_dopamine_full(value)


## One brief flash each time dopamine reaches 100 %; it re-arms only after the value
## drops below 100 %, like the rumination sparkles. A reach within
## DOPAMINE_FLASH_MIN_INTERVAL of the last flash (or while it still plays) is ignored, so
## a value hovering at 99-100 % never flashes the screen more than twice a second (T-324).
func _refresh_dopamine_full(value: float) -> void:
	if value < DOPAMINE_FULL:
		_dopamine_armed = true
		return
	if not _dopamine_armed or _dopamine_cooldown_left > 0.0:
		return
	_dopamine_armed = false
	_dopamine_flashes += 1
	_dopamine_cooldown_left = maxf(style.dopamine_full_flash_seconds, DOPAMINE_FLASH_MIN_INTERVAL)
	if not style.reduce_motion:
		_dopamine_flash_left = maxf(style.dopamine_full_flash_seconds, 0.01)


## The sparkles follow the rumination row: they burst when the bar shows 100 % and leave
## the screen at once when it drops (comment of 2/12: no effect below 100 %). While it
## stays full they live their lifetime once, like the shine of the bar (user, 2/12).
func _on_rumination_full_shown(on: bool) -> void:
	if not on:
		_sparkles.emitting = false
		_sparkles.visible = false
		return
	if not _sparkle_armed:
		return
	_sparkle_armed = false
	_sparkle_bursts += 1
	if style.reduce_motion:
		return  # Decorative motion only; the bar itself still shows 100 %.
	_sparkles.visible = true
	_sparkles.restart()
	_sparkles.emitting = true


## Gradient with hard steps so each sparkle picks one of the given colors.
func _make_sparkle_palette(colors: Array[Color]) -> Gradient:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var list: Array[Color] = colors if not colors.is_empty() else [Color.WHITE]
	var offsets := PackedFloat32Array()
	for i in list.size():
		offsets.append(float(i) / list.size())
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(list)
	return gradient


func _place_sparkles() -> void:
	# Ethereal sparkles appear all over the screen and drift down gently.
	_sparkles.position = size * 0.5
	_sparkles.emission_rect_extents = size * 0.5


## Soft four-pointed sparkle with a glow halo (white; tinted per particle).
func _make_sparkle_texture() -> Texture2D:
	var size_px: int = 32
	var image := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := Vector2(size_px, size_px) * 0.5
	for y in size_px:
		for x in size_px:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var r: float = p.length()
			var halo: float = exp(-r * r / 40.0) * 0.55
			var core: float = exp(-r * r / 3.0)
			# Long thin rays on the axes, shorter ones on the diagonals.
			var ray_a: float = exp(-absf(p.x) * 1.4) * exp(-absf(p.y) / 9.0) + exp(-absf(p.y) * 1.4) * exp(-absf(p.x) / 9.0)
			var d := p.rotated(PI * 0.25)
			var ray_b: float = (exp(-absf(d.x) * 1.8) * exp(-absf(d.y) / 4.5) + exp(-absf(d.y) * 1.8) * exp(-absf(d.x) / 4.5)) * 0.45
			var alpha: float = clampf(halo + core + ray_a * 0.9 + ray_b, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	return ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	_process_stress(delta)
	_process_sleep(delta)
	_process_dopamine(delta)


## As before 1/12: a red glow creeps in from the edges from style.stress_edge_start,
## throbbing faster as stress grows, and the whole view turns red at full stress.
func _process_stress(delta: float) -> void:
	var value: float = _values[STRESS_ID]
	var target: float = 1.0 if is_stress_tint_active() else _ramp(value, style.stress_edge_start)
	_stress_edge = move_toward(_stress_edge, target, delta * style.stress_edge_fade_speed)
	var pulse: float = 0.0
	if not style.reduce_motion and _stress_edge > 0.0:
		# The whole screen flashes with this: capped, unlike the bar's own beat.
		_stress_pulse_hz = minf(lerpf(style.stress_pulse_min_hz, style.stress_pulse_max_hz, _stress_edge), minf(style.stress_edge_pulse_max_hz, MAX_EDGE_PULSE_HZ))
		_stress_phase = fmod(_stress_phase + delta * _stress_pulse_hz, 1.0)
		pulse = pow(0.5 + 0.5 * sin(_stress_phase * TAU), 2.0)
	else:
		_stress_pulse_hz = 0.0
	var material := _stress_tint.material as ShaderMaterial
	ShaderParams.set_if_changed(material, &"edge_strength", _stress_edge)
	ShaderParams.set_if_changed(material, &"pulse", pulse)
	_stress_tint.visible = _stress_edge > 0.001 or is_stress_tint_active()


## As before 1/12: from style.sleep_effect_start the screen goes dark blue and the
## eyelids droop slowly, more as sleep grows. From style.sleep_extreme_start (#179) the
## eyelids droop slower and stay heavier and the vignette gets darker.
func _process_sleep(delta: float) -> void:
	var value: float = _values[SLEEP_ID]
	var target: float = _ramp(value, style.sleep_effect_start)
	_sleep_strength = move_toward(_sleep_strength, target, delta * style.sleep_fade_speed)
	var extreme_target: float = 1.0 if value >= style.sleep_extreme_start else 0.0
	_sleep_extreme = move_toward(_sleep_extreme, extreme_target, delta * style.sleep_fade_speed)
	var eyelid: float = 0.0
	if not style.reduce_motion and _sleep_strength > 0.0:
		_blink_phase += delta / (style.sleep_blink_period * (1.0 + style.sleep_extreme_slowdown * _sleep_extreme))
		# The swing shrinks at extreme sleep, so the lids hang lower on average.
		var swing: float = 0.45 * (1.0 - 0.5 * _sleep_extreme)
		var droop: float = 1.0 - swing + swing * sin(_blink_phase * TAU)
		eyelid = style.sleep_eyelid_max * _sleep_strength * _sleep_strength * droop
	# Dozing off: at extreme sleep the lids close a bit more every second until they reach
	# style.sleep_doze_eyelid after style.sleep_doze_seconds. It is only visual: the game
	# has no forced-sleep rule (BUG-D6), so the lids stop short of blocking the view.
	if value >= style.sleep_extreme_start:
		_doze = minf(_doze + delta / maxf(style.sleep_doze_seconds, 0.01), 1.0)
	else:
		_doze = move_toward(_doze, 0.0, delta * 0.5)
	if not style.reduce_motion:
		eyelid = maxf(eyelid, minf(style.sleep_doze_eyelid, SLEEP_DOZE_EYELID_CAP) * smoothstep(0.0, 1.0, _doze))
	_psychosis_lift = move_toward(_psychosis_lift, 1.0 if _psychosis else 0.0, delta * style.sleep_fade_speed)
	eyelid *= 1.0 - _psychosis_lift
	var material := _sleep_tint.material as ShaderMaterial
	ShaderParams.set_if_changed(material, &"strength", _sleep_strength)
	ShaderParams.set_if_changed(material, &"eyelid", eyelid)
	ShaderParams.set_if_changed(material, &"edge_alpha", style.sleep_tint_edge_alpha + style.sleep_extreme_edge_boost * _sleep_extreme)
	_sleep_tint.visible = _sleep_strength > 0.001


## The zone shrinks at 70 % and again at 90 % (state modifiers): the stress bar flashes
## its tick when the value climbs to a higher step. Falling back re-arms it silently.
func _refresh_stress_zone_mark() -> void:
	var step: int = _stress_zone_step_of(_values[STRESS_ID])
	if _stress_zone_seeded and step > _stress_zone_step:
		_rows[STRESS_ID].flash_marker()
	_stress_zone_step = step
	_stress_zone_seeded = true


func _stress_zone_step_of(value: float) -> int:
	if value >= STRESS_ZONE_SECOND_STEP - 0.0001:
		return 2
	return 1 if value >= style.stress_zone_penalty_start - 0.0001 else 0


func _refresh_stress_tint() -> void:
	var active: bool = is_stress_tint_active()
	(_stress_tint.material as ShaderMaterial).set_shader_parameter(&"full", 1.0 if active else 0.0)
	_stress_tint.visible = active or _stress_edge > 0.001
	_rows[STRESS_ID].set_critical(active)


## 0 at or below [param start], rising smoothly to 1 at a full bar.
func _ramp(value: float, start: float) -> float:
	if value <= start:
		return 0.0
	return smoothstep(start, 1.0, value) if start < 1.0 else 1.0


func _process_dopamine(delta: float) -> void:
	var target: float = _ramp(_values[DOPAMINE_ID], style.dopamine_screen_start)
	_dopamine_strength = move_toward(_dopamine_strength, target, delta * style.dopamine_fade_speed)
	# Flash at 100 %: rises and falls once over dopamine_full_flash_seconds.
	if style.reduce_motion:
		_dopamine_flash_left = 0.0
	_dopamine_flash_left = maxf(_dopamine_flash_left - delta, 0.0)
	_dopamine_cooldown_left = maxf(_dopamine_cooldown_left - delta, 0.0)
	var flash_t: float = 1.0 - _dopamine_flash_left / maxf(style.dopamine_full_flash_seconds, 0.01)
	_dopamine_flash = sin(PI * flash_t) if _dopamine_flash_left > 0.0 else 0.0
	_dopamine_aura.visible = _dopamine_strength > 0.001
	if not _dopamine_aura.visible:
		return
	var still: bool = style.reduce_motion
	var breath: float = 0.5
	if not still:
		_dopamine_time += delta
		_breath_phase += delta / style.dopamine_breath_period
		breath = lerpf(0.5 + 0.5 * sin(_breath_phase * TAU), 1.0, _dopamine_flash)
		_wave_phase += delta * lerpf(style.dopamine_wave_speed_min, style.dopamine_wave_speed_max, _dopamine_strength)
	var material := _dopamine_aura.material as ShaderMaterial
	ShaderParams.set_if_changed(material, &"strength", _dopamine_strength)
	ShaderParams.set_if_changed(material, &"anim_time", _dopamine_time)
	ShaderParams.set_if_changed(material, &"breath", breath)
	ShaderParams.set_if_changed(material, &"wave_phase", _wave_phase)
	# reduce_motion is read every frame, so the options menu can toggle it live.
	ShaderParams.set_if_changed(material, &"aura_speed", 0.0 if still else style.dopamine_aura_speed)
	var boost: float = 1.0 + style.dopamine_full_flash_boost * _dopamine_flash
	ShaderParams.set_if_changed(material, &"edge_alpha", minf(style.dopamine_aura_alpha * boost, 1.0))
	ShaderParams.set_if_changed(material, &"wave_glow", 0.0 if still else style.dopamine_wave_glow * boost)


func _apply_style() -> void:
	var stress_material := _stress_tint.material as ShaderMaterial
	stress_material.set_shader_parameter(&"tint_color", style.stress_tint_color)
	stress_material.set_shader_parameter(&"base_alpha", style.stress_tint_base_alpha)
	stress_material.set_shader_parameter(&"edge_alpha", style.stress_tint_edge_alpha)
	var sleep_material := _sleep_tint.material as ShaderMaterial
	sleep_material.set_shader_parameter(&"tint_color", style.sleep_tint_color)
	sleep_material.set_shader_parameter(&"base_alpha", style.sleep_tint_base_alpha)
	sleep_material.set_shader_parameter(&"edge_alpha", style.sleep_tint_edge_alpha)
	var dopamine_material := _dopamine_aura.material as ShaderMaterial
	dopamine_material.set_shader_parameter(&"aura_gradient", style.make_iridescent_texture())
	dopamine_material.set_shader_parameter(&"edge_alpha", style.dopamine_aura_alpha)
	dopamine_material.set_shader_parameter(&"wave_count", style.dopamine_wave_count)
	dopamine_material.set_shader_parameter(&"wave_width", style.dopamine_wave_width)
	dopamine_material.set_shader_parameter(&"wave_softness", style.dopamine_wave_softness)
	for overlay: ColorRect in [_stress_tint, _sleep_tint, _dopamine_aura]:
		var overlay_material := overlay.material as ShaderMaterial
		overlay_material.set_shader_parameter(&"band_top", style.timing_band_top)
		overlay_material.set_shader_parameter(&"band_bottom", style.timing_band_bottom)
		overlay_material.set_shader_parameter(&"band_max_alpha", style.timing_band_max_alpha)
		overlay_material.set_shader_parameter(&"band_active", 1.0 if _band_active else 0.0)
	_sparkles.amount = style.rumination_sparkle_amount
	_sparkles.lifetime = style.rumination_sparkle_lifetime
	_sparkles.self_modulate.a = style.rumination_sparkle_alpha
	_sparkles.scale_amount_min = style.rumination_sparkle_scale_min
	_sparkles.scale_amount_max = maxf(style.rumination_sparkle_scale_max, style.rumination_sparkle_scale_min)
	_sparkles.color_initial_ramp = _make_sparkle_palette(style.rumination_sparkle_colors)
	for bar_id in BAR_IDS:
		_rows[bar_id].apply_style(style)
	_rows[STRESS_ID].set_marker(style.stress_zone_penalty_start)
	for bar_id in DANGER_IDS:
		_refresh_level(bar_id)  # the alert level comes from the style
	_balance().apply_style(style)
	_notice().apply_style(style)
	_quick().apply_style(style)
	_employee_panel().apply_style(style)
