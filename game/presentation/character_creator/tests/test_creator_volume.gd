extends SceneTree
## The creator's speaker opens a glass pill with the master volume: it shows the
## stored value, emits the options' volume contract while moving, shows a crossed
## speaker at 0 %, and Escape closes it without leaving the creator.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_volume.gd

const CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var creator: Control = CREATOR.instantiate()
	root.add_child(creator)
	var sent: Array = []
	var commits := [0]
	var left := [0]
	creator.volume_change_requested.connect(func(channel: StringName, value: float) -> void: sent.append([channel, value]))
	creator.preferences_commit_requested.connect(func() -> void: commits[0] += 1)
	creator.back_requested.connect(func() -> void: left[0] += 1)
	await process_frame

	var button: Button = creator.find_child("VolumeButton", true, false)
	var pill: Control = creator.find_child("VolumePill", true, false)
	var slider: HSlider = creator.find_child("VolumeSlider", true, false)
	var label: Label = creator.find_child("VolumeValue", true, false)
	_check(button != null and pill != null and slider != null, "the creator has a speaker and its pill")
	if button == null or pill == null or slider == null:
		quit(1)
		return
	_check(not pill.visible, "the pill starts closed")

	creator.set_volume(0.4)
	_check(is_equal_approx(slider.value, 0.4) and sent.is_empty(), "set_volume shows the stored value without emitting")
	_check(label.text == "40%", "the pill reads the percent: %s" % label.text)

	_check(button.icon != null and not bool(button.get_meta(&"muted", true)), "the speaker shows its sound waves")
	var sound_icon := button.icon
	creator.set_volume(0.0)
	_check(bool(button.get_meta(&"muted", false)) and button.icon != sound_icon, "at 0 % the speaker is crossed out")
	creator.set_volume(0.4)
	_check(not bool(button.get_meta(&"muted", true)), "turned up, the sound waves come back")

	button.toggled.emit(true)
	button.set_pressed_no_signal(true)
	_check(creator.is_volume_open() and pill.visible, "the speaker opens the pill")
	slider.value = 0.7
	_check(sent.size() == 1 and sent[0][0] == &"master" and is_equal_approx(sent[0][1], 0.7), "moving the slider asks for the master volume: %s" % [sent])

	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	creator._unhandled_input(cancel)
	_check(not pill.visible and left[0] == 0, "Escape closes the pill and stays in the creator")
	_check(commits[0] >= 1, "closing the pill stores the preferences")

	creator.set_reduce_motion(true)
	_check(slider.reduce_motion and button.reduce_motion, "reduce motion reaches the speaker and the slider")

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_volume")
	quit(0)
