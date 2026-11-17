class_name HudStyle
extends Resource
## Every tunable look-and-feel parameter of the HUD, in one Resource.
## Edit hud_style_default.tres in the Inspector, or assign another HudStyle to
## Hud.style (for example a "reduced motion" preset) without touching code.
## All values are PROVISIONAL (R5: HUD feel) unless stated otherwise.

@export_group("Bars")
## Seconds a bar takes to animate to a new value.
@export_range(0.0, 2.0, 0.05) var transition_duration: float = 0.25
## Size of the percentage drawn inside each bar.
@export_range(10, 40, 1) var percent_font_size: int = 18
## Turns off every moving effect (rainbow motion, stress pulse, eyelids).
## Tints stay, so the information is still shown.
@export var reduce_motion: bool = false

@export_group("Dopamine rainbow")
## Dopamine value where the rainbow starts moving. Motion grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var rainbow_start: float = 0.0
## Rainbow scroll speed (gradient lengths per second) at the start and at 100 %.
@export_range(0.0, 5.0, 0.01) var rainbow_speed_min: float = 0.05
@export_range(0.0, 5.0, 0.01) var rainbow_speed_max: float = 1.6
## Wave distortion and sparkle/shine amount at 100 % ("goes crazy").
@export_range(0.0, 1.0, 0.01) var rainbow_wobble_max: float = 0.6
@export_range(0.0, 1.0, 0.01) var rainbow_shimmer_max: float = 0.7

@export_group("Stress")
## Stress value at or above which the red tint is shown. From the GCD: 100 %.
@export_range(0.0, 1.0, 0.01) var stress_tint_threshold: float = 1.0
@export var stress_tint_color: Color = Color(0.941, 0.227, 0.227)
@export_range(0.0, 1.0, 0.01) var stress_tint_base_alpha: float = 0.22
@export_range(0.0, 1.0, 0.01) var stress_tint_edge_alpha: float = 0.6
## Stress value where the bar starts to throb. Pulse grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var stress_pulse_start: float = 0.5
## Beats per second at the start and at 100 %.
@export_range(0.0, 10.0, 0.05) var stress_pulse_min_hz: float = 0.8
@export_range(0.0, 10.0, 0.05) var stress_pulse_max_hz: float = 3.0
## Extra bar size and brightness at the peak of a beat (at 100 %).
@export_range(0.0, 0.5, 0.01) var stress_pulse_scale: float = 0.08
@export_range(0.0, 1.0, 0.01) var stress_pulse_glow: float = 0.45

@export_group("Sleep")
## Sleep value where the screen starts going dark blue. Effect grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var sleep_effect_start: float = 0.6
@export var sleep_tint_color: Color = Color(0.05, 0.11, 0.36)
@export_range(0.0, 1.0, 0.01) var sleep_tint_base_alpha: float = 0.45
@export_range(0.0, 1.0, 0.01) var sleep_tint_edge_alpha: float = 0.55
## How far the eyelids close at 100 % (0 = never, 1 = fully closed).
@export_range(0.0, 1.0, 0.01) var sleep_eyelid_max: float = 0.85
## Seconds of one slow "falling asleep" eyelid cycle.
@export_range(0.5, 20.0, 0.1) var sleep_blink_period: float = 4.0
## How fast the sleep effect fades in or out (strength per second).
@export_range(0.1, 10.0, 0.1) var sleep_fade_speed: float = 1.5
