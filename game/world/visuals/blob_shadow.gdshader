shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix, shadows_disabled;

// Soft contact blob used for props whose real shadow costs more than it reads.
// It is a flat unshaded quad, so it adds no lighting math and no shadow pass.

uniform vec4 shadow_color : source_color = vec4(0.03, 0.02, 0.05, 0.5);
uniform float softness : hint_range(0.05, 1.0) = 0.75;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float distance_to_edge = length(centered) * 2.0;
	float falloff = 1.0 - smoothstep(1.0 - softness, 1.0, distance_to_edge);
	ALBEDO = shadow_color.rgb;
	ALPHA = shadow_color.a * falloff;
}
