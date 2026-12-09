extends RefCounted
## One physical client visit: they arrive at 09:00 and leave at 13:00.

const Visitor := preload("res://game/world/characters/client_visitor.gd")
const ARRIVE_HOUR := 9
const LEAVE_HOUR := 13

var day: int = 0
var contract_id: StringName = &""
var client_id: StringName = &""
var display_name: String = ""
var place: StringName = &""
var look: Dictionary = {}
var _visitor: CharacterBody3D
var _present_day: int = 0


static func place_for_stage(stage: StringName) -> StringName:
	if stage == &"enterprise":
		return &"enterprise"
	if stage == &"startup":
		return &"startup"
	return &"home"


static func place_label(place: StringName) -> String:
	if place == &"startup":
		return "la oficina de Startup"
	if place == &"enterprise":
		return "la oficina de Enterprise"
	return "tu casa"


static func look_for(profile: ClientProfileData) -> Dictionary:
	var feminine := String(profile.base_model_id).contains("feminine")
	var sex := "female" if feminine else "male"
	var hair := 2 if sex == "female" else 1
	var hair_id := String(profile.hair_id)
	if hair_id.contains("long"):
		hair = 2
	elif hair_id.contains("bob") or hair_id.contains("short"):
		hair = 1
	return {"sex": sex, "hair": hair, "top": 2 if feminine else 3, "bottom": 3, "skin": 2}


func schedule(
	visit_day: int,
	project_id: StringName,
	profile: ClientProfileData,
	visit_place: StringName,
) -> void:
	dismiss()
	day = visit_day
	contract_id = project_id
	client_id = profile.id
	display_name = profile.display_name
	place = visit_place
	look = look_for(profile)
	_present_day = 0


func is_scheduled() -> bool:
	return day > 0 and not contract_id.is_empty()


func on_day(current_day: int) -> void:
	if is_scheduled() and current_day > day:
		dismiss()
		_clear()


## Returns "arrived", "left", or "" when the clock reading changes nothing.
func on_hour(world: Node, current_day: int, hour: int) -> String:
	if not is_scheduled() or current_day != day or world == null:
		return ""
	if hour >= LEAVE_HOUR:
		if is_instance_valid(_visitor):
			dismiss()
			_clear()
			return "left"
		return ""
	if hour >= ARRIVE_HOUR and _present_day != current_day:
		if not spawn(world):
			return ""
		return "arrived"
	return ""


func spawn(world: Node) -> bool:
	var spot := _spot(world)
	if world == null or not spot.origin.is_finite():
		return false
	dismiss()
	var body := Visitor.new() as CharacterBody3D
	body.name = "ClientVisitor"
	world.add_child(body)
	body.call(&"arrive", look, spot, client_id, display_name, contract_id)
	_visitor = body
	_present_day = day
	return true


func dismiss() -> void:
	if is_instance_valid(_visitor):
		_visitor.queue_free()
	_visitor = null
	_present_day = 0


func _spot(world: Node) -> Transform3D:
	if world == null:
		return Transform3D(Basis.IDENTITY, Vector3(INF, INF, INF))
	var building: Node3D = null
	var local := Transform3D.IDENTITY
	if place == &"startup":
		building = world.get_node_or_null(^"StartupOffice") as Node3D
		local = Transform3D(Basis(Vector3.UP, PI), Vector3(0.9, 0.115, 2.2))
	elif place == &"enterprise":
		building = world.get_node_or_null(^"EnterpriseOffice") as Node3D
		local = Transform3D(Basis(Vector3.UP, PI), Vector3(1.1, 0.115, 3.0))
	else:
		building = world.get_node_or_null(^"House") as Node3D
		local = Transform3D(Basis(Vector3.UP, PI), Vector3(0.2, 0.21, 1.3))
	if building == null:
		return Transform3D(Basis.IDENTITY, Vector3(INF, INF, INF))
	return building.global_transform * local


func _clear() -> void:
	day = 0
	contract_id = &""
	client_id = &""
	display_name = ""
	place = &""
	look = {}
