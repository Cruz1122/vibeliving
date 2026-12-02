extends RefCounted
## Look of each tool level (GDD 1.1.0 p. 14, table 10 and figure 2). The dashboard has
## the same parts and texts at every level; only colors, fills, corners and font change:
## I light and conventional, II dark terminal, III gradients, IV intense gradients.
## The tools are fictional: no style copies the logo or the interface of a real product.
## Level I is also the contingency look (VIB-018).
## PROVISIONAL (R5: final palette) — every color is approximated by eye from figure 2.
## The test measures the contrast of every pair that carries information.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Contingency (manual work without a paid tool) uses the level I look.
const CONTINGENCY_LEVEL := 0

# --- Dashboard text and card colors ------------------------------------------
# card: cards and chips (alpha = glass). line: their border. ghost: outline of a card
# not built yet. ink / ink_muted: text on cards. bg_ink: text right on the background.
# side_*: sidebar texts and the selected item. brand / logo_ink: the client logo.
# title_*: gradient of "Torre de control". on_button: text of the "Ver" buttons.
# badge / badge_ink: the "AI-Powered" badge (shown from level III on).

## I: light dashboard, conventional look.
const DASHBOARD_I: Dictionary[StringName, Color] = {
	&"card": Color(1, 1, 1),
	&"line": Color(0.875, 0.886, 0.925),       # DFE2EC
	&"ghost": Color(0.8, 0.82, 0.88),
	&"ink": Color(0.122, 0.141, 0.204),        # 1F2434
	&"ink_muted": Color(0.36, 0.388, 0.475),
	&"bg_ink": Color(0.36, 0.388, 0.475),
	&"positive": Color(0.07, 0.45, 0.2),
	&"brand": Color(0.153, 0.31, 0.62),        # 274F9E
	&"logo_ink": Color(1, 1, 1),
	&"sidebar_line": Color(0.875, 0.886, 0.925),
	&"side_ink": Color(0.122, 0.141, 0.204),
	&"side_muted": Color(0.36, 0.388, 0.475),
	&"side_accent": Color(0.153, 0.31, 0.62),
	&"side_selected": Color(0.886, 0.914, 0.98),
	&"title_start": Color(0.122, 0.141, 0.204),
	&"title_end": Color(0.122, 0.141, 0.204),
	&"on_button": Color(1, 1, 1),
	&"badge": Color(0.153, 0.31, 0.62),
	&"badge_ink": Color(1, 1, 1),
}

## II: dark interface, terminal look.
const DASHBOARD_II: Dictionary[StringName, Color] = {
	&"card": Color(0.102, 0.137, 0.2),         # 1A2333
	&"line": Color(0.173, 0.227, 0.322),       # 2C3A52
	&"ghost": Color(0.173, 0.227, 0.322),
	&"ink": Color(0.902, 0.922, 0.949),        # E6EBF2
	&"ink_muted": Color(0.604, 0.655, 0.729),  # 9AA7BA
	&"bg_ink": Color(0.604, 0.655, 0.729),
	&"positive": Color(0.29, 0.871, 0.502),    # 4ADE80
	&"brand": Color(0.114, 0.478, 0.267),      # 1D7A44
	&"logo_ink": Color(1, 1, 1),
	&"sidebar_line": Color(0.149, 0.196, 0.278),
	&"side_ink": Color(0.788, 0.827, 0.878),
	&"side_muted": Color(0.553, 0.604, 0.69),
	&"side_accent": Color(0.29, 0.871, 0.502),
	&"side_selected": Color(0.114, 0.227, 0.165),
	&"title_start": Color(0.902, 0.922, 0.949),
	&"title_end": Color(0.902, 0.922, 0.949),
	&"on_button": Color(1, 1, 1),
	&"badge": Color(0.114, 0.478, 0.267),
	&"badge_ink": Color(1, 1, 1),
}

## III: light glass cards over a violet-magenta gradient.
const DASHBOARD_III: Dictionary[StringName, Color] = {
	&"card": Color(0.973, 0.957, 1.0, 0.96),   # F8F4FF
	&"line": Color(0.886, 0.831, 1.0),
	&"ghost": Color(1, 1, 1, 0.45),
	&"ink": Color(0.141, 0.086, 0.251),        # 241640
	&"ink_muted": Color(0.369, 0.306, 0.502),
	&"bg_ink": Color(0.953, 0.925, 1.0),
	&"positive": Color(0.055, 0.478, 0.231),
	&"brand": Color(0.482, 0.247, 0.894),      # 7B3FE4
	&"logo_ink": Color(1, 1, 1),
	&"sidebar_line": Color(0.894, 0.847, 1.0),
	&"side_ink": Color(0.141, 0.086, 0.251),
	&"side_muted": Color(0.369, 0.306, 0.502),
	&"side_accent": Color(0.427, 0.157, 0.851),
	&"side_selected": Color(0.914, 0.867, 1.0),
	&"title_start": Color(1, 1, 1),
	&"title_end": Color(1.0, 0.839, 0.941),
	&"on_button": Color(1, 1, 1),
	&"badge": Color(0.745, 0.071, 0.235),      # BE123C
	&"badge_ink": Color(1, 1, 1),
}

## IV: dark glass with neon borders over an intense rainbow gradient.
const DASHBOARD_IV: Dictionary[StringName, Color] = {
	&"card": Color(0.06, 0.02, 0.16, 0.42),
	&"line": Color(1, 1, 1, 0.55),
	&"ghost": Color(1, 1, 1, 0.35),
	&"ink": Color(1, 1, 1),
	&"ink_muted": Color(0.925, 0.886, 1.0),
	&"bg_ink": Color(1, 1, 1),
	&"positive": Color(0.361, 1.0, 0.659),     # 5CFFA8
	&"brand": Color(1.0, 0.894, 0.361),        # FFE45C
	&"logo_ink": Color(0.165, 0.043, 0.29),
	&"sidebar_line": Color(1, 1, 1, 0),
	&"side_ink": Color(1, 1, 1),
	&"side_muted": Color(0.98, 0.92, 1.0),
	&"side_accent": Color(1.0, 0.894, 0.361),
	&"side_selected": Color(0.1, 0.0, 0.2, 0.35),
	&"title_start": Color(1.0, 0.894, 0.361),
	&"title_end": Color(0.361, 0.949, 1.0),
	&"on_button": Color(1, 1, 1),
	&"badge": Color(1.0, 0.894, 0.361),
	&"badge_ink": Color(0.165, 0.043, 0.29),
}

# --- Fills, corners and decoration -------------------------------------------
# background / sidebar: gradient stops (one stop = plain). *_to: end of the fill
# (from the top left corner, in 0-1). radius: corners of cards. case_mix: how much a
# status card leans to the card color (1 = card, 0 = status color). button_end: end
# of the "Ver" button gradient (alpha 0 = plain). shadow: soft shadow of cards.
# case_glow: status cards glow with their own color. sparkles: drawn next to the title.
# badge: the "AI-Powered" badge is shown.
# line_gap: extra pixels between stacked texts (the terminal font has less air).

const LOOK_I: Dictionary = {
	"background": [Color(0.957, 0.961, 0.98)],  # F4F5FA
	"background_to": Vector2(1, 1),
	"sidebar": [Color(1, 1, 1)],
	"radius": 12,
	"case_mix": 0.85,
	"button_end": Color(0, 0, 0, 0),
	"shadow": Color(0, 0, 0, 0),
	"shadow_size": 0,
	"case_glow": false,
	"badge": false,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_II: Dictionary = {
	"background": [Color(0.055, 0.078, 0.125)],  # 0E1420
	"background_to": Vector2(1, 1),
	"sidebar": [Color(0.075, 0.106, 0.165)],     # 131B2A
	"radius": 4,
	"case_mix": 0.82,
	"button_end": Color(0, 0, 0, 0),
	"shadow": Color(0, 0, 0, 0),
	"shadow_size": 0,
	"case_glow": false,
	"badge": false,
	"sparkles": false,
	"line_gap": 4,
}

const LOOK_III: Dictionary = {
	"background": [Color(0.482, 0.247, 0.894), Color(0.643, 0.231, 0.788), Color(0.72, 0.16, 0.5)],
	"background_to": Vector2(1, 1),
	"sidebar": [Color(0.961, 0.941, 1.0)],
	"radius": 16,
	"case_mix": 0.85,
	"button_end": Color(0.655, 0.153, 0.459),    # A72775
	"shadow": Color(0.15, 0.03, 0.3, 0.3),
	"shadow_size": 8,
	"case_glow": false,
	"badge": true,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_IV: Dictionary = {
	"background": [Color(0.69, 0.09, 0.62), Color(0.416, 0.067, 0.796), Color(0.169, 0.231, 0.851),
		Color(0.039, 0.431, 0.541), Color(0.031, 0.471, 0.29)],
	"background_to": Vector2(1, 1),
	"sidebar": [Color(0.753, 0.082, 0.561), Color(0.478, 0.078, 0.761)],
	"radius": 20,
	"case_mix": 0.55,
	"button_end": Color(0.169, 0.231, 0.851),    # 2B3BD9
	"shadow": Color(0, 0, 0, 0),
	"shadow_size": 14,
	"case_glow": true,
	"badge": true,
	"sparkles": true,
	"line_gap": 0,
}

# --- Timing bar --------------------------------------------------------------
# The bar always sits on an opaque, dark dock: the dashboard never shows behind it.
# zone_edge: lines at both ends of the zone. hatch: diagonal stripes inside the zone,
# so the zone is not marked by color alone.

const TIMING_I: Dictionary[StringName, Color] = {
	&"track": Color(0.082, 0.082, 0.11),            # 15151C
	&"border": Color(0.788, 0.788, 0.827),          # C9C9D3
	&"zone": Color(0.298, 0.765, 0.353),            # 4CC35A
	&"zone_edge": Color(1, 1, 1),
	&"hatch": Color(0.118, 0.38, 0.153),
	&"indicator": Color(1, 1, 1),
	&"indicator_outline": Color(0.122, 0.098, 0.165),
	&"indicator_spent": Color(0.557, 0.533, 0.62),
	&"label": Color(1, 1, 1),
}

const TIMING_II: Dictionary[StringName, Color] = {
	&"track": Color(0.0, 0.016, 0.0),
	&"border": Color(0.29, 0.871, 0.502),           # 4ADE80
	&"zone": Color(0.133, 0.773, 0.369),            # 22C55E
	&"zone_edge": Color(0.91, 1.0, 0.91),
	&"hatch": Color(0.02, 0.29, 0.11),
	&"indicator": Color(0.91, 1.0, 0.91),
	&"indicator_outline": Color(0.0, 0.016, 0.0),
	&"indicator_spent": Color(0.42, 0.478, 0.431),
	&"label": Color(0.29, 0.871, 0.502),
}

const TIMING_III: Dictionary[StringName, Color] = {
	&"track": Color(0.078, 0.039, 0.149),           # 140A26
	&"border": Color(0.914, 0.847, 1.0),
	&"zone": Color(1.0, 0.776, 0.161),              # FFC629
	&"zone_edge": Color(1, 1, 1),
	&"hatch": Color(0.54, 0.384, 0.0),
	&"indicator": Color(1, 1, 1),
	&"indicator_outline": Color(0.078, 0.039, 0.149),
	&"indicator_spent": Color(0.557, 0.502, 0.659),
	&"label": Color(1, 1, 1),
}

const TIMING_IV: Dictionary[StringName, Color] = {
	&"track": Color(0.039, 0.012, 0.125),           # 0A0320
	&"border": Color(1.0, 0.31, 0.847),             # FF4FD8
	&"zone": Color(0.239, 1.0, 0.706),              # 3DFFB4
	&"zone_edge": Color(1, 1, 1),
	&"hatch": Color(0.04, 0.48, 0.32),
	&"indicator": Color(1, 1, 1),
	&"indicator_outline": Color(0.039, 0.012, 0.125),
	&"indicator_spent": Color(0.604, 0.549, 0.722),
	&"label": Color(1, 1, 1),
}

## Elucubration active: the whole bar is painted as valid, the same at every level,
## with the color of the elucubration bar of the HUD (theme palette, RUMINATION).
## hatch: darker violet stripes; label: lavender text on the dock.
const TIMING_ELUCUBRATION: Dictionary[StringName, Color] = {
	&"zone": Palette.RUMINATION,                    # A259F7, HUD bar "Elucubración"
	&"hatch": Color(0.33, 0.12, 0.6),               # 541F99
	&"label": Color(0.851, 0.757, 1.0),             # D9C1FF
	&"indicator_outline": Color(0.035, 0.02, 0.07),  # 090512
}

## Index = tool level 0-3 (I-IV). chrome: title bar stops, left to right. dock: plate
## under the timing bar and its top line (alpha 0 = none). mono: terminal font.
const LEVELS: Array[Dictionary] = [
	{
		"name": "Optical Studio con Copassanger",
		"chrome": [Color(0.161, 0.31, 0.6)],
		"dock": Color(0.106, 0.106, 0.141),
		"dock_line": Color(0, 0, 0, 0),
		"mono": false,
		"dashboard": DASHBOARD_I,
		"look": LOOK_I,
		"timing": TIMING_I,
	},
	{
		"name": "OpenVibe desde la terminal",
		"chrome": [Color(0.035, 0.047, 0.063)],
		"dock": Color(0.027, 0.039, 0.031),
		"dock_line": Color(0.247, 0.62, 0.38),
		"mono": true,
		"dashboard": DASHBOARD_II,
		"look": LOOK_II,
		"timing": TIMING_II,
	},
	{
		"name": "Vibex",
		"chrome": [Color(0.357, 0.169, 0.753), Color(0.643, 0.196, 0.604)],
		"dock": Color(0.133, 0.063, 0.247),
		"dock_line": Color(0.737, 0.6, 1.0),
		"mono": false,
		"dashboard": DASHBOARD_III,
		"look": LOOK_III,
		"timing": TIMING_III,
	},
	{
		"name": "Pointer con Clawd",
		"chrome": [Color(0.753, 0.082, 0.561), Color(0.416, 0.067, 0.796), Color(0.039, 0.431, 0.541)],
		"dock": Color(0.078, 0.024, 0.18),
		"dock_line": Color(0.361, 0.949, 1.0),
		"mono": false,
		"dashboard": DASHBOARD_IV,
		"look": LOOK_IV,
		"timing": TIMING_IV,
	},
]


## Background of a status card of [param color] (alpha = glass of the level).
static func case_fill(color: Color, colors: Dictionary[StringName, Color], look: Dictionary) -> Color:
	var card: Color = colors[&"card"]
	var fill: Color = color.lerp(Color(card, 1.0), look["case_mix"])
	fill.a = card.a
	return fill


## Gradient stops of the "Ver" button of a status card of [param color].
static func button_fill(color: Color, look: Dictionary) -> PackedColorArray:
	var start: Color = color.darkened(0.45)
	var end: Color = look["button_end"]
	return PackedColorArray([start]) if end.a <= 0.0 else PackedColorArray([start, end])
