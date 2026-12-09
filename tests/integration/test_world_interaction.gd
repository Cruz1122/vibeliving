extends SceneTree
## Headless integration test for FpsController + WorldInteractable (#44).
## Run with: godot --headless --path . -s res://tests/integration/test_world_interaction.gd

const CONTROLLER_SCENE: PackedScene = preload("res://game/app/player/fps_controller.tscn")

const EXIT_CODE_SUCCESS: int = 0
const EXIT_CODE_FAILURE: int = 1

const FLOOR_SIZE: Vector3 = Vector3(20.0, 1.0, 20.0)
const FLOOR_POSITION: Vector3 = Vector3(0.0, -0.5, 0.0)

const COMPUTER_NODE_NAME: String = "Computer"
const COMPUTER_ID: StringName = &"computer"
const COMPUTER_KIND: StringName = &"workstation"
const COMPUTER_PROMPT: String = "Use computer"
const COMPUTER_POSITION: Vector3 = Vector3(0.0, 1.6, -1.5)
const COMPUTER_SIZE: Vector3 = Vector3(0.8, 0.8, 0.8)

const PHONE_NODE_NAME: String = "Phone"
const PHONE_ID: StringName = &"phone"
const PHONE_KIND: StringName = &"device"
const PHONE_EMPTY_PROMPT: String = ""
const PHONE_FALLBACK_PROMPT: String = "phone"
const PHONE_POSITION: Vector3 = Vector3(1.5, 1.6, 0.0)
const PHONE_SIZE: Vector3 = Vector3(0.6, 0.6, 0.6)

const RIGHT_TURN_YAW_RADIANS: float = -PI * 0.5
const NULL_INTERACTOR_NAME: String = "null"

const EVENT_FOCUSED_TEMPLATE: String = "focused:%s:%s:%s"
const EVENT_UNFOCUSED_TEMPLATE: String = "unfocused:%s"
const EVENT_TRIGGERED_TEMPLATE: String = "triggered:%s:%s"
const EVENT_REQUESTED_TEMPLATE: String = "requested:%s:%s"

const EXPECTED_FOCUSED_COMPUTER: String = "focused:computer:workstation:Use computer"
const EXPECTED_REQUESTED_COMPUTER: String = "requested:computer:FpsController"
const EXPECTED_TRIGGERED_COMPUTER: String = "triggered:computer:workstation"
const EXPECTED_UNFOCUSED_COMPUTER: String = "unfocused:computer"
const EXPECTED_FOCUSED_PHONE: String = "focused:phone:device:phone"
const EXPECTED_UNFOCUSED_PHONE: String = "unfocused:phone"

const PASS_MESSAGE: String = "[test_world_interaction] PASS: all contract assertions succeeded."
const FAIL_MESSAGE_TEMPLATE: String = "[test_world_interaction] FAIL: %s"

var _events: Array[String] = []
var _hold_events: Array[String] = []
var _tap_requests: Array[String] = []
var _failures: Array[String] = []


func _initialize() -> void:
	_run_async()


func _run_async() -> void:
	var root_3d := Node3D.new()
	root.add_child(root_3d)

	# 1. Floor so CharacterBody3D settles nicely
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = FLOOR_SIZE
	floor_shape.shape = floor_box
	floor_body.position = FLOOR_POSITION
	floor_body.add_child(floor_shape)
	root_3d.add_child(floor_body)

	# 2. Empty-ID WorldInteractable: must not crash and can_interact() == false
	var invalid_interactable := WorldInteractable.new()
	root_3d.add_child(invalid_interactable)
	_assert(not invalid_interactable.can_interact(), "Empty interactable_id must return can_interact() == false")
	_assert(not invalid_interactable.request_interaction(null), "Empty interactable_id request_interaction() must return false")

	# 3. Target A ("computer") as StaticBody3D with child WorldInteractable, in front of camera (-Z)
	var computer_body := StaticBody3D.new()
	computer_body.name = COMPUTER_NODE_NAME
	computer_body.position = COMPUTER_POSITION
	var computer_shape := CollisionShape3D.new()
	var computer_box := BoxShape3D.new()
	computer_box.size = COMPUTER_SIZE
	computer_shape.shape = computer_box
	computer_body.add_child(computer_shape)
	var computer_interactable := WorldInteractable.new()
	computer_interactable.interactable_id = COMPUTER_ID
	computer_interactable.interaction_kind = COMPUTER_KIND
	computer_interactable.prompt_text = COMPUTER_PROMPT
	computer_body.add_child(computer_interactable)
	root_3d.add_child(computer_body)

	# 4. Target B ("phone") as a standalone WorldInteractable (Area3D) with its own CollisionShape3D, to the right (+X)
	var phone_interactable := WorldInteractable.new()
	phone_interactable.name = PHONE_NODE_NAME
	phone_interactable.interactable_id = PHONE_ID
	phone_interactable.interaction_kind = PHONE_KIND
	phone_interactable.prompt_text = PHONE_EMPTY_PROMPT
	phone_interactable.position = PHONE_POSITION
	var phone_shape := CollisionShape3D.new()
	var phone_box := BoxShape3D.new()
	phone_box.size = PHONE_SIZE
	phone_shape.shape = phone_box
	phone_interactable.add_child(phone_shape)
	root_3d.add_child(phone_interactable)
	_assert(
		phone_interactable.get_prompt_text() == PHONE_FALLBACK_PROMPT,
		"Empty prompt_text should fall back to String(interactable_id)"
	)

	# 5. Instantiate FpsController at origin looking toward -Z
	var controller: FpsController = CONTROLLER_SCENE.instantiate()
	root_3d.add_child(controller)
	_assert(
		is_equal_approx(controller.mouse_sensitivity, FpsController.DEFAULT_MOUSE_SENSITIVITY),
		"FpsController default mouse_sensitivity must match DEFAULT_MOUSE_SENSITIVITY"
	)

	controller.interactable_focused.connect(func(id: StringName, kind: StringName, prompt: String) -> void:
		_events.append(EVENT_FOCUSED_TEMPLATE % [id, kind, prompt])
	)
	controller.interactable_unfocused.connect(func(id: StringName) -> void:
		_events.append(EVENT_UNFOCUSED_TEMPLATE % id)
	)
	controller.interaction_triggered.connect(func(id: StringName, kind: StringName, _target: Node) -> void:
		_events.append(EVENT_TRIGGERED_TEMPLATE % [id, kind])
	)
	computer_interactable.interaction_requested.connect(func(id: StringName, interactor: Node) -> void:
		var interactor_name: String = String(interactor.name) if interactor else NULL_INTERACTOR_NAME
		_events.append(EVENT_REQUESTED_TEMPLATE % [id, interactor_name])
	)
	phone_interactable.interaction_requested.connect(func(id: StringName, interactor: Node) -> void:
		var interactor_name: String = String(interactor.name) if interactor else NULL_INTERACTOR_NAME
		_events.append(EVENT_REQUESTED_TEMPLATE % [id, interactor_name])
	)

	# Wait two physics frames for physics broadphase and raycast to register colliders
	await physics_frame
	await physics_frame

	_assert(
		_events == [EXPECTED_FOCUSED_COMPUTER],
		"Expected initial focus on computer, got: %s" % [_events]
	)

	# 6. Trigger interaction on focused computer: requested must fire strictly before triggered
	_events.clear()
	var triggered := controller.try_interact()
	_assert(triggered, "try_interact() should return true when computer is focused")
	_assert(
		_events == [EXPECTED_REQUESTED_COMPUTER, EXPECTED_TRIGGERED_COMPUTER],
		"Expected requested before triggered, got: %s" % [_events]
	)

	# 7. Switch directly from Target A (computer at -Z) to Target B (phone at +X) -> unfocus(A) before focus(B)
	_events.clear()
	controller.rotation.y = RIGHT_TURN_YAW_RADIANS
	await physics_frame
	await physics_frame
	_assert(
		_events == [EXPECTED_UNFOCUSED_COMPUTER, EXPECTED_FOCUSED_PHONE],
		"Expected unfocused:computer strictly before focused:phone, got: %s" % [_events]
	)

	# 8. Disabling interaction on focused target emits unfocused and blocks try_interact()
	_events.clear()
	phone_interactable.interaction_enabled = false
	await physics_frame
	await physics_frame
	_assert(
		_events == [EXPECTED_UNFOCUSED_PHONE],
		"Expected unfocused:phone when interaction_enabled set to false, got: %s" % [_events]
	)
	_assert(not controller.try_interact(), "try_interact() must return false when target is disabled")

	# Re-enable phone and confirm focus returns, then test set_input_enabled(false)
	_events.clear()
	phone_interactable.interaction_enabled = true
	await physics_frame
	await physics_frame
	_assert(
		_events == [EXPECTED_FOCUSED_PHONE],
		"Expected re-focus on phone when re-enabled, got: %s" % [_events]
	)

	_events.clear()
	controller.set_input_enabled(false)
	_assert(
		_events == [EXPECTED_UNFOCUSED_PHONE],
		"Expected set_input_enabled(false) to immediately emit unfocused:phone, got: %s" % [_events]
	)
	_assert(not controller.try_interact(), "try_interact() must return false when input_enabled is false")

	# 9. Hold interaction: a target with hold_seconds starts a hold and completes it.
	phone_interactable.interaction_enabled = false
	computer_interactable.interaction_enabled = false
	controller.rotation.y = 0.0
	controller.set_input_enabled(true)
	var hold_target := WorldInteractable.new()
	hold_target.name = "HoldTest"
	hold_target.position = Vector3(0.0, 1.6, -0.8)
	hold_target.interactable_id = &"hold_test"
	hold_target.interaction_kind = &"pickup"
	hold_target.set_meta(&"hold_seconds", 0.1)
	var hold_shape := CollisionShape3D.new()
	var hold_box := BoxShape3D.new()
	hold_box.size = Vector3(0.3, 0.3, 0.3)
	hold_shape.shape = hold_box
	hold_target.add_child(hold_shape)
	hold_target.interaction_requested.connect(func(id: StringName, _interactor: Node) -> void:
		_tap_requests.append(String(id))
	)
	root_3d.add_child(hold_target)
	await physics_frame
	await physics_frame
	_events.clear()
	controller.hold_started.connect(func(id: StringName) -> void:
		_hold_events.append("started:%s" % id)
	)
	controller.hold_progress.connect(func(id: StringName, progress: float) -> void:
		_hold_events.append("progress:%s:%.2f" % [id, progress])
	)
	controller.hold_completed.connect(func(id: StringName, kind: StringName, _target: Node) -> void:
		_hold_events.append("completed:%s:%s" % [id, kind])
	)
	controller.hold_cancelled.connect(func(id: StringName) -> void:
		_hold_events.append("cancelled:%s" % id)
	)

	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	controller._unhandled_input(press)
	_assert(controller.is_holding(), "pressing interact on a hold target starts the hold")
	controller._process(0.05)
	controller._process(0.06)
	_assert(
		_hold_events.has("completed:hold_test:pickup"),
		"holding long enough emits hold_completed, got: %s" % [_hold_events]
	)
	_assert(not controller.is_holding(), "the hold clears after completion")

	# 10. Quick tap keeps the normal interaction path.
	_hold_events.clear()
	_tap_requests.clear()
	controller._unhandled_input(press)
	var release := InputEventAction.new()
	release.action = &"interact"
	release.pressed = false
	controller._unhandled_input(release)
	_assert(_tap_requests == ["hold_test"], "a quick tap triggers interaction_requested once")
	_assert(not _hold_events.has("completed:hold_test:pickup"),
		"a quick tap does not complete the hold, got: %s" % [_hold_events])

	root_3d.free()

	if _failures.is_empty():
		print(PASS_MESSAGE)
		quit(EXIT_CODE_SUCCESS)
	else:
		for failure in _failures:
			push_error(FAIL_MESSAGE_TEMPLATE % failure)
		quit(EXIT_CODE_FAILURE)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
