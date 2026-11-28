extends SceneTree
## Headless test for the phone state stub (imitates contract #12; no domain rules).
## Run: godot --headless --path . -s res://game/presentation/_stubs/tests/test_phone_state_stub.gd

const STUB_PATH := "res://game/presentation/_stubs/phone_state_stub.tscn"
const PHONE_PATH := "res://game/presentation/phone/phone.tscn"

var _failures: int = 0


func _initialize() -> void:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	var stub: Node = (load(STUB_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	root.add_child(stub)
	await process_frame
	var log: Array[String] = []
	stub.intent_received.connect(func(text: String) -> void: log.append(text))
	stub.bind_phone(phone)
	_check(phone.get_unread_count() == stub.seed_messages.size(), "bind replays the seed messages")
	_check(phone.get_node("%TimeLabel").text == stub.status_time, "bind sends the status time")
	var message_id: StringName = stub.push_message("A", "B")
	_check(phone.get_unread_count() == stub.seed_messages.size() + 1, "push_message adds an unread message")
	phone.crews_message_opened.emit(message_id)
	_check(phone.get_unread_count() == stub.seed_messages.size(), "opened message is echoed as read")
	phone.mute_requested.emit(true)
	_check(stub.muted and phone.is_muted_shown(), "mute request is echoed as set_muted")
	_check(log.size() == 2, "every intent is reported")
	phone.free()
	stub.free()
	if _failures == 0:
		print("test_phone_state_stub: all checks passed")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
