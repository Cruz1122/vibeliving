shader_type canvas_item;
// Full-screen sleepiness effect: dark blue cast, stronger at the edges (same
// shape as the stress tint), plus eyelids closing from the top and bottom.
// The band of the vibecoding timing bar (band_top..band_bottom, fraction of the
// screen height) stays readable: the lower eyelid never enters it and the cast
// is capped at band_max_alpha there (#179).

uniform vec4 tint_color : source_color = vec4(0.05, 0.11, 0.36, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.55;
// 0 = eyes open, 1 = eyes closed.
uniform float eyelid : hint_range(0.0, 1.0) = 0.0;
uniform float band_top : hint_range(0.0, 1.0) = 0.72;
uniform float band_bottom : hint_range(0.0, 1.0) = 0.94;
uniform float band_max_alpha : hint_range(0.0, 1.0) = 0.45;
// 1 while the vibecoding timing bar is on screen (computer open); 0 elsewhere.
uniform float band_active : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float edge = smoothstep(0.35, 1.05, length(p));
	float alpha = strength * (base_alpha + edge * edge_alpha);

	// Distance from the horizontal center line, bent so lids look curved.
	float d = abs(UV.y - 0.5) * 2.0 + pow(UV.x - 0.5, 2.0) * 0.6;
	float lid = smoothstep(1.0 - eyelid - 0.1, 1.0 - eyelid + 0.02, d) * step(0.001, eyelid);
	// While the timing bar is on screen the lower eyelid only lives below its band;
	// elsewhere both lids close toward the middle of the screen (fix 7/12).
	float below_band = smoothstep(band_bottom, band_bottom + 0.03, UV.y);
	lid *= mix(1.0, mix(1.0, below_band, band_active), step(0.5, UV.y));

	vec3 rgb = mix(tint_color.rgb, vec3(0.01, 0.02, 0.08), lid);
	float a = clamp(max(alpha, lid), 0.0, 1.0);
	float band = band_active * smoothstep(band_top - 0.03, band_top, UV.y) * (1.0 - below_band);
	COLOR = vec4(rgb, mix(a, min(a, band_max_alpha), band));
}
