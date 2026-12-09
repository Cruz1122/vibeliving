extends Control
## Mission playground: walks the real 12-mission chain with simulated facts, so
## every title, task fill, completion check, mission transition and 3D model can
## be reviewed without playing the game.
##
## Run:
##   godot --path . res://game/app/missions/mission_playground.tscn

const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")
const TRACKER: PackedScene = preload("res://game/presentation/missions/mission_tracker.tscn")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const UiTokens := preload("res://game/presentation/theme/scripts/ui_tokens.gd")

const AUTO_SECONDS := 1.05

var _manager: MissionManager
var _tracker: MissionTracker
var _auto := false
var _auto_time := 0.0

@onready var _panel: PanelContainer = $Panel
@onready var _info: Label = $Panel/Box/Info
@onready var _auto_button: Button = $Panel/Box/RowAuto/Auto
@onready var _reduce: CheckButton = $Panel/Box/RowOptions/Reduce
@onready var _scale: HSlider = $Panel/Box/RowOptions/Scale


func _ready() -> void:
	_panel.add_theme_stylebox_override(&"panel", UiTokens.panel_style(16, true))
	_manager = MissionManager.new()
	_manager.name = "PreviewManager"
	add_child(_manager)
	_manager.configure_chain(CHAIN)
	_manager.enable_preview()
	_manager.start_new_run()
	_tracker = TRACKER.instantiate() as MissionTracker
	add_child(_tracker)
	_tracker.set_model_library(SessionFlowScript.MISSION_MODEL_PATHS)
	_tracker.set_blocked(false)
	_tracker.bind(_manager)
	_manager.mission_started.connect(_on_mission_changed)
	_manager.task_changed.connect(_on_task_changed)
	_manager.mission_finished.connect(_on_mission_finished)
	_manager.chain_finished.connect(_on_chain_finished)
	$Panel/Box/RowNav/Previous.pressed.connect(_go.bind(-1))
	$Panel/Box/RowNav/Next.pressed.connect(_go.bind(1))
	$Panel/Box/RowTask/Quarter.pressed.connect(_quarter_task)
	$Panel/Box/RowTask/Task.pressed.connect(_complete_task)
	$Panel/Box/RowTask/Mission.pressed.connect(_complete_mission)
	$Panel/Box/RowAuto/Reset.pressed.connect(_reset)
	_auto_button.toggled.connect(_set_auto)
	_reduce.toggled.connect(_tracker.set_reduce_motion)
	_scale.value_changed.connect(_tracker.set_ui_scale)
	_scale.value = 1.0
	_update_info()


func _process(delta: float) -> void:
	if not _auto or _manager == null or _manager.is_chain_finished():
		return
	_auto_time += delta
	if _auto_time < AUTO_SECONDS:
		return
	_auto_time = 0.0
	if _manager.preview_active_task() == null:
		return
	_manager.preview_complete_task()


func _go(direction: int) -> void:
	var index := clampi(_manager.preview_current_index() + direction, 0, _manager.preview_mission_count() - 1)
	_manager.preview_goto(index)
	_update_info()


func _quarter_task() -> void:
	var task := _manager.preview_active_task()
	if task == null:
		return
	var fraction := _manager.get_task_current(task.id) / maxf(task.target, 0.0001)
	_manager.preview_task_fraction(fraction + 0.25)
	_update_info()


func _complete_task() -> void:
	_manager.preview_complete_task()
	_update_info()


func _complete_mission() -> void:
	_manager.preview_complete_mission()
	_update_info()


func _reset() -> void:
	_set_auto(false)
	_manager.preview_reset()
	_update_info()


func _set_auto(enabled: bool) -> void:
	_auto = enabled
	_auto_button.set_pressed_no_signal(enabled)
	_auto_button.text = "Auto: ON" if enabled else "Auto: OFF"
	_auto_time = 0.0


func _on_mission_changed(_mission: MissionData) -> void:
	_update_info()


func _on_task_changed(_mission_id: StringName, _task_id: StringName, _current: float,
		_target: float, _completed: bool) -> void:
	_update_info()


func _on_mission_finished(_mission_id: StringName) -> void:
	_update_info()


func _on_chain_finished() -> void:
	_set_auto(false)
	_update_info()


func _update_info() -> void:
	if _manager == null:
		return
	var mission := _manager.get_current_mission()
	if mission == null:
		_info.text = "Cadena completa. Pulsa Reiniciar para volver a empezar."
		return
	var done := 0
	for task: MissionTaskData in mission.tasks:
		if _manager.get_task_current(task.id) >= task.target - MissionState.EPSILON:
			done += 1
	var task := _manager.preview_active_task()
	var next_text := "Sin tarea activa"
	if task != null:
		var current := _manager.get_task_current(task.id)
		next_text = "%s  (%d/%d)" % [task.text, roundi(current), roundi(task.target)]
	_info.text = "Misión %d/%d · %d/%d tareas\n%s\nTarea activa: %s" % [
		_manager.preview_current_index() + 1,
		_manager.preview_mission_count(),
		done, mission.tasks.size(),
		mission.title,
		next_text,
	]
