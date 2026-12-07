shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Procedural lawn for the large ground/hill surfaces. A StandardMaterial noise
// texture averages to a flat green at distance; this world-space pattern keeps
// broad patches and fine blade streaks readable from the far side of the map.

uniform vec4 deep_color : source_color = vec4(0.08, 0.25, 0.06, 1.0);
uniform vec4 mid_color : source_color = vec4(0.22, 0.46, 0.13, 1.0);
uniform vec4 tip_color : source_color = vec4(0.38, 0.64, 0.22, 1.0);
uniform float pattern_scale : hint_range(0.05, 2.0) = 0.38;
uniform float dry_amount : hint_range(0.0, 1.0) = 0.10;

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash12(cell);
	float b = hash12(cell + vec2(1.0, 0.0));
	float c = hash12(cell + vec2(0.0, 1.0));
	float d = hash12(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

float fbm(vec2 p) {
	return value_noise(p) * 0.62 + value_noise(p * 2.13 + 7.1) * 0.26 + value_noise(p * 4.37 - 3.7) * 0.12;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * pattern_scale;
	float broad = fbm(p * 0.72);
	float fine = fbm(p * 3.1 + 11.0);
	float stroke = sin((p.x + p.y * 0.61) * 26.0 + fine * 7.0) * 0.5 + 0.5;
	float blades = smoothstep(0.58, 0.9, stroke) * 0.16;

	vec3 color = mix(deep_color.rgb, mid_color.rgb, broad);
	color = mix(color, tip_color.rgb, fine * 0.30 + blades);
	vec3 dry = vec3(0.46, 0.43, 0.18);
	color = mix(color, dry, dry_amount * smoothstep(0.55, 1.0, broad));

	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
