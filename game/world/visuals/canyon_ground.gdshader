shader_type spatial;
render_mode cull_disabled;

uniform vec4 deep_color : source_color = vec4(0.08, 0.25, 0.06, 1.0);
uniform vec4 mid_color : source_color = vec4(0.22, 0.46, 0.13, 1.0);
uniform vec4 tip_color : source_color = vec4(0.38, 0.64, 0.22, 1.0);
uniform vec4 rock_shadow_color : source_color = vec4(0.42, 0.35, 0.27, 1.0);
uniform vec4 rock_light_color : source_color = vec4(0.68, 0.56, 0.42, 1.0);
uniform float pattern_scale : hint_range(0.05, 2.0) = 0.38;
uniform float dry_amount : hint_range(0.0, 1.0) = 0.10;

varying vec3 world_position;
varying vec3 world_normal;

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
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 surface_normal = normalize(world_normal);
	if (!FRONT_FACING) {
		surface_normal = -surface_normal;
	}

	if (COLOR.a < 0.1) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.96;
		SPECULAR = 0.12;
	} else if (COLOR.a < 0.5) {
		ALBEDO = COLOR.rgb;
		float distant_mesa = smoothstep(0.24, 0.34, COLOR.a);
		EMISSION = COLOR.rgb * mix(0.10, 0.24, distant_mesa);
		ROUGHNESS = 0.98;
		SPECULAR = 0.06;
	} else {
		vec2 p = world_position.xz * pattern_scale;
		float broad = fbm(p * 0.72);
		float fine = fbm(p * 3.1 + 11.0);
		float stroke = sin((p.x + p.y * 0.61) * 26.0 + fine * 7.0) * 0.5 + 0.5;
		float blades = smoothstep(0.58, 0.9, stroke) * 0.16;
		float slope = 1.0 - clamp(surface_normal.y, 0.0, 1.0);
		float rock_mix = smoothstep(0.30 + broad * 0.05, 0.62 + broad * 0.05, slope);
		float summit_grass = clamp(COLOR.g, 0.0, 1.0);
		float outcrop_noise = fbm(p * 0.86 + vec2(23.7, -9.4));
		float outcrop = smoothstep(0.54, 0.72, outcrop_noise) * smoothstep(0.08, 0.24, slope) * 0.58;
		rock_mix = max(rock_mix, outcrop);

		vec3 grass = mix(deep_color.rgb, mid_color.rgb, broad);
		grass = mix(grass, tip_color.rgb, fine * 0.30 + blades);
		grass = mix(grass, vec3(0.46, 0.43, 0.18), dry_amount * smoothstep(0.55, 1.0, broad));
		grass = mix(grass, tip_color.rgb, summit_grass * 0.04);
		vec3 rock = mix(rock_shadow_color.rgb, rock_light_color.rgb, fbm(p * 1.35 + 17.0));
		rock = mix(rock, rock_light_color.rgb, fine * 0.18);
		float strata_signal = sin((world_position.y + broad * 3.0 + fine * 1.4) * 0.72) * 0.5 + 0.5;
		float strata = smoothstep(0.82, 0.96, strata_signal);
		rock = mix(rock, rock_shadow_color.rgb * 0.72, strata * 0.45);
		vec3 terrain = mix(grass, rock, rock_mix);
		ALBEDO = terrain * mix(1.0, COLOR.r, rock_mix);
		EMISSION = rock * rock_mix * 0.06 * COLOR.r;
		ROUGHNESS = 0.96;
		SPECULAR = 0.12;
	}
}
