extends RefCounted
## Shared VibeLiving UI palette, sampled from the GCD mockups (HUD, title screen,
## "Torre de control"). Preload it instead of hardcoding colors:
##   const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
## Keep in sync with vibeliving_theme.tres and theme/README.md.
## PROVISIONAL (R5: final palette) — approximated by eye from the mockups.

# Bars (HUD).
const DOPAMINE := Color(1.0, 0.435, 0.682)         # FF6FAE icon; the bar uses DOPAMINE_GRADIENT
const SLEEP := Color(0.184, 0.502, 0.929)          # 2F80ED
const STRESS := Color(0.961, 0.635, 0.039)         # F5A20A
const RUMINATION := Color(0.635, 0.349, 0.969)     # A259F7
const STRESS_CRITICAL := Color(0.941, 0.227, 0.227)  # F03A3A, stress at 100 % and screen tint

## Iridescent fill of the dopamine bar, left to right: cool, "mystical lucidity"
## tones (violet -> blue -> cyan -> aqua -> lavender -> orchid), no warm colors.
const DOPAMINE_GRADIENT: Array[Color] = [
	Color(0.482, 0.361, 1.0),    # 7B5CFF
	Color(0.31, 0.482, 1.0),     # 4F7BFF
	Color(0.247, 0.816, 1.0),    # 3FD0FF
	Color(0.435, 1.0, 0.878),    # 6FFFE0
	Color(0.714, 0.612, 1.0),    # B69CFF
	Color(0.878, 0.482, 1.0),    # E07BFF
]

# HUD chrome.
const HUD_PANEL := Color(0.106, 0.106, 0.141, 0.85)  # 1B1B24 at 85 %
const TRACK := Color(0.082, 0.082, 0.11)             # 15151C
const BAR_BORDER := Color(0.788, 0.788, 0.827)       # C9C9D3

# Screens and controls (title screen, menus). Calm UI rule (team feedback 2/12): the interface
# uses brand purple + one green; HUD bars and logos keep their own colors.
const BACKGROUND := Color(0.18, 0.137, 0.251)      # 2E2340, purple room
const PANEL := Color(0.106, 0.106, 0.141, 0.92)    # dark charcoal panel
const PANEL_BORDER := Color(0.353, 0.31, 0.439)    # 5A4F70, visible without dark outlines
const TEXT := Color(0.925, 0.91, 0.957)            # ECE8F4, off-white (lower contrast)
const TEXT_MUTED := Color(0.792, 0.765, 0.851)     # CAC3D9
const OUTLINE := Color(0.122, 0.098, 0.165)        # 1F192A, logo ink; not for thick UI borders
const BUTTON := Color(0.22, 0.412, 0.29)           # 38694A, calm green, TEXT on it 5.3:1
const BUTTON_HOVER := Color(0.235, 0.455, 0.318)   # 3C7451, TEXT on it 4.6:1
const BUTTON_PRESSED := Color(0.18, 0.357, 0.243)  # 2E5B3E, TEXT on it 6.5:1
const BRAND_YELLOW := Color(1.0, 0.776, 0.161)     # FFC629, "Living" / ACME logo
const ACCENT := BUTTON
const FOCUS := TEXT_MUTED                          # CAC3D9, thin light focus ring (2 px), no yellow

# "Torre de control" gradient (computer screen, R4 later cards).
const CONTROL_TOWER_START := Color(0.839, 0.227, 0.976)  # D63AF9
const CONTROL_TOWER_END := Color(0.133, 0.827, 0.933)    # 22D3EE

## Fill color for each canonical bar id (see docs/contracts/presentation_hud.md).
const BAR_COLORS: Dictionary[StringName, Color] = {
	&"dopamine": DOPAMINE,
	&"sleep": SLEEP,
	&"stress": STRESS,
	&"rumination": RUMINATION,
}
