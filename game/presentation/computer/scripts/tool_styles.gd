extends RefCounted
## Look of each tool level (GDD 1.1.0 p. 14, table 10 and figure 2). The dashboard has
## the same parts and texts at every level.
## Team comment of 2/12 ("spam de colores", "mucho contraste"): the interface of the
## computer and the four dashboards use only the short palette of the theme (purple
## background and panels, one action green, TEXT and TEXT_MUTED). No extra accent color
## at any level. Each tool keeps its background of GDD table 10 (VIB-020), made sober:
## I light, II dark, III a soft purple gradient, IV a deeper and more saturated one,
## only purples of the palette family. On top, one subtle identity that is not a color: II terminal font
## with square corners, III the "AI-Powered" badge with rounder cards, IV the badge and
## drawn sparkles next to the title (over-generated look). Cards, buttons and badges
## stay neutral at every level.
## The tools are fictional: no style copies the logo or the interface of a real product.
## Level I is also the contingency look (VIB-018).
## PROVISIONAL (R5: final palette). The test measures the contrast of every pair that
## carries information and that every color comes from the palette.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")

## Contingency (manual work without a paid tool) uses the level I look.
const CONTINGENCY_LEVEL := 0

## Opaque charcoal panel of the palette (PANEL without its glass), for the plates that
## must hide what is behind them (title bar, dock).
const PANEL_OPAQUE := Color(Palette.PANEL, 1.0)

# Sober surfaces of the level backgrounds, all in the purple family of the palette
# (the test checks hue and saturation): no rainbow, no magenta-cyan.
const LIGHT_BACKGROUND := Color(0.91, 0.894, 0.945)   # E8E4F1, level I
const LIGHT_PANEL := Color(0.976, 0.969, 0.992)       # F9F7FD, level I cards and sidebar
const PURPLE_SOFT := Color(0.27, 0.205, 0.38)         # 453461, end of the III gradient
const PURPLE_DEEP := Color(0.137, 0.102, 0.196)       # 231A32, start of the IV gradient
## T-534 (GDD-D2): the IV end stop is the most saturated surface, so decorative
## saturation rises strictly I < III < IV. Only this surface escalates: the timing bar,
## the cards and every text color stay identical at every level.
const PURPLE_BRIGHT := Color(0.36, 0.22, 0.60)        # 5C3899, end of the IV gradient
## Every color allowed besides the palette (palette test).
const SURFACES: Array[Color] = [LIGHT_BACKGROUND, LIGHT_PANEL, PURPLE_SOFT, PURPLE_DEEP, PURPLE_BRIGHT]

# --- Dashboard text and card colors ------------------------------------------
# Same at every level. card: cards, status cards and chips. line: their border. ghost:
# outline of a card not built yet. ink / ink_muted: text on cards. bg_ink: text right on
# the background. side_*: sidebar texts; side_selected: thin light border of the
# selected item (no fill). brand / logo_ink: the client logo. title_*: "Torre de
# control" (one color). button / on_button: the "Ver" pills of the status cards, not
# actions of the player, so neutral. badge / badge_ink: the "AI-Powered" badge.
const DASHBOARD: Dictionary[StringName, Color] = {
	&"card": Palette.PANEL,
	&"line": Palette.PANEL_BORDER,
	&"ghost": Palette.PANEL_BORDER,
	&"ink": Palette.TEXT,
	&"ink_muted": Palette.TEXT_MUTED,
	&"bg_ink": Palette.TEXT_MUTED,
	&"positive": Palette.ACCENT,
	&"brand": Palette.PANEL_BORDER,
	&"logo_ink": Palette.TEXT,
	&"sidebar_line": Palette.PANEL_BORDER,
	&"side_ink": Palette.TEXT,
	&"side_muted": Palette.TEXT_MUTED,
	&"side_accent": Palette.TEXT,
	&"side_selected": Palette.TEXT_MUTED,
	&"title_start": Palette.TEXT,
	&"title_end": Palette.TEXT,
	&"button": Palette.PANEL_BORDER,
	&"on_button": Palette.TEXT,
	&"badge": Palette.PANEL_BORDER,
	&"badge_ink": Palette.TEXT_MUTED,
}

## Level I: the same roles on a light surface, with dark text.
const DASHBOARD_LIGHT: Dictionary[StringName, Color] = {
	&"card": LIGHT_PANEL,
	&"line": Palette.TEXT_MUTED,
	&"ghost": Palette.TEXT_MUTED,
	&"ink": Palette.OUTLINE,
	&"ink_muted": Palette.PANEL_BORDER,
	&"bg_ink": Palette.PANEL_BORDER,
	&"positive": Palette.BUTTON_PRESSED,
	&"brand": Palette.PANEL_BORDER,
	&"logo_ink": Palette.TEXT,
	&"sidebar_line": Palette.TEXT_MUTED,
	&"side_ink": Palette.OUTLINE,
	&"side_muted": Palette.PANEL_BORDER,
	&"side_accent": Palette.OUTLINE,
	&"side_selected": Palette.PANEL_BORDER,
	&"title_start": Palette.OUTLINE,
	&"title_end": Palette.OUTLINE,
	&"button": Palette.PANEL_BORDER,
	&"on_button": Palette.TEXT,
	&"badge": Palette.PANEL_BORDER,
	&"badge_ink": Palette.TEXT_MUTED,
}

# --- Background, corners and the identity of each tool ------------------------
# background: gradient stops from the top left corner (one stop = plain). sidebar:
# plain fill. radius: corners of cards. badge: the "AI-Powered"
# badge is shown. sparkles: drawn next to the title. line_gap: extra pixels between
# stacked texts (the terminal font has less air).

const LOOK_I: Dictionary = {
	"background": [LIGHT_BACKGROUND],
	"sidebar": LIGHT_PANEL,
	"radius": UiTokens.RADIUS_M,
	"badge": false,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_II: Dictionary = {
	"background": [Palette.BACKGROUND],
	"sidebar": Palette.PANEL,
	"radius": 2,
	"badge": false,
	"sparkles": false,
	"line_gap": UiTokens.SPACE_1,
}

const LOOK_III: Dictionary = {
	"background": [Palette.BACKGROUND, PURPLE_SOFT],
	"sidebar": Palette.PANEL,
	"radius": UiTokens.RADIUS_L,
	"badge": true,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_IV: Dictionary = {
	"background": [PURPLE_DEEP, Palette.BACKGROUND, PURPLE_BRIGHT],
	"sidebar": Palette.PANEL,
	"radius": UiTokens.RADIUS_L,
	"badge": true,
	"sparkles": true,
	"line_gap": 0,
}

# --- Timing bar --------------------------------------------------------------
# Same at every level, like the bars of the HUD: it sits on an opaque, dark dock and
# the dashboard never shows behind it.
# zone: one flat green, the action green of the palette (comment of 2/12: no
# iridescence, no stripes, no gradient). zone_edge: lines at both ends of the zone, so
# the zone is not marked by color alone (and its label names it).
const TIMING: Dictionary[StringName, Color] = {
	&"track": Palette.TRACK,
	&"border": Palette.BAR_BORDER,
	&"zone": Palette.BUTTON,
	&"zone_edge": Palette.TEXT,
	&"indicator": Palette.TEXT,
	&"indicator_outline": Palette.OUTLINE,
	&"indicator_spent": Color(0.557, 0.533, 0.62),  # 8E889E, TEXT_MUTED dimmed
	&"label": Palette.TEXT,
}

## Elucubration active: the whole bar is painted as valid, the same at every level,
## with the color of the elucubration bar of the HUD (theme palette, RUMINATION).
## label: muted text on the dock.
const TIMING_ELUCUBRATION: Dictionary[StringName, Color] = {
	&"zone": Palette.RUMINATION,                    # A259F7, HUD bar "Elucubración"
	&"label": Palette.TEXT_MUTED,
	&"indicator_outline": Color(0.035, 0.02, 0.07),  # 090512
}

## Index = tool level 0-3 (I-IV). chrome: title bar. dock: plate under the timing bar
## and its top line. mono: terminal font.
const LEVELS: Array[Dictionary] = [
	{
		"name": "Optical Studio con Copassanger",
		"chrome": PANEL_OPAQUE,
		"dock": PANEL_OPAQUE,
		"dock_line": Palette.PANEL_BORDER,
		"mono": false,
		"dashboard": DASHBOARD_LIGHT,
		"look": LOOK_I,
		"timing": TIMING,
	},
	{
		"name": "OpenVibe desde la terminal",
		"chrome": PANEL_OPAQUE,
		"dock": PANEL_OPAQUE,
		"dock_line": Palette.PANEL_BORDER,
		"mono": true,
		"dashboard": DASHBOARD,
		"look": LOOK_II,
		"timing": TIMING,
	},
	{
		"name": "Vibex",
		"chrome": PANEL_OPAQUE,
		"dock": PANEL_OPAQUE,
		"dock_line": Palette.PANEL_BORDER,
		"mono": false,
		"dashboard": DASHBOARD,
		"look": LOOK_III,
		"timing": TIMING,
	},
	{
		"name": "Pointer con Clawd",
		"chrome": PANEL_OPAQUE,
		"dock": PANEL_OPAQUE,
		"dock_line": Palette.PANEL_BORDER,
		"mono": false,
		"dashboard": DASHBOARD,
		"look": LOOK_IV,
		"timing": TIMING,
	},
]
