shader_type canvas_item;
// Stress around the screen. It grows with stress:
// - edge_strength (0..1): a red glow creeping in from the screen edges, wider and
//   stronger as stress rises, throbbing with `pulse` (0..1).
// - full (0 or 1): at the stress threshold (100 % by default, GCD) the whole view
//   also gets a uniform red cast.
// Inside the band of the vibecoding timing bar (band_top..band_bottom, fraction of
// the screen height) the glow is capped at band_max_alpha, so the bar stays
// readable (#179).

uniform vec4 tint_color : source_color = vec4(0.941, 0.227, 0.227, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float edge_strength : hint_range(0.0, 1.0) = 1.0;
uniform float full : hint_range(0.0, 1.0) = 1.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float band_top : hint_range(0.0, 1.0) = 0.72;
uniform float band_bottom : hint_range(0.0, 1.0) = 0.94;
uniform float band_max_alpha : hint_range(0.0, 1.0) = 0.45;
// 1 while the vibecoding timing bar is on screen (computer open); 0 elsewhere.
uniform float band_active : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	// sqrt: the glow is already noticeable soon after it starts, then keeps growing.
	float s = max(sqrt(edge_strength), full);
	// The glow starts thin at the border and reaches further in as stress grows.
	float inner = mix(0.95, 0.42, s) - pulse * 0.06 * s;
	float edge = smoothstep(inner, 1.05, length(p));
	float alpha = clamp(full * base_alpha + edge * edge_alpha * s * (0.85 + 0.15 * pulse), 0.0, 1.0);
	float band = band_active * smoothstep(band_top - 0.03, band_top, UV.y) * (1.0 - smoothstep(band_bottom, band_bottom + 0.03, UV.y));
	COLOR = vec4(tint_color.rgb, mix(alpha, min(alpha, band_max_alpha), band));
}
