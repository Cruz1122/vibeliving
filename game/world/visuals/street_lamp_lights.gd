extends Node3D
## Warm OmniLights under the street lamp heads.
##
## The lamp meshes already emit and the additive LampHalos sell the glow; this
## node is what actually lights the sidewalk and nearby props. Shadows stay off
## for the GL Compatibility budget (same choice as the cinematic street lamps).

@export var positions := PackedVector3Array()
@export var light_color := Color(1.0, 0.851, 0.541)
@export_range(0.0, 8.0, 0.05) var light_energy: float = 1.6
@export_range(1.0, 20.0, 0.5) var omni_range: float = 7.5
@export_range(0.0, 4.0, 0.1) var omni_attenuation: float = 1.3
## Drop the bulb below the head so the pool of light hits the ground.
@export var head_drop: float = 0.45


func _ready() -> void:
	for pos in positions:
		var light := OmniLight3D.new()
		light.position = pos + Vector3(0.0, -head_drop, 0.0)
		light.light_color = light_color
		light.light_energy = light_energy
		light.omni_range = omni_range
		light.omni_attenuation = omni_attenuation
		light.shadow_enabled = false
		add_child(light)
