extends Node3D
## Warm OmniLights under the street lamp heads.
##
## The lamp meshes already emit and the additive LampHalos sell the glow; this
## node is what actually lights the sidewalk and nearby props. Shadows stay off
## for the GL Compatibility budget (same choice as the cinematic street lamps).
## Like the roundabout lamps, they follow the day/night cycle: on at 18:00 and
## off while the sun is up, so the street does not glow at noon.

## The switch starts at 18:00. The one-minute fade keeps the cut from popping on
## screen; full brightness lands at 18:01.
const LAMP_ON_HOUR := 18.0
const LAMP_FADE_HOURS := 1.0 / 60.0
const DAWN_START_HOUR := 4.0
const DAWN_END_HOUR := 6.0

const WEIGHT_EPSILON := 0.002

@export var positions := PackedVector3Array()
@export var light_color := Color(1.0, 0.851, 0.541)
@export_range(0.0, 8.0, 0.05) var light_energy: float = 1.6
@export_range(1.0, 20.0, 0.5) var omni_range: float = 5.5
@export_range(0.0, 4.0, 0.1) var omni_attenuation: float = 1.3
## Drop the bulb below the head so the pool of light hits the ground.
@export var head_drop: float = 0.45

var _lights: Array[OmniLight3D] = []
var _halos: MultiMeshInstance3D
## The heads share the kit's lamp.tres; its path stays intact for the world
## material rule, so the day look mutates and restores that one material.
var _lamp_material: StandardMaterial3D
var _lamp_albedo := Color.WHITE
var _lamp_emission := Color.BLACK
var _lamp_emission_enabled := false
var _lamp_emission_energy := 0.0
var _day := false
var _cycle: DayNightCycle
var _last_applied_weight := -1.0
var _state_write_count := 0


func _ready() -> void:
	var parent := get_parent()
	_halos = parent.get_node_or_null(^"LampHalos") as MultiMeshInstance3D
	for index in positions.size():
		var light := OmniLight3D.new()
		light.position = positions[index] + Vector3(0.0, -head_drop, 0.0)
		light.light_color = light_color
		light.light_energy = light_energy
		light.omni_range = omni_range
		light.omni_attenuation = omni_attenuation
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 16.0
		light.distance_fade_length = 8.0
		add_child(light)
		_lights.append(light)
		var head := parent.get_node_or_null("Lamp%dHead" % index) as StaticBody3D
		if head != null and _lamp_material == null:
			_lamp_material = head.get("material") as StandardMaterial3D
	if _lamp_material != null:
		_lamp_albedo = _lamp_material.albedo_color
		_lamp_emission = _lamp_material.emission
		_lamp_emission_enabled = _lamp_material.emission_enabled
		_lamp_emission_energy = _lamp_material.emission_energy_multiplier
	_cycle = _find_cycle()
	_apply_weight(_night_weight(_cycle.get_time_of_day()) if _cycle != null else 1.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_cycle):
		_cycle = _find_cycle()
	if _cycle == null:
		return
	_apply_weight(_night_weight(_cycle.get_time_of_day()))


## The profile can be a child of the street (standalone scene) or a sibling of
## the street (the app mounts it once); the group finds both.
func _find_cycle() -> DayNightCycle:
	var direct := get_node_or_null(^"../../VisualProfile/DayNightCycle") as DayNightCycle
	if direct != null:
		return direct
	var profile := get_tree().get_first_node_in_group(&"vibeliving_visual_profile")
	return profile.get_node_or_null(^"DayNightCycle") as DayNightCycle if profile != null else null


## Pins a reading for tests and screenshots, like the roundabout lamp bank.
func apply_hour(hour: float) -> void:
	_apply_weight(_night_weight(hour))


## Count of render-state write batches applied to lights and lamp materials (tests).
func get_state_write_count() -> int:
	return _state_write_count


func _apply_weight(weight: float) -> void:
	var clamped := clampf(weight, 0.0, 1.0)
	if _last_applied_weight >= 0.0 and absf(clamped - _last_applied_weight) < WEIGHT_EPSILON:
		return
	_last_applied_weight = clamped
	_state_write_count += 1
	var lit := clamped > 0.02
	for light in _lights:
		light.light_energy = light_energy * clamped
		light.visible = lit
	if _halos != null:
		_halos.visible = lit
	if _day == not lit:
		return
	_day = not lit
	if _lamp_material == null:
		return
	if lit:
		_lamp_material.albedo_color = _lamp_albedo
		_lamp_material.emission = _lamp_emission
		_lamp_material.emission_enabled = _lamp_emission_enabled
		_lamp_material.emission_energy_multiplier = _lamp_emission_energy
	else:
		_lamp_material.albedo_color = Color(0.42, 0.40, 0.36)
		_lamp_material.emission_enabled = false


func _night_weight(hour: float) -> float:
	var wrapped := fposmod(hour, 24.0)
	if wrapped >= LAMP_ON_HOUR + LAMP_FADE_HOURS or wrapped <= DAWN_START_HOUR:
		return 1.0
	if wrapped < DAWN_END_HOUR:
		return 1.0 - smoothstep(DAWN_START_HOUR, DAWN_END_HOUR, wrapped)
	if wrapped > LAMP_ON_HOUR:
		return smoothstep(LAMP_ON_HOUR, LAMP_ON_HOUR + LAMP_FADE_HOURS, wrapped)
	return 0.0
