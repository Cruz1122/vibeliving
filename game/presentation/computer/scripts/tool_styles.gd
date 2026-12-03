extends RefCounted
## Look of each tool level (GDD table 10). [code]set_tool_level[/code] picks one; only
## colors and names change, never the dashboard content. Level I is also the
## contingency look (VIB-018). #141 gives levels II-IV their own dashboard colors: add
## a dictionary with the keys of DASHBOARD_I and point "dashboard" to it.

## Dashboard colors of level I (light and conventional, GDD figure 2).
const DASHBOARD_I: Dictionary[StringName, Color] = {
	&"background": Color(0.957, 0.961, 0.98),  # F4F5FA
	&"card": Color(1, 1, 1),
	&"line": Color(0.875, 0.886, 0.925),       # DFE2EC
	&"ghost": Color(0.8, 0.82, 0.88),
	&"ink": Color(0.122, 0.141, 0.204),        # 1F2434
	&"ink_muted": Color(0.36, 0.388, 0.475),
	&"positive": Color(0.07, 0.45, 0.2),
	&"brand": Color(0.153, 0.31, 0.62),        # 274F9E
	&"selected": Color(0.886, 0.914, 0.98),
	# Title gradient, left to right. Level I has a plain title.
	&"title_start": Color(0.122, 0.141, 0.204),
	&"title_end": Color(0.122, 0.141, 0.204),
}

## Index = tool level 0-3 (I-IV).
const LEVELS: Array[Dictionary] = [
	{"name": "Optical Studio con Copassanger", "bar": Color(0.161, 0.31, 0.6), "dashboard": DASHBOARD_I},
	{"name": "OpenVibe desde la terminal", "bar": Color(0.07, 0.07, 0.08), "dashboard": DASHBOARD_I},
	{"name": "Vibex", "bar": Color(0.357, 0.247, 0.769), "dashboard": DASHBOARD_I},
	{"name": "Pointer con Clawd", "bar": Color(0.63, 0.29, 0.18), "dashboard": DASHBOARD_I},
]
