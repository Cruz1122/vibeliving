shader_type canvas_item;
// Stress around the screen. It grows with stress:
// - edge_strength (0..1): a red glow creeping in from the screen edges, wider and
//   stronger as stress rises, throbbing with `pulse` (0..1).
// - full (0 or 1): at the stress threshold (100 % by default, GCD) the whole view
//   also gets a uniform red cast.

uniform vec4 tint_color : source_color = vec4(0.941, 0.227, 0.227, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float edge_strength : hint_range(0.0, 1.0) = 1.0;
uniform float full : hint_range(0.0, 1.0) = 1.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	// sqrt: the glow is already noticeable soon after it starts, then keeps growing.
	float s = max(sqrt(edge_strength), full);
	// The glow starts thin at the border and reaches further in as stress grows.
	float inner = mix(0.95, 0.42, s) - pulse * 0.06 * s;
	float edge = smoothstep(inner, 1.05, length(p));
	float alpha = full * base_alpha + edge * edge_alpha * s * (0.85 + 0.15 * pulse);
	COLOR = vec4(tint_color.rgb, clamp(alpha, 0.0, 1.0));
}
