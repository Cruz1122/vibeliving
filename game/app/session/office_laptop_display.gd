extends Node3D
class_name OfficeLaptopDisplay

var _label: Label3D


static func attach(computer: Node3D) -> Node3D:
	var display := OfficeLaptopDisplay.new()
	computer.add_child(display)
	display._attach_to_screen(computer)
	display.hide()
	return display


func show_work(tool: String, project: String, progress: float) -> void:
	if _label == null:
		return
	_label.text = "%s · %s\n%d%%" % [tool, project, roundi(clampf(progress, 0.0, 1.0) * 100.0)]
	show()


func _attach_to_screen(computer: Node3D) -> void:
	var screen := computer.find_child("Vidrio frontal*", true, false) as MeshInstance3D
	if screen == null:
		return
	screen.add_to_group(&"static_mesh_batcher_opt_out")
	var bounds := screen.get_aabb()
	_label = Label3D.new()
	_label.name = "EmployeeWorkDisplay"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 28
	_label.outline_size = 6
	_label.modulate = Color(0.45, 1.0, 0.72)
	_label.outline_modulate = Color(0.025, 0.04, 0.035, 0.95)
	_label.pixel_size = 0.0015
	add_child(_label)
	_label.global_position = screen.to_global(Vector3(bounds.get_center().x, bounds.end.y + bounds.size.y * 0.45, bounds.get_center().z))
