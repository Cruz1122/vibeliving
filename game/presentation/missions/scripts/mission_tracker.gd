class_name MissionTracker
extends CanvasLayer
## Non-invasive objective list, top-right under the balance and moved left while
## the phone is open. It only paints the
## MissionData and progress it receives from MissionManager: no panel, no input,
## no pause. Keys come from the real InputMap through MissionTaskRow.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const TaskRow = preload("res://game/presentation/missions/scripts/mission_task_row.gd")

const RIGHT_MARGIN: float = 24.0
const LEFT_MARGIN: float = 24.0
const BALANCE_TOP: float = 24.0
const BALANCE_HEIGHT: float = 64.0
const TOP_GAP: float = 16.0
const MODEL_SIDE: float = 112.0
const TEXT_WIDTH: float = 430.0
const ROW_GAP: float = 12.0
const PHONE_OPEN_ALPHA: float = 0.82
const PHONE_FADE_OUT_SECONDS: float = 0.12
const PHONE_FADE_IN_SECONDS: float = 0.20
## Narrowest the tracker gets when docked beside a view (it then wraps its text).
const MIN_DOCKED_WIDTH: float = 160.0
## Below [constant MIN_DOCKED_WIDTH] the tracker collapses to its title and the current
## task; below this it hides, so it never overlaps the view it is docked beside.
const MIN_COMPACT_WIDTH: float = 96.0
const MIN_SCALE: float = 0.8
const MAX_SCALE: float = 1.25

var _manager: MissionManager = null
var _manager_connected := false
var _library: Dictionary = {}
var _mission: MissionData = null
var _rows: Dictionary[StringName, MissionTaskRow] = {}
var _done: Dictionary[StringName, bool] = {}
var _pending: MissionData = null
var _shown_model: StringName = &""
var _ui_scale := 1.0
var _reduce_motion := false
var _blocked := true
var _phone_open := false
var _glyph_provider: Callable = Callable()
var _free_width := 0.0
var _compact := false
var _transitioning := false
var _forced_size := Vector2.ZERO
var _fade_tween: Tween
var _placement_tween: Tween

@onready var _root: Control = $Root
@onready var _margin: MarginContainer = $Root/Margin
@onready var _row: HBoxContainer = $Root/Margin/Row
@onready var _model_box: MissionModelPreview = $Root/Margin/Row/ModelBox
@onready var _column: VBoxContainer = $Root/Margin/Row/Column
@onready var _title: Label = $Root/Margin/Row/Column/TitleRow/Title
@onready var _count: Label = $Root/Margin/Row/Column/TitleRow/Count
@onready var _tasks: VBoxContainer = $Root/Margin/Row/Column/Tasks


func _ready() -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.resized.connect(_layout)
	_apply_visibility()
	_apply_scale()
	_layout()
	if _manager != null:
		_connect_manager()


## Binds the view to the session manager. Safe before or after _ready.
func bind(manager: MissionManager) -> void:
	if _manager != null:
		_disconnect_manager()
	_manager = manager
	# A caller may bind during its own _ready, before this child is ready.
	if is_node_ready():
		_connect_manager()
	else:
		call_deferred(&"_connect_manager")


func set_model_library(library: Dictionary) -> void:
	_library = library.duplicate()
	_update_model()


func set_ui_scale(scale: float) -> void:
	_ui_scale = clampf(scale, MIN_SCALE, MAX_SCALE)
	if is_node_ready():
		_apply_scale()
		_layout()
		for row: MissionTaskRow in _rows.values():
			row.set_ui_scale(_ui_scale)


func set_reduce_motion(enabled: bool) -> void:
	_reduce_motion = enabled
	if is_node_ready():
		for row: MissionTaskRow in _rows.values():
			row.set_reduce_motion(enabled)


## Hides the whole tracker in views where objectives should not be visible.
func set_blocked(blocked: bool) -> void:
	_blocked = blocked
	_apply_visibility()


## Moves the tracker out of the phone's content area and fades the transition.
func set_phone_open(open: bool) -> void:
	set_overlay_open(open)


## Docks the tracker at the left edge, clear of a screen that opens over the world (the
## phone on the right, the inventory or the computer view in the middle), and fades the
## transition. The composition picks which views count. [param free_width] is the room
## in pixels between the screen edge and that view (0 = no limit): the tracker narrows to
## fit it and drops its 3D model so it never overlaps the view. When even the narrowest
## regular form does not fit it collapses to the title and the current task, and when
## that does not fit either it hides.
func set_overlay_open(open: bool, free_width: float = 0.0) -> void:
	var limit: float = free_width if open else 0.0
	if open == _phone_open and is_equal_approx(limit, _free_width):
		return
	var changed_width: bool = not is_equal_approx(limit, _free_width)
	_free_width = limit
	if changed_width and open == _phone_open:
		_update_model()
		_layout()
		return
	_phone_open = open
	_update_model()
	if not is_node_ready():
		return
	if _placement_tween != null and _placement_tween.is_valid():
		_placement_tween.kill()
	if _blocked or _mission == null:
		_root.modulate.a = 1.0
		_layout()
		return
	var target_alpha := PHONE_OPEN_ALPHA if open else 1.0
	if _reduce_motion:
		_root.modulate.a = target_alpha
		_layout()
		return
	_placement_tween = create_tween()
	_placement_tween.tween_property(_root, ^"modulate:a", 0.0, PHONE_FADE_OUT_SECONDS)
	_placement_tween.tween_callback(_layout)
	_placement_tween.tween_property(_root, ^"modulate:a", target_alpha, PHONE_FADE_IN_SECONDS)


func is_phone_open() -> bool:
	return _phone_open


## True while the tracker is docked at the left for an overlay view.
func is_overlay_open() -> bool:
	return _phone_open


func get_free_width() -> float:
	return _free_width


## True while the tracker shows only its title and the current task.
func is_compact() -> bool:
	return _compact


## True when the free strip is too narrow for even the compact form.
func is_hidden_for_lack_of_room() -> bool:
	return _phone_open and _free_width > 0.0 and _free_width < MIN_COMPACT_WIDTH * _ui_scale


## Where key caps get their text: [param provider] takes an action name and returns the
## glyph for the device in use ("" skips the action). Without one, the keyboard and
## mouse bindings of the InputMap are shown. Call [method refresh_glyphs] when the
## device changes.
func set_glyph_provider(provider: Callable) -> void:
	_glyph_provider = provider
	for row: MissionTaskRow in _rows.values():
		row.set_glyph_provider(provider)
	refresh_glyphs()


## Redraws the key caps of every row (the last input device changed).
func refresh_glyphs() -> void:
	for row: MissionTaskRow in _rows.values():
		row.rebuild_keys()


func is_blocked() -> bool:
	return _blocked


## Forces a size for layout tests; Vector2.ZERO uses the real viewport again.
func layout_for_size(viewport_size: Vector2) -> void:
	_forced_size = viewport_size
	if is_node_ready():
		_layout()


func get_title_text() -> String:
	return _title.text if is_node_ready() else ""


func get_count_text() -> String:
	return _count.text if is_node_ready() else ""


func get_task_row(task_id: StringName) -> MissionTaskRow:
	return _rows.get(task_id)


func get_task_rows() -> Array[MissionTaskRow]:
	var rows: Array[MissionTaskRow] = []
	for row: MissionTaskRow in _rows.values():
		rows.append(row)
	return rows


func get_model_preview() -> MissionModelPreview:
	return _model_box


func get_layout_rect() -> Rect2:
	if not is_node_ready():
		return Rect2()
	var viewport := _forced_size if _forced_size != Vector2.ZERO else _root.size
	return Rect2(
		Vector2(viewport.x + _margin.offset_left, _margin.offset_top),
		Vector2(_margin.offset_right - _margin.offset_left, _margin.offset_bottom - _margin.offset_top))


func _connect_manager() -> void:
	if _manager == null or _manager_connected:
		return
	if not is_node_ready():
		call_deferred(&"_connect_manager")
		return
	_manager_connected = true
	_manager.mission_started.connect(_on_mission_started)
	_manager.task_changed.connect(_on_task_changed)
	_manager.mission_finished.connect(_on_mission_finished)
	_manager.chain_finished.connect(_on_chain_finished)
	_manager.goal_changed.connect(_on_goal_changed)
	var current := _manager.get_current_mission()
	if current == null:
		current = _manager.get_long_term_goal()
	if current != null:
		_show_mission(current)


func _disconnect_manager() -> void:
	if _manager == null or not _manager_connected:
		return
	_manager_connected = false
	if _manager.mission_started.is_connected(_on_mission_started):
		_manager.mission_started.disconnect(_on_mission_started)
	if _manager.task_changed.is_connected(_on_task_changed):
		_manager.task_changed.disconnect(_on_task_changed)
	if _manager.mission_finished.is_connected(_on_mission_finished):
		_manager.mission_finished.disconnect(_on_mission_finished)
	if _manager.chain_finished.is_connected(_on_chain_finished):
		_manager.chain_finished.disconnect(_on_chain_finished)
	if _manager.goal_changed.is_connected(_on_goal_changed):
		_manager.goal_changed.disconnect(_on_goal_changed)


func _on_mission_started(mission: MissionData) -> void:
	if _transitioning:
		_pending = mission
		return
	_show_mission(mission)


func _on_task_changed(mission_id: StringName, task_id: StringName, current: float,
		target: float, completed: bool) -> void:
	if _mission == null or mission_id != _mission.id:
		return
	var row: MissionTaskRow = _rows.get(task_id)
	if row == null:
		return
	row.set_progress(current, target, completed)
	if completed:
		_done[task_id] = true
		_animate_row_out(row, task_id)
	_update_count()
	_refresh_active()
	_update_model()


func _on_mission_finished(mission_id: StringName) -> void:
	if _mission == null or mission_id != _mission.id:
		return
	_transitioning = true
	_fade_out_mission()


func _on_chain_finished() -> void:
	_transitioning = true
	_pending = null
	_fade_out_mission()


## The goal after the chain replaces the hidden tracker, or leaves with the
## ending. A day change rebuilds its row with the new day.
func _on_goal_changed(goal: MissionData) -> void:
	if goal != null:
		_on_mission_started(goal)
		return
	if _transitioning:
		_pending = null
	elif _is_goal():
		_transitioning = true
		_fade_out_mission()


func _is_goal() -> bool:
	return _mission != null and _mission.id == MissionManager.ENTERPRISE_GOAL_ID


func _show_mission(mission: MissionData) -> void:
	if mission == null or not is_node_ready():
		return
	_clear_rows()
	_mission = mission
	_done.clear()
	_title.text = mission.title
	_count.text = "0/%d" % mission.tasks.size()
	_shown_model = &""
	_apply_visibility()
	_model_box.modulate.a = 1.0
	_column.modulate.a = 1.0
	for task: MissionTaskData in mission.tasks:
		var row := TaskRow.new()
		row.name = "Task_" + String(task.id)
		row.set_glyph_provider(_glyph_provider)
		row.setup(task, _ui_scale)
		row.set_reduce_motion(_reduce_motion)
		row.set_compact(_compact)
		_tasks.add_child(row)
		_rows[task.id] = row
		var current := _manager.get_task_current(task.id) if _manager != null else 0.0
		row.set_progress(current, task.target, current >= task.target - 0.0001)
		if row.get_fill() >= 0.999:
			_done[task.id] = true
	_update_count()
	_refresh_active()
	_update_model()
	_layout()
	if not _reduce_motion:
		_column.modulate.a = 0.0
		_model_box.modulate.a = 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_column, ^"modulate:a", 1.0, 0.28)
		tween.tween_property(_model_box, ^"modulate:a", 1.0, 0.28)


func _fade_out_mission() -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	if _reduce_motion or not is_inside_tree():
		_finish_transition()
		return
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(_column, ^"modulate:a", 0.0, 0.28)
	_fade_tween.tween_property(_model_box, ^"modulate:a", 0.0, 0.28)
	_fade_tween.chain().tween_callback(_finish_transition)


func _finish_transition() -> void:
	_clear_rows()
	_mission = null
	_transitioning = false
	_apply_visibility()
	if _pending != null:
		var next := _pending
		_pending = null
		_show_mission(next)


func _animate_row_out(row: MissionTaskRow, task_id: StringName) -> void:
	if not is_instance_valid(row):
		return
	if _reduce_motion:
		_remove_row(task_id)
		return
	var tween := create_tween()
	tween.tween_interval(0.42)
	tween.tween_property(row, ^"modulate:a", 0.0, 0.24)
	tween.tween_callback(_remove_row.bind(task_id))


func _remove_row(task_id: StringName) -> void:
	var row: MissionTaskRow = _rows.get(task_id)
	_rows.erase(task_id)
	if is_instance_valid(row):
		row.queue_free()


func _refresh_active() -> void:
	if _mission == null:
		return
	_apply_compact_rows()
	var active_set := false
	for task: MissionTaskData in _mission.tasks:
		var row: MissionTaskRow = _rows.get(task.id)
		if row == null:
			continue
		if not _done.has(task.id) and not active_set:
			row.set_active(true)
			active_set = true
		else:
			row.set_active(false)


func _update_count() -> void:
	# The goal has no end the player may see, so it shows no task count.
	if _mission == null or _is_goal():
		_count.text = ""
		return
	var done := 0
	for task: MissionTaskData in _mission.tasks:
		if _done.has(task.id):
			done += 1
	_count.text = "%d/%d" % [done, _mission.tasks.size()]


func _update_model() -> void:
	if not is_node_ready():
		return
	if _mission == null:
		_model_box.visible = false
		return
	var model_id := _mission.model_id
	for task: MissionTaskData in _mission.tasks:
		if _done.has(task.id):
			continue
		if not task.model_id.is_empty():
			model_id = task.model_id
		break
	var entry: Variant = _library.get(model_id)
	var model: Resource = null
	if entry is Resource:
		model = entry
	elif entry is String and not (entry as String).is_empty():
		model = load(entry as String)
	var shown := model != null and not _is_limited()
	if _model_box.visible != shown:
		_model_box.visible = shown
		_layout()
	if model == null:
		return
	if model_id != _shown_model:
		_shown_model = model_id
		_model_box.set_model(model)


func _is_limited() -> bool:
	return _phone_open and _free_width > 0.0


func _apply_visibility() -> void:
	if is_node_ready():
		_root.visible = not _blocked and _mission != null and not is_hidden_for_lack_of_room()


func _set_compact(compact: bool) -> void:
	if compact != _compact:
		_compact = compact
		_count.visible = not compact
		for row: MissionTaskRow in _rows.values():
			row.set_compact(compact)
	_apply_compact_rows()
	_apply_visibility()


## In the compact form only the task being worked on stays, so the strip keeps the one
## thing the player needs.
func _apply_compact_rows() -> void:
	var active_found := false
	if _mission == null:
		return
	for task: MissionTaskData in _mission.tasks:
		var row: MissionTaskRow = _rows.get(task.id)
		if row == null:
			continue
		var is_active := not _done.has(task.id) and not active_found
		active_found = active_found or is_active
		row.visible = is_active or not _compact


func _clear_rows() -> void:
	_rows.clear()
	_done.clear()
	if is_node_ready():
		for child in _tasks.get_children():
			child.queue_free()


func _apply_scale() -> void:
	var title_size := maxi(roundi(28.0 * _ui_scale), 14)
	var count_size := maxi(roundi(18.0 * _ui_scale), 10)
	_title.add_theme_font_size_override(&"font_size", title_size)
	_count.add_theme_font_size_override(&"font_size", count_size)
	_title.add_theme_color_override(&"font_outline_color", Color(Palette.OUTLINE, 0.95))
	_title.add_theme_constant_override(&"outline_size", 6)
	_count.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	_count.add_theme_color_override(&"font_outline_color", Color(Palette.OUTLINE, 0.95))
	_count.add_theme_constant_override(&"outline_size", 4)
	_model_box.custom_minimum_size = Vector2.ONE * roundi(MODEL_SIDE * _ui_scale)


func _layout() -> void:
	if not is_node_ready():
		return
	var viewport := _forced_size if _forced_size != Vector2.ZERO else _root.size
	if viewport.x <= 1.0:
		return
	var top := BALANCE_TOP + (BALANCE_HEIGHT + TOP_GAP) * _ui_scale
	var margin := (LEFT_MARGIN if _phone_open else RIGHT_MARGIN) * _ui_scale
	var model_width := (MODEL_SIDE + ROW_GAP) * _ui_scale if _model_box.visible else 0.0
	var width := minf((TEXT_WIDTH * _ui_scale) + model_width, viewport.x * 0.62)
	var panel_width := maxf(width, 220.0 * _ui_scale)
	var compact := _phone_open and _free_width > 0.0 and _free_width < MIN_DOCKED_WIDTH * _ui_scale
	if _phone_open and _free_width > 0.0:
		panel_width = minf(panel_width, _free_width)
		if not compact:
			panel_width = maxf(panel_width, MIN_DOCKED_WIDTH * _ui_scale)
	_set_compact(compact)
	_margin.offset_top = top
	if _phone_open:
		_margin.offset_left = margin - viewport.x
		_margin.offset_right = margin + panel_width - viewport.x
		_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	else:
		_margin.offset_left = -margin - panel_width
		_margin.offset_right = -margin
		_row.alignment = BoxContainer.ALIGNMENT_END
	_margin.offset_bottom = top
	_column.custom_minimum_size.x = panel_width - model_width if compact \
		else maxf(panel_width - model_width, 180.0 * _ui_scale)
	_row.custom_minimum_size.x = _column.custom_minimum_size.x + model_width
	for row: MissionTaskRow in _rows.values():
		row.refresh_layout()
