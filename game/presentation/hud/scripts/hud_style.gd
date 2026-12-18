class_name HudStyle
extends Resource
## Every tunable look-and-feel parameter of the HUD, in one Resource.
## Edit hud_style_default.tres in the Inspector, or assign another HudStyle to
## Hud.style (for example a "reduced motion" preset) without touching code.
## All values are PROVISIONAL (R5: HUD feel) unless stated otherwise.
## Bar effects: dopamine grows with the value (team, 1/12); sleep and stress grow with
## the value as they did before 1/12 (user, 2/12); rumination shines for a while when
## it reaches 100 % (user, 2/12). R5 must record them against the GDD.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

@export_group("Bars")
## Seconds a bar takes to animate to a new value.
@export_range(0.0, 2.0, 0.05) var transition_duration: float = 0.25
## Size of the percentage drawn inside each bar.
@export_range(10, 40, 1) var percent_font_size: int = 24
## Name and percentage of a compact HUD bar (UX-D7): shown for this many seconds after
## its value moved by [member bar_labels_change], while the inventory is open, or always
## by option. # PROVISIONAL (R5: label timing)
@export_range(0.5, 10.0, 0.5) var bar_labels_seconds: float = 4.0
@export_range(0.01, 0.5, 0.01) var bar_labels_change: float = 0.10
@export_range(10, 24, 1) var bar_labels_font_size: int = 16
## Turns off every moving effect (dopamine iridescence, aurora flow, waves,
## stress pulse, eyelids, dopamine flash at 100 %, rumination shine, sparkles,
## spinning models).
## Still tints and glows stay, so the information is still shown.
@export var reduce_motion: bool = false
## Kept for R2/R5 (danger level of sleep and stress). It changes nothing on screen: the
## bars and icons keep their first colors and shapes (user decisions of 2/12); their
## effects follow the values (groups Stress and Sleep).
## # PROVISIONAL (R5: danger level of sleep and stress)
@export_range(0.0, 1.0, 0.01) var danger_alert_start: float = 0.75

@export_group("Scale")
## Range accepted by Hud.set_ui_scale (the option lives in the menus).
## # PROVISIONAL (R5: HUD scale range)
@export_range(0.3, 1.0, 0.05) var ui_scale_min: float = 0.8
@export_range(1.0, 2.0, 0.05) var ui_scale_max: float = 1.25

@export_group("Status and notice")
## Balance color below zero. It only reinforces the minus sign; muted text, not red
## (shared palette of 2/12). # PROVISIONAL (R5: debt color)
@export var debt_color: Color = Palette.TEXT_MUTED
## Texts of the 04:00 notice; {time} is the hour received. # PROVISIONAL (R5: notice texts)
@export var lock_notice_title: String = "Son las {time}: se acabó el día"
## {key} is the interact key as the player has it bound.
@export var lock_notice_body: String = "Puedes seguir trabajando, pero el reloj no avanza. Duerme en tu cama con {key} para empezar otro día."
## One-time cue when the clock reaches [member day_end_cue_hour]:00, so the 04:00 lock is
## not a surprise (UX-D3). # PROVISIONAL (R5: cue texts and hour)
@export_range(0, 23, 1) var day_end_cue_hour: int = 3
@export var day_end_cue_title: String = "Se acerca la hora límite"
@export var day_end_cue_body: String = "A las 04:00 el reloj se detiene. Ve a tu cama y duerme con {key}."
## Seconds of the notice fade-in (0 = instant). # PROVISIONAL (R5: notice animation)
@export_range(0.0, 2.0, 0.05) var lock_notice_fade: float = 0.25

@export_group("Unexpected events (#189)")
## Title and line of the notice when each event starts (CON-026, OQ-13). The domain may
## add a detail ("Ana Torres", "hasta las 15:00"). # PROVISIONAL (R5: event texts)
@export var event_titles: Dictionary[StringName, String] = {
	&"ai_outage": "Se cayó la IA",
	&"employee_absence": "Falta alguien del equipo",
	&"requirements_change": "Cambio de requisitos",
	&"connectivity": "Problemas de conexión",
}
@export var event_bodies: Dictionary[StringName, String] = {
	&"ai_outage": "Las herramientas de IA no responden por un rato.",
	&"employee_absence": "Hoy no vino a trabajar (y cobra igual).",
	&"requirements_change": "Un cliente quiere cambiar su proyecto. Revisa Crews.",
	&"connectivity": "Crews y ScrollTok no cargan por un rato.",
}
## Title used for an event id the HUD does not know.
@export var event_unknown_title: String = "Suceso inesperado"
## Title of the short notice when an event ends; {title} is the event's title.
@export var event_end_title: String = "Se acabó: {title}"
@export var event_end_body: String = "Todo vuelve a la normalidad."
## Seconds the start and end notices stay on screen. The chip under the clock stays
## while the event lasts. # PROVISIONAL (R5: notice duration)
@export_range(1.0, 30.0, 0.5) var event_notice_seconds: float = 6.0
@export_range(0.5, 30.0, 0.5) var event_end_seconds: float = 3.0
## Notices that wait behind the one on screen; the oldest waiting one is dropped past it.
@export_range(1, 12, 1) var event_notice_queue_max: int = 6
## Payroll period written after the salary in the employee panel, as in the phone's team
## view. # PROVISIONAL (R5: OQ-04)
@export var salary_period: String = "/día"

@export_group("Quick access models")
## Pixels of the small SubViewport each occupied slot renders its model into.
## # PROVISIONAL (R5: preview resolution)
@export_range(32, 128, 8) var quick_preview_resolution: int = 96
## Radians per second of the slow spin of the models. # PROVISIONAL (R5: preview spin)
@export_range(0.0, 3.0, 0.05) var quick_preview_spin_speed: float = 0.6

@export_group("Dopamine iridescence")
## Colors of the iridescent fill, left to right (it loops while scrolling).
@export var rainbow_colors: Array[Color] = Palette.DOPAMINE_GRADIENT.duplicate()
## Dopamine value where the iridescence starts moving. Motion grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var rainbow_start: float = 0.0
## Scroll speed (gradient lengths per second) at the start and at 100 %.
@export_range(0.0, 5.0, 0.01) var rainbow_speed_min: float = 0.03
@export_range(0.0, 5.0, 0.01) var rainbow_speed_max: float = 0.6
## Wave distortion and aurora/pearl glow at 100 % ("mystical lucidity").
@export_range(0.0, 1.0, 0.01) var rainbow_wobble_max: float = 0.5
@export_range(0.0, 1.0, 0.01) var rainbow_shimmer_max: float = 0.8

@export_group("Dopamine screen effect")
## Dopamine value where the screen effect starts. It grows with the value up to 100 %
## (decision of 1/12: from low values on).
@export_range(0.0, 1.0, 0.01) var dopamine_screen_start: float = 0.0
## Opacity of the iridescent aurora around the screen border (at 100 %).
@export_range(0.0, 1.0, 0.01) var dopamine_aura_alpha: float = 0.7
## Turns per second of the aurora flowing around the border.
@export_range(0.0, 1.0, 0.005) var dopamine_aura_speed: float = 0.05
## Number of soft wave crests rolling around the screen border (0 disables them).
@export_range(0.0, 8.0, 0.5) var dopamine_wave_count: float = 3.0
## Laps per second of the waves when the effect starts and at 100 %.
@export_range(0.0, 2.0, 0.01) var dopamine_wave_speed_min: float = 0.05
@export_range(0.0, 2.0, 0.01) var dopamine_wave_speed_max: float = 0.18
## How far a crest reaches into the screen, and how blurred it is (1 = very soft).
@export_range(0.01, 0.4, 0.01) var dopamine_wave_width: float = 0.14
@export_range(0.0, 1.0, 0.01) var dopamine_wave_softness: float = 0.85
## Wave brightness.
@export_range(0.0, 2.0, 0.05) var dopamine_wave_glow: float = 0.8
## Seconds of one slow breath of the whole effect.
@export_range(0.5, 20.0, 0.1) var dopamine_breath_period: float = 5.0
## How fast the effect fades in or out (strength per second).
@export_range(0.1, 100.0, 0.1) var dopamine_fade_speed: float = 1.0
## Brief brightening of the aura and its waves each time the bar reaches 100 % (#179).
## It plays once and comes back only after the bar drops below 100 %; reduce_motion
## skips it. # PROVISIONAL (R5: dopamine at 100 %)
@export_range(0.1, 5.0, 0.05) var dopamine_full_flash_seconds: float = 1.2
@export_range(0.0, 2.0, 0.05) var dopamine_full_flash_boost: float = 0.6

@export_group("Stress")
## Stress value at or above which the red tint is shown. From the GCD: 100 %.
@export_range(0.0, 1.0, 0.01) var stress_tint_threshold: float = 1.0
@export var stress_tint_color: Color = Color(0.941, 0.227, 0.227)
@export_range(0.0, 1.0, 0.01) var stress_tint_base_alpha: float = 0.22
@export_range(0.0, 1.0, 0.01) var stress_tint_edge_alpha: float = 0.6
## Stress value where the red glow starts creeping in from the screen edges.
## It grows (wider, stronger, faster throb) up to the full tint at the threshold.
@export_range(0.0, 1.0, 0.01) var stress_edge_start: float = 0.4
## How fast the edge glow follows the stress value (strength per second).
@export_range(0.1, 10.0, 0.1) var stress_edge_fade_speed: float = 2.0
## Stress value where the bar starts to throb. Pulse grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var stress_pulse_start: float = 0.5
## Beats per second at the start and at 100 %.
@export_range(0.0, 10.0, 0.05) var stress_pulse_min_hz: float = 0.8
@export_range(0.0, 10.0, 0.05) var stress_pulse_max_hz: float = 3.0
## Ceiling of the full-screen red edge pulse, in beats per second (A12-012). The bar keeps
## its own beat above; the whole screen never flashes faster than this, which keeps it
## under the 3 flashes per second of the photosensitivity guidance.
@export_range(0.1, 2.0, 0.05) var stress_edge_pulse_max_hz: float = 2.0
## Extra bar size and brightness at the peak of a beat (at 100 %).
@export_range(0.0, 0.5, 0.01) var stress_pulse_scale: float = 0.08
@export_range(0.0, 1.0, 0.01) var stress_pulse_glow: float = 0.12
## Color the bar shifts to on each beat, in sync with the pulse.
@export var stress_pulse_color: Color = Color(0.85, 0.0, 0.05)
## How far the bar moves toward stress_pulse_color at the peak of a beat (at 100 %).
@export_range(0.0, 1.0, 0.01) var stress_pulse_redden: float = 0.85
## Stress value from which the vibecoding zone shrinks (#179; the rule belongs to R2,
## #122). A thin tick marks it on the stress bar track, faint below it and lit once the
## bar reaches it; the bar keeps its colors and icon. # PROVISIONAL (R2 #122, R5)
@export_range(0.0, 1.0, 0.01) var stress_zone_penalty_start: float = 0.7
## Opacity of the tick below and at or above stress_zone_penalty_start.
@export_range(0.0, 1.0, 0.01) var stress_zone_tick_dim_alpha: float = 0.35
@export_range(0.0, 1.0, 0.01) var stress_zone_tick_lit_alpha: float = 0.95

@export_group("Sleep")
## Sleep value where the screen starts going dark blue. Effect grows up to 100 %.
@export_range(0.0, 1.0, 0.01) var sleep_effect_start: float = 0.6
@export var sleep_tint_color: Color = Color(0.05, 0.11, 0.36)
@export_range(0.0, 1.0, 0.01) var sleep_tint_base_alpha: float = 0.45
@export_range(0.0, 1.0, 0.01) var sleep_tint_edge_alpha: float = 0.55
## How far the eyelids close at 100 % (0 = never, 1 = fully closed).
@export_range(0.0, 1.0, 0.01) var sleep_eyelid_max: float = 0.85
## Seconds of extreme sleep (from sleep_extreme_start) until the eyelids reach their
## doze position. # PROVISIONAL (team: how long until the eyes feel shut)
@export var sleep_doze_seconds: float = 45.0
## How far the eyelids end up at the end of the doze (1 = fully closed). The HUD caps it
## at 0.9 so the centre of the screen stays readable (A12-013).
@export_range(0.0, 0.9, 0.01) var sleep_doze_eyelid: float = 0.88
## Seconds of one slow "falling asleep" eyelid cycle.
@export_range(0.5, 20.0, 0.1) var sleep_blink_period: float = 4.0
## How fast the sleep effect fades in or out (strength per second).
@export_range(0.1, 10.0, 0.1) var sleep_fade_speed: float = 1.5
## Extreme sleep ("psicosis ficticia", sleep of 90 or more, #179): on top of the effect
## above, the eyelids droop slower and heavier and the dark vignette deepens.
## # PROVISIONAL (R5/R2: fictional psychosis threshold)
@export_range(0.0, 1.0, 0.01) var sleep_extreme_start: float = 0.9
## Extra edge opacity of the dark blue vignette at extreme sleep.
@export_range(0.0, 1.0, 0.01) var sleep_extreme_edge_boost: float = 0.3
## How much longer one eyelid cycle lasts at extreme sleep (0.5 = 50 % slower).
@export_range(0.0, 3.0, 0.05) var sleep_extreme_slowdown: float = 0.5

@export_group("Vibecoding timing bar")
## Band of the screen (fraction of its height, from the top) where the computer screen
## draws the vibecoding timing bar while it is shown full screen (#179: no effect may
## hide it). Estimated from computer_screen.tscn (#134): a 1600x1000 monitor centered
## on 1920x1080 with the bar in its bottom dock, about 77 %-90 % of the height; the
## band adds a margin. Inside it the sleep, stress and dopamine overlays are capped at
## timing_band_max_alpha, the lower eyelid never enters it and the dopamine color split
## is off. # PROVISIONAL (R4/R1: move it if the computer screen layout changes)
@export_range(0.0, 1.0, 0.01) var timing_band_top: float = 0.72
@export_range(0.0, 1.0, 0.01) var timing_band_bottom: float = 0.94
@export_range(0.0, 1.0, 0.01) var timing_band_max_alpha: float = 0.45

@export_group("Rumination at 100 %")
## Seconds the shine of the full bar lasts each time it reaches 100 % (then it fades;
## user, 2/12: it shows for a while, like the sparkles). # PROVISIONAL (R5)
@export_range(0.5, 20.0, 0.1) var rumination_full_seconds: float = 5.0
## Seconds of the fade at the end of the shine.
@export_range(0.0, 5.0, 0.05) var rumination_full_fade: float = 1.0
## Glow of the full rumination bar at the peak of its slow shine.
@export_range(0.0, 1.0, 0.01) var rumination_full_glow: float = 0.45
## Wave height (pixels) of the liquid surface of the rumination bar, and how fast
## the waves travel. It is drawn at every level (user 6/12).
@export_range(0.0, 12.0, 0.5) var liquid_wave_px: float = 5.0
@export_range(0.0, 5.0, 0.05) var liquid_wave_speed: float = 1.0
## Extra wave height right after the level changes (it settles in about a second).
@export_range(0.0, 20.0, 0.5) var liquid_slosh_px: float = 6.0
## Speed of the shine of the full bar.
@export_range(0.0, 5.0, 0.05) var rumination_shine_speed: float = 1.0
## Number of sparkles in the one-shot burst and seconds each one lives.
@export_range(10, 400, 1) var rumination_sparkle_amount: int = 50
@export_range(1.0, 10.0, 0.1) var rumination_sparkle_lifetime: float = 5.0
## Overall sparkle opacity (1 = full brightness) and size range of each sparkle.
@export_range(0.0, 1.0, 0.01) var rumination_sparkle_alpha: float = 0.7
@export_range(0.1, 3.0, 0.05) var rumination_sparkle_scale_min: float = 0.4
@export_range(0.1, 3.0, 0.05) var rumination_sparkle_scale_max: float = 1.0
## Sparkle colors (each sparkle picks one): lavender, pink, gold, aqua.
@export var rumination_sparkle_colors: Array[Color] = [
	Color(0.84, 0.74, 1.0), Color(1.0, 0.72, 0.9), Color(1.0, 0.9, 0.6), Color(0.7, 0.95, 1.0),
]


## Looping gradient texture built from [member rainbow_colors], shared by the
## dopamine bar fill and the dopamine screen aurora.
func make_iridescent_texture() -> GradientTexture1D:
	var stops: Array[Color] = rainbow_colors.duplicate() if rainbow_colors.size() >= 2 else Palette.DOPAMINE_GRADIENT.duplicate()
	stops.append(stops[0])
	var offsets := PackedFloat32Array()
	for i in stops.size():
		offsets.append(float(i) / float(stops.size() - 1))
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(stops)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture
