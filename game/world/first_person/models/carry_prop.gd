extends Node3D

@export var controller := false
const AUTHORED_CONTROLLER := preload("res://game/world/products/technology/consoles/waste_station_controller.glb")

var _left: Node3D
var _right: Node3D
var _prop := Node3D.new()
var _player: AnimationPlayer
var _center: Vector3
var _grip: Vector3


func _ready() -> void:
	_left = find_child("left_wrist", true, false)
	_right = find_child("right_wrist", true, false)
	_player = find_child("AnimationPlayer", true, false)
	_prop.name = "HeldProp"
	add_child(_prop)
	if controller:
		_center = Vector3(0, -0.165, -0.56)
		_grip = Vector3(0.132, -0.234, -0.572)
		_build_controller()
	else:
		_center = Vector3(0, -0.121, -0.53)
		_grip = Vector3(0.143, -0.179, -0.443)
		_build_box()
	for name in _player.get_animation_library_list():
		_player.remove_animation_library(name)
	var clips := AnimationLibrary.new()
	clips.add_animation(&"equip", _clip([0.0, 0.30, 0.48], [Vector3(0, -0.28, 0.04), Vector3(0, 0.013, -0.015), Vector3.ZERO]))
	clips.add_animation(&"idle", _clip([0.0, 0.92, 1.84], [Vector3.ZERO, Vector3(0, 0.005, -0.003), Vector3.ZERO]))
	if controller:
		clips.add_animation(&"use", _clip([0.0, 0.30, 0.51, 0.65, 0.79, 0.94, 1.22],
			[Vector3.ZERO, Vector3(0, 0.045, -0.037), Vector3(-0.016, 0.053, -0.045), Vector3(0.012, 0.050, -0.041), Vector3(-0.006, 0.053, -0.041), Vector3(0, 0.048, -0.034), Vector3.ZERO]))
	else:
		clips.add_animation(&"use", _clip([0.0, 0.24, 0.63, 0.79, 1.14],
			[Vector3.ZERO, Vector3(0, 0.031, -0.045), Vector3(0, -0.066, -0.133), Vector3(0, -0.072, -0.14), Vector3.ZERO]))
	_player.add_animation_library(&"", clips)


func _clip(times: Array, offsets: Array) -> Animation:
	var animation := Animation.new()
	animation.length = times.back()
	var anchor := _player.get_node(_player.root_node)
	var left_pos := Vector3(-_grip.x, _grip.y, _grip.z)
	var nodes := [_left, _right, _prop]
	var centers := [left_pos, _grip, _center]
	var angles := [Vector3(0.12, -0.35, -0.20), Vector3(0.14, 0.35, 0.19), Vector3(-0.10 if controller else 0.05, 0, 0)]
	if controller:
		angles = [Vector3(-0.13, -0.27, -0.29), Vector3(-0.13, 0.27, 0.29), Vector3(-0.24, 0, 0)]
	for i in nodes.size():
		var path := anchor.get_path_to(nodes[i])
		var position_track := animation.add_track(Animation.TYPE_POSITION_3D)
		var rotation_track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(position_track, path)
		animation.track_set_path(rotation_track, path)
		animation.track_set_interpolation_type(position_track, Animation.INTERPOLATION_CUBIC)
		for k in times.size():
			var offset: Vector3 = offsets[k]
			var base: Vector3 = centers[i]
			var euler: Vector3 = angles[i]
			animation.position_track_insert_key(position_track, times[k], base + offset)
			animation.rotation_track_insert_key(rotation_track, times[k], Quaternion.from_euler(euler + Vector3(offset.z * 0.75, 0, offset.x * 3.0)))
	return animation


func _build_box() -> void:
	# Stack the body, lid and tape without coincident exterior faces.
	_box(Vector3(0.269, 0.178, 0.188), Vector3(0, -0.002, 0), Color("a46f42"))
	_box(Vector3(0.272, 0.004, 0.190), Vector3(0, 0.089, 0), Color("c39661"))
	_box(Vector3(0.047, 0.002, 0.190), Vector3(0, 0.092, 0), Color("dec58d"))
	_box(Vector3(0.047, 0.045, 0.003), Vector3(0, 0.0695, 0.0955), Color("dec58d"))
	_box(Vector3(0.082, 0.047, 0.003), Vector3(0.067, 0.014, 0.095), Color("eee4ca"))
	for k in 5:
		_box(Vector3(0.003 if k % 2 else 0.005, 0.018, 0.0015), Vector3(0.051 + k * 0.008, 0.011, 0.097), Color("5e493d"))


func _build_controller() -> void:
	var model := AUTHORED_CONTROLLER.instantiate() as Node3D
	model.scale = Vector3.ONE * 0.079
	model.position = Vector3(0, -0.086, -0.003)
	_prop.add_child(model)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_shape(mesh, at, color)


func _shape(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	node.material_override = mat
	_prop.add_child(node)
	return node
