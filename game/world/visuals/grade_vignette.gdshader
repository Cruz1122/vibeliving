shader_type canvas_item;
render_mode blend_mix, unshaded;

// Cheap screen-space grade: a single full-screen quad that darkens the edges and
// adds a faint warm lift near the top of the frame. It reads no screen texture, so
// it stays inside the GL Compatibility feature set and costs one transparent quad.

uniform vec4 edge_color : source_color = vec4(0.035, 0.025, 0.06, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.78, 0.55, 1.0);
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.22;
uniform float vignette_start : hint_range(0.2, 1.2) = 0.62;
uniform float vignette_end : hint_range(0.4, 1.6) = 1.3;
uniform float warm_strength : hint_range(0.0, 0.12) = 0.025;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float distance_from_center = length(centered * vec2(1.0, 0.92)) * 1.42;
	float vignette = smoothstep(vignette_start, vignette_end, distance_from_center);
	float warm = smoothstep(0.35, 0.0, UV.y) * warm_strength;
	float alpha = clamp(vignette * vignette_strength + warm, 0.0, 0.65);
	vec3 tint = mix(edge_color.rgb, warm_color.rgb, warm / max(alpha, 0.0001));
	COLOR = vec4(tint, alpha);
}
