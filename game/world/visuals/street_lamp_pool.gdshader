shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;

// Soft pool under a street lamp. Additive so the disc stays readable on the
// dark asphalt even when the compatibility renderer is already spending its
// light budget on the sun and the moon.

uniform vec4 pool_color : source_color = vec4(1.0, 0.68, 0.32, 1.0);
uniform float pool_energy : hint_range(0.0, 3.0) = 0.38;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float radius = length(centered) * 2.0;
	float core = exp(-radius * radius * 2.6);
	float wide = pow(max(1.0 - radius, 0.0), 1.7);
	float falloff = core * 0.7 + wide * 0.5;
	ALBEDO = pool_color.rgb;
	ALPHA = pool_color.a * falloff * pool_energy;
}
