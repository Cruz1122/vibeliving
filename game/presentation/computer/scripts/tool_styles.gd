extends RefCounted
## Look of each tool level (GDD 1.1.0 p. 14, table 10 and figure 2). The dashboard has
## the same parts and texts at every level.
## Team comment of 2/12 ("spam de colores", "mucho contraste"): the interface of the
## computer and the four dashboards use only the short palette of the theme (purple
## background and panels, one action green, TEXT and TEXT_MUTED). No extra accent color
## at any level. Each tool keeps one subtle identity of its own, not a color:
## I conventional (the base), II terminal font with square corners, III the
## "AI-Powered" badge (VIB-020) with rounder cards, IV the badge and drawn sparkles next
## to the title (over-generated look).
## The tools are fictional: no style copies the logo or the interface of a real product.
## Level I is also the contingency look (VIB-018).
## PROVISIONAL (R5: final palette). The test measures the contrast of every pair that
## carries information and that every color comes from the palette.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Contingency (manual work without a paid tool) uses the level I look.
const CONTINGENCY_LEVEL := 0

## Opaque charcoal panel of the palette (PANEL without its glass), for the plates that
## must hide what is behind them (title bar, dock).
const PANEL_OPAQUE := Color(Palette.PANEL, 1.0)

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

# --- Background, corners and the identity of each tool ------------------------
# background / sidebar: plain fills. radius: corners of cards. badge: the "AI-Powered"
# badge is shown. sparkles: drawn next to the title. line_gap: extra pixels between
# stacked texts (the terminal font has less air).

const LOOK_I: Dictionary = {
	"background": Palette.BACKGROUND,
	"sidebar": Palette.PANEL,
	"radius": 10,
	"badge": false,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_II: Dictionary = {
	"background": Palette.BACKGROUND,
	"sidebar": Palette.PANEL,
	"radius": 2,
	"badge": false,
	"sparkles": false,
	"line_gap": 4,
}

const LOOK_III: Dictionary = {
	"background": Palette.BACKGROUND,
	"sidebar": Palette.PANEL,
	"radius": 16,
	"badge": true,
	"sparkles": false,
	"line_gap": 0,
}

const LOOK_IV: Dictionary = {
	"background": Palette.BACKGROUND,
	"sidebar": Palette.PANEL,
	"radius": 16,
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
## hatch: darker violet diagonal stripes (only here: the normal zone is flat green).
## label: muted text on the dock.
const TIMING_ELUCUBRATION: Dictionary[StringName, Color] = {
	&"zone": Palette.RUMINATION,                    # A259F7, HUD bar "Elucubración"
	&"hatch": Color(0.33, 0.12, 0.6),               # 541F99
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
		"dashboard": DASHBOARD,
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
