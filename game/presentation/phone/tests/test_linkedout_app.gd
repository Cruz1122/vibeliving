extends SceneTree
## Headless tests for the LinkedOut app inside the phone (#15).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_linkedout_app.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_form_and_profile()
	await _test_playground_loop()
	await _test_leave_before_deferred_focus()
	if _failures == 0:
		print("test_linkedout_app: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_leave_before_deferred_focus() -> void:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	phone.open_app(&"linkedout")   # schedules focus on the name field
	var app: Control = phone.get_node("%Content").get_child(1)
	phone.go_back()                # the app leaves the tree before the deferred call runs
	await process_frame
	await process_frame
	_check(not is_instance_valid(app) or not app.is_inside_tree(), "LinkedOut left the tree before its deferred focus ran")
	_check(phone.get_current_app() == &"", "leaving right after opening returns home without focus errors")
	phone.free()


func _test_form_and_profile() -> void:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	root.add_child(phone)
	await process_frame
	var submitted: Array[int] = [0]
	var texts: Array[PackedStringArray] = []
	phone.linkedout_profile_submitted.connect(func(display_name: String, headline: String) -> void:
		submitted[0] += 1
		texts.append(PackedStringArray([display_name, headline])))

	phone.open_app(&"linkedout")
	await process_frame
	var app: Control = phone.get_node("%Content").get_child(1)
	_check(app.name == &"LinkedOutApp", "LinkedOut opens the real app, not the placeholder")
	_check(not app.is_profile_shown(), "a new player sees the profile form")
	var create: Button = app.get_node("%CreateButton")
	_check(create.disabled, "'Crear perfil' is disabled without a name")

	app.get_node("%NameInput").text = "Ada"
	app.get_node("%NameInput").text_changed.emit("Ada")
	_check(not create.disabled, "typing a name enables 'Crear perfil'")
	create.pressed.emit()
	create.pressed.emit()
	_check(submitted[0] == 1, "sending the form emits linkedout_profile_submitted once")
	_check(texts.size() == 1 and texts[0][0] == "Ada", "the signal carries the typed name: %s" % [texts])
	_check(phone.get_linkedout_profile_text() == texts[0], "the phone reports the sent text")
	_check(not app.is_profile_shown() and create.text == "Creando…", "the form waits for the domain (no optimistic update)")

	phone.set_linkedout_profile_sent(true)
	_check(app.is_profile_shown(), "set_linkedout_profile_sent(true) shows the profile")
	_check(app.get_node("%ProfileName").text == "Ada", "the profile shows the typed name")
	_check(app.get_node("%ProfileHeadline").text.contains("Vibecoder"), "an empty headline uses the default joke")
	var body: String = app.get_node("%MessageBody").text
	_check(body.begins_with("Hola, Ada:") and body.contains("Me llamo Melissa"), "the only message is Melissa's spam, with the player's name")
	_check(app.get_node("Body/Profile/ClientCount").text.contains("clientes: 0"), "no client ever writes through LinkedOut")

	phone.go_home()
	phone.open_app(&"linkedout")
	await process_frame
	app = phone.get_node("%Content").get_child(1)
	_check(app.is_profile_shown() and app.get_node("%ProfileName").text == "Ada", "the profile is kept between visits")
	phone.set_linkedout_profile_text("Bea", "Dueña de nada")
	_check(app.get_node("%ProfileName").text == "Bea", "a restored name replaces the shown one")
	_check(app.get_node("%ProfileHeadline").text.contains("Dueña de nada"), "a restored headline is shown")
	phone.free()


func _test_playground_loop() -> void:
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	phone.open_app(&"linkedout")
	await process_frame
	var app: Control = phone.get_node("%Content").get_child(1)
	app.get_node("%NameInput").text = "Grace"
	app.get_node("%NameInput").text_changed.emit("Grace")
	app.get_node("%HeadlineInput").text_submitted.emit("")
	_check(app.is_profile_shown(), "the stub accepts the profile and the phone shows it")
	playground.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
