class_name NightEmissive
extends Node
## Shop signs and facade windows glow at night (ART-012).
##
## [method bind] finds the window panes and sign materials under a facade, swaps each
## imported material for one duplicate shared by that facade (the imported resource is
## never mutated, and the static batcher still sees one material per facade) and then
## drives `emission` from the same night weight as the street lamps
## ([method StreetLampBank.night_weight]): off by day, fading in from 18:00, off by dawn.
## Materials are written only when the weight changes, never per frame.

const StreetLampBank := preload("res://game/world/visuals/street_lamp_bank.gd")

## Mesh-name prefixes whose surfaces are windows.
@export var window_prefixes: PackedStringArray = ["Vidrios de fachada", "Vidrios laterales", "Entrada principal · Vidrio"]
## Exact material names of the shop signs and logos in the imported buildings (D2 and Ntronix).
## Exact names on purpose: the frame material "Marcos y logotipo · Blanco" also paints the rails
## and sills, and must stay dark.
@export var sign_materials: PackedStringArray = [
	"Logo D2 · Amarillo", "Logo D2 · Blanco", "Logo D2 · Azul vivo", "Logo D2 · Canto azul", "Logotipo blanco",
]
@export var window_color := Color(1.0, 0.82, 0.52)
@export_range(0.0, 4.0, 0.05) var window_energy: float = 0.9
@export_range(0.0, 4.0, 0.05) var sign_energy: float = 1.6

var _materials: Array[StandardMaterial3D] = []
var _energies: Array[float] = []
var _weight: float = -1.0
var _writes: int = 0
var _cycle: DayNightCycle


## Collects and replaces the window and sign materials under [param facade].
func bind(facade: Node3D) -> void:
	var copies: Dictionary = {}
	for mesh: MeshInstance3D in facade.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var is_window := _starts_with_any(String(mesh.name), window_prefixes)
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var is_sign := sign_materials.has(source.resource_name)
			if not is_window and not is_sign:
				continue
			if not copies.has(source):
				var copy := source.duplicate() as StandardMaterial3D
				# A sign glows in its own colour; a window glows warm like a lit room.
				copy.emission = source.albedo_color if is_sign else window_color
				copies[source] = copy
				_materials.append(copy)
				_energies.append(sign_energy if is_sign else window_energy)
			mesh.set_surface_override_material(surface, copies[source])
	_weight = -1.0
	apply_hour(0.0 if not is_instance_valid(_cycle) else _cycle.get_time_of_day())


func _process(_delta: float) -> void:
	if not is_instance_valid(_cycle):
		_cycle = _find_cycle()
	if _cycle != null:
		apply_hour(_cycle.get_time_of_day())


## Applies the night weight of [param hour]. A no-op while the weight has not changed.
func apply_hour(hour: float) -> void:
	var weight: float = StreetLampBank.night_weight(hour)
	if is_equal_approx(weight, _weight):
		return
	_weight = weight
	_writes += 1
	for index in _materials.size():
		var material := _materials[index]
		material.emission_enabled = weight > 0.0
		material.emission_energy_multiplier = _energies[index] * weight


func get_weight() -> float:
	return _weight


## Number of times the materials were written (tests).
func get_write_count() -> int:
	return _writes


func _find_cycle() -> DayNightCycle:
	if not is_inside_tree():
		return null
	var profile := get_tree().get_first_node_in_group(&"vibeliving_visual_profile")
	return profile.get_node_or_null(^"DayNightCycle") as DayNightCycle if profile != null else null


static func _starts_with_any(text: String, prefixes: PackedStringArray) -> bool:
	for prefix in prefixes:
		if text.begins_with(prefix):
			return true
	return false
