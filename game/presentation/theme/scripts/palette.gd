extends RefCounted
## Shared VibeLiving UI palette. Preload it instead of hardcoding colors:
##   const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
## Keep in sync with vibeliving_theme.tres and theme/README.md.
## PROVISIONAL (R5: final palette) — values chosen by R4 for saturation and contrast.

const DOPAMINE := Color(1.0, 0.31, 0.639)          # FF4FA3
const SLEEP := Color(0.31, 0.545, 1.0)             # 4F8BFF
const STRESS := Color(1.0, 0.604, 0.122)           # FF9A1F
const RUMINATION := Color(0.651, 0.42, 1.0)        # A66BFF
const STRESS_CRITICAL := Color(1.0, 0.176, 0.176)  # FF2D2D, stress at 100 % and screen tint

const BACKGROUND := Color(0.106, 0.082, 0.188)     # 1B1530
const PANEL := Color(0.165, 0.129, 0.278)          # 2A2147
const PANEL_BORDER := Color(0.29, 0.239, 0.478)    # 4A3D7A
const TRACK := Color(0.071, 0.055, 0.133)          # 120E22
const TEXT := Color(0.961, 0.949, 1.0)             # F5F2FF
const TEXT_MUTED := Color(0.718, 0.682, 0.839)     # B7AED6
const ACCENT := Color(0.208, 0.839, 0.753)         # 35D6C0

## Fill color for each canonical bar id (see docs/contracts/presentation_hud.md).
const BAR_COLORS: Dictionary[StringName, Color] = {
	&"dopamine": DOPAMINE,
	&"sleep": SLEEP,
	&"stress": STRESS,
	&"rumination": RUMINATION,
}
