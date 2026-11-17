shader_type canvas_item;
// Full-screen stress tint: a uniform red cast plus a stronger red glow toward
// the screen edges (GCD mockup at 100 % stress).

uniform vec4 tint_color : source_color = vec4(0.941, 0.227, 0.227, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.22;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float edge = smoothstep(0.45, 1.05, length(p));
	COLOR = vec4(tint_color.rgb, clamp(base_alpha + edge * edge_alpha, 0.0, 1.0));
}
