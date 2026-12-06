shader_type sky;

// Gradient sky, sun disk, moon and stars for the shared VibeLiving profile.
//
// day_night_cycle.gd writes every uniform from the continuous game hour, so the
// shader only interpolates colors. It never reads TIME, so a uniform change
// dirties the 32 px radiance cubemap at the cycle's 2 Hz rate instead of
// rebuilding it every frame. Ambient light comes from a color; reflections use
// this sky.
//
// The sky is drawn in linear HDR and tonemapped by the profile environment.

uniform vec3 zenith_color : source_color = vec3(0.10, 0.30, 0.68);
uniform vec3 horizon_color : source_color = vec3(0.60, 0.76, 0.94);
uniform vec3 ground_color : source_color = vec3(0.2, 0.18, 0.22);
uniform float gradient_curve : hint_range(0.05, 1.5) = 0.3;

uniform vec3 sun_direction = vec3(0.0, 1.0, 0.38);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.84);
uniform float sun_energy : hint_range(0.0, 4.0) = 1.0;

uniform vec3 moon_direction = vec3(0.0, -1.0, 0.42);
uniform vec3 moon_color : source_color = vec3(0.92, 0.95, 1.0);
uniform float moon_energy : hint_range(0.0, 2.0) = 0.0;
uniform float moon_phase : hint_range(0.0, 1.0) = 0.32;

uniform float star_energy : hint_range(0.0, 2.0) = 0.0;

uniform vec3 twilight_color : source_color = vec3(1.0, 0.42, 0.18);
uniform float twilight_energy : hint_range(0.0, 2.0) = 0.0;
uniform float horizon_glow : hint_range(0.0, 2.0) = 1.0;

// Cheap 2D hash. Deterministic, so stars keep their place on every rebuild.
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash32(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yzz) * p3.zyx);
}

// Two star layers: many faint dots and a sparse set of brighter ones.
void add_stars(inout vec3 color, vec3 dir) {
	float sky_mask = smoothstep(0.0, 0.12, dir.y);
	if (sky_mask <= 0.0) {
		return;
	}
	vec3 star_tint = vec3(0.82, 0.88, 1.0);
	vec2 sky_uv = vec2(atan(dir.z, dir.x) * 0.15915494, asin(clamp(dir.y, -1.0, 1.0)) * 0.31830989);

	vec2 uv_a = sky_uv * 240.0;
	vec2 cell_a = floor(uv_a);
	vec2 offset_a = hash32(cell_a).xy - 0.5;
	vec2 local_a = fract(uv_a) - 0.5 - offset_a * 0.62;
	float star_a = (1.0 - smoothstep(0.0, 0.11, length(local_a))) * step(0.984, hash12(cell_a + 7.31));

	vec2 uv_b = sky_uv * 96.0;
	vec2 cell_b = floor(uv_b);
	vec2 offset_b = hash32(cell_b + 13.7).xy - 0.5;
	vec2 local_b = fract(uv_b) - 0.5 - offset_b * 0.55;
	float star_b = (1.0 - smoothstep(0.0, 0.07, length(local_b))) * step(0.991, hash12(cell_b + 19.7));

	color += star_tint * (star_a + star_b * 1.6) * star_energy * sky_mask;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(horizon_color, zenith_color, pow(up, gradient_curve));

	// Below the horizon the gradient falls into a dark ground band. Geometry
	// covers most of it, but it fills gaps at the map edges.
	float down = clamp(-dir.y, 0.0, 1.0);
	color = mix(color, ground_color, smoothstep(0.0, 0.45, down));

	vec3 sun_dir = normalize(sun_direction);
	float sun_dot = clamp(dot(dir, sun_dir), 0.0, 1.0);
	float horizon_band = exp(-abs(dir.y) * 8.0 * horizon_glow);

	// Dawn and dusk: a warm band low on the sun side of the horizon.
	color += twilight_color * (twilight_energy * horizon_band * pow(sun_dot, 2.0));

	if (star_energy > 0.001) {
		add_stars(color, dir);
	}

	// Sun disk plus a tight halo. It disappears once the sun is below the
	// horizon so the night sky does not keep a bright dot. The dot-product test
	// keeps the expensive pow() off the rest of the sky.
	if (sun_energy > 0.001 && sun_dir.y > -0.12 && sun_dot > 0.85) {
		float disk = smoothstep(0.99972, 0.99993, sun_dot);
		float halo = pow(sun_dot, 420.0);
		color += sun_color * (disk * 7.0 + halo * 0.55) * sun_energy;
	}

	// Moon disk. The phase shadow is a second offset disk, so the moon reads as
	// a crescent instead of a flat white circle.
	if (moon_energy > 0.001 && moon_direction.y > -0.2) {
		vec3 moon_dir = normalize(moon_direction);
		float moon_dot = clamp(dot(dir, moon_dir), 0.0, 1.0);
		float disk = smoothstep(0.99962, 0.99994, moon_dot);
		if (disk > 0.0) {
			vec3 moon_right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
			vec3 moon_up = cross(moon_dir, moon_right);
			vec2 local = vec2(dot(dir, moon_right), dot(dir, moon_up)) / 0.014;
			float lit = smoothstep(0.2, 1.15, length(local - vec2(moon_phase * 1.5 - 0.75, 0.0)));
			vec3 lunar = moon_color * mix(0.18, 1.0, lit);
			color += lunar * (disk * 4.0 * moon_energy);
		}
	}

	COLOR = color;
}
