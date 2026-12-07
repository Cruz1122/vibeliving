shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Warm halo that turns the already-emissive lamp heads into a readable accent
// at dusk. It is an additive quad with no lights and no glow pass, so the only
// cost is one transparent draw call for the whole batch.

uniform vec4 halo_color : source_color = vec4(1.0, 0.72, 0.38, 1.0);
uniform float halo_energy : hint_range(0.0, 2.0) = 0.55;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float distance_from_center = length(centered) * 2.0;
	float falloff = max(1.0 - distance_from_center, 0.0);
	falloff *= falloff;
	ALBEDO = halo_color.rgb;
	ALPHA = halo_color.a * falloff * halo_energy;
}
