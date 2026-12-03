extends Node3D

const ITEMS: Array[StringName] = [
	&"hands", &"speedmin", &"potato_chips",
	&"phone_tier1", &"phone_tier2", &"phone_tier3",
	&"vape_tier1", &"vape_tier2", &"vape_tier3",
]

@onready var _camera: Camera3D = $PlayerCamera
@onready var _viewmodel := $PlayerCamera/FirstPersonViewmodel
@onready var _label: Label = $Interface/Instructions


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F:
		if not event.pressed:
			_viewmodel.release_use()
		elif not event.echo:
			_viewmodel.use_equipped(true)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if _viewmodel.scroll_phone(event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera.rotation.y -= event.relative.x * 0.002
		_camera.rotation.x = clampf(_camera.rotation.x - event.relative.y * 0.002, -1.35, 1.35)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode >= KEY_0 and event.physical_keycode <= KEY_8:
			var index: int = event.physical_keycode - KEY_0
			_viewmodel.equip(ITEMS[index])
			_label.text = "%s\n0 Manos · 1 SpeedMin · 2 Papas · 3–5 Celulares · 6–8 Vapeadores\nF Usar o cerrar · Rueda ↓ Siguiente ↑ Anterior · L Manga larga · M Mirar" % ITEMS[index]
		elif event.physical_keycode == KEY_L:
			_viewmodel.long_sleeves = not _viewmodel.long_sleeves
		elif event.physical_keycode == KEY_M:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_viewmodel.release_use()


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
