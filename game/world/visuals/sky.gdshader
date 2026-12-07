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

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.14;
uniform int weather_type = 0;
uniform vec2 cloud_offset = vec2(0.0);
uniform vec3 cloud_tint : source_color = vec3(0.91, 0.95, 1.0);
uniform int cloud_layer_count : hint_range(1, 3) = 3;
uniform bool cloud_detail = false;
uniform int ray_taps : hint_range(0, 6) = 5;
uniform int event_kind = 0;
uniform float event_energy : hint_range(0.0, 1.0) = 0.0;
uniform float event_progress : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_energy : hint_range(0.0, 1.0) = 0.0;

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
// Cells are cut in 3D from the unit direction instead of an equirectangular
// (atan, asin) map: that map pinches every cell to a sliver near the zenith,
// which is the part of the sky the player sees most. A star sits at a random
// point inside its cell, kept far enough from the faces that a single cell
// lookup never clips it.
float star_layer(vec3 dir, float cells, float radius, float threshold, float seed) {
	vec3 p = dir * cells;
	vec3 cell = floor(p);
	vec3 h = hash32(cell.xy + cell.z * 17.13 + seed);
	vec3 center = cell + 0.5 + (h - 0.5) * 0.3;
	float present = step(threshold, hash12(cell.yz + cell.x * 11.7 + seed));
	return (1.0 - smoothstep(0.0, radius, length(p - center))) * present;
}

void add_stars(inout vec3 color, vec3 dir) {
	float sky_mask = smoothstep(0.0, 0.12, dir.y);
	if (sky_mask <= 0.0) {
		return;
	}
	vec3 star_tint = vec3(0.82, 0.88, 1.0);
	float star_a = star_layer(dir, 140.0, 0.30, 0.985, 7.31);
	float star_b = star_layer(dir, 70.0, 0.30, 0.992, 19.7);
	color += star_tint * (star_a + star_b * 1.6) * star_energy * sky_mask;
}

vec2 sky_uv(vec3 dir) {
	return vec2(atan(dir.z, dir.x) * 0.15915494, asin(clamp(dir.y, -1.0, 1.0)) * 0.31830989);
}

float cloud_density(vec3 dir, float altitude, float scale, float threshold_bias) {
	if (dir.y <= 0.035) {
		return 0.0;
	}
	float ray_distance = max((altitude - POSITION.y) / max(dir.y, 0.035), 0.0);
	float plane_distance = min(ray_distance, 8000.0);
	vec3 plane_position = POSITION + dir * plane_distance;
	vec2 uv = plane_position.xz * scale + cloud_offset * scale;
	float noise_value = texture(cloud_noise, uv).r;
	if (cloud_detail) {
		noise_value = noise_value * 0.74 + texture(cloud_noise, uv * 2.1 + vec2(0.27, 0.61)).r * 0.26;
	}
	float threshold = 1.0 - cloud_coverage * 0.82 + threshold_bias;
	float softness = 0.10 + cloud_coverage * 0.04;
	float horizon_fade = smoothstep(0.035, 0.18, dir.y);
	float distance_fade = 1.0 - smoothstep(2600.0, 8000.0, ray_distance);
	return smoothstep(threshold - softness, threshold + softness, noise_value) * horizon_fade * distance_fade;
}

float segment_distance(vec2 point, vec2 start, vec2 finish) {
	vec2 segment = finish - start;
	float length_squared = max(dot(segment, segment), 0.000001);
	float along = clamp(dot(point - start, segment) / length_squared, 0.0, 1.0);
	return length(point - (start + segment * along));
}

void apply_clouds(inout vec3 color, vec3 dir, vec3 sun_dir) {
	float main_cloud = cloud_density(dir, 170.0, 0.00082, 0.0);
	float thin_cloud = 0.0;
	float tower_cloud = 0.0;
	if (cloud_layer_count > 1) {
		thin_cloud = cloud_density(dir, 620.0, 0.00032, 0.18);
	}
	if (cloud_layer_count > 2) {
		tower_cloud = cloud_density(dir, 78.0, 0.00155, -0.08);
	}

	float sunward = max(dot(dir, sun_dir), 0.0);
	float sun_scatter = 0.28 + 0.72 * pow(sunward, 0.38);
	vec3 lit_cloud = cloud_tint * sun_scatter;
	float dark_base_factor = weather_type == 4 ? 0.46 : 0.33;
	vec3 dark_base = cloud_tint * dark_base_factor;
	vec3 cloud_color = mix(dark_base, lit_cloud, smoothstep(0.06, 0.82, dir.y));
	float silver_lining = pow(sunward, 28.0) * 0.38;
	cloud_color += vec3(0.92, 0.86, 0.74) * silver_lining;
	float night_glow = 1.0 - smoothstep(-0.32, 0.10, sun_dir.y);
	float city_horizon_mask = 1.0 - smoothstep(0.10, 0.55, dir.y);
	float city_glow = night_glow * city_horizon_mask;
	float city_glow_strength = weather_type == 4 ? 1.35 : 0.32;
	vec3 city_glow_color = weather_type == 4 ? vec3(1.0, 0.38, 0.14) : vec3(0.52, 0.28, 0.14);
	cloud_color += city_glow_color * city_glow * city_glow_strength;
	cloud_color += vec3(0.28, 0.40, 0.68) * lightning_energy * city_horizon_mask * 0.60;

	float main_opacity = weather_type == 1 ? 0.66 : 0.84;
	color = mix(color, cloud_color, main_cloud * main_opacity);
	if (cloud_layer_count > 1) {
		vec3 cirrus_color = mix(cloud_color, cloud_tint * 1.08, 0.35 + sunward * 0.25);
		color = mix(color, cirrus_color, thin_cloud * 0.44);
	}
	if (cloud_layer_count > 2) {
		float tower_opacity = weather_type == 4 ? 0.68 : 0.78;
		color = mix(color, cloud_color * 0.78, tower_cloud * tower_opacity);
	}
}

void apply_signature_event(inout vec3 color, vec3 dir, vec3 sun_dir) {
	if (event_energy <= 0.001) {
		return;
	}
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	vec2 uv = sky_uv(dir);
	vec2 sun_uv = sky_uv(sun_dir);
	if (event_kind == 1) {
		vec3 horizontal_dir = normalize(vec3(dir.x, 0.0, dir.z));
		vec3 horizontal_sun = normalize(vec3(sun_dir.x, 0.0, sun_dir.z));
		float pillar = pow(max(dot(horizontal_dir, horizontal_sun), 0.0), 96.0) * smoothstep(0.0, 0.12, dir.y);
		color += vec3(1.0, 0.62, 0.34) * pillar * event_energy * 0.8;
	} else if (event_kind == 2) {
		float ring = 1.0 - smoothstep(0.004, 0.018, abs(sun_dot - 0.92718));
		color += vec3(0.38, 0.54, 0.78) * ring * event_energy * 0.48;
	} else if (event_kind == 3) {
		if (dir.y <= 0.025) {
			return;
		}
		float above_horizon = smoothstep(0.025, 0.12, dir.y);
		float rays = pow(sun_dot, 3.0) * above_horizon;
		float ray_texture = 1.0;
		if (ray_taps > 0) {
			ray_texture = 0.0;
			for (int tap = 0; tap < 6; tap++) {
				if (tap >= ray_taps) {
					break;
				}
				float fraction = float(tap + 1) / float(ray_taps + 1);
				float azimuth_delta = sun_uv.x - uv.x;
				azimuth_delta -= round(azimuth_delta);
				vec2 wrapped_ray_uv = vec2(uv.x + azimuth_delta * fraction, mix(uv.y, sun_uv.y, fraction));
				vec2 sample_uv = wrapped_ray_uv * vec2(3.0, 1.5) + cloud_offset * 0.0001;
				ray_texture += 0.72 + 0.28 * smoothstep(0.28, 0.78, texture(cloud_noise, sample_uv).r);
			}
			ray_texture /= float(ray_taps);
		}
		color += vec3(1.0, 0.48, 0.21) * rays * ray_texture * event_energy * 0.72;
	} else if (event_kind == 4) {
		float opening = pow(sun_dot, 44.0) * event_energy;
		color += vec3(1.0, 0.70, 0.38) * opening * 1.35;
	} else if (event_kind == 5) {
		float horizon_flash = 1.0 - smoothstep(0.07, 0.34, dir.y);
		float cloud_base_mask = smoothstep(0.28, 0.70, cloud_coverage);
		float in_cloud_flash = lightning_energy * horizon_flash * cloud_base_mask;
		color += vec3(0.18, 0.30, 0.56) * in_cloud_flash * 0.75;

		float bolt_jag = 0.0012 * sin(uv.y * 118.0 + cloud_offset.x * 0.001);
		bolt_jag += 0.0005 * sin(uv.y * 271.0 + cloud_offset.y * 0.001);
		float bolt_center = sun_uv.x + 0.16 + bolt_jag;
		float bolt_distance = abs(fract(uv.x - bolt_center + 0.5) - 0.5);
		float bolt = 1.0 - smoothstep(0.00045, 0.0016, bolt_distance);
		float bolt_height = smoothstep(0.002, 0.006, uv.y) * (1.0 - smoothstep(0.026, 0.035, uv.y));
		color += vec3(0.66, 0.82, 1.0) * in_cloud_flash * bolt * bolt_height * 0.48;
	} else if (event_kind == 6) {
		vec2 start = vec2(0.18 + event_progress * 0.62, 0.30 + 0.18 * sin(event_progress * 6.28318));
		vec2 finish = start + vec2(-0.045, 0.026);
		float meteor = 1.0 - smoothstep(0.001, 0.006, segment_distance(uv, start, finish));
		color += vec3(0.78, 0.88, 1.0) * meteor * event_energy * smoothstep(0.01, 0.08, dir.y) * 1.6;
	}
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	// pow(up, curve) with curve < 1 has an infinite slope at the horizon, which
	// reads as a hard seam. Easing it in over the first few degrees removes the
	// seam and leaves the authored gradient untouched above that.
	float t = pow(up, gradient_curve) * smoothstep(0.0, 0.08, up);
	vec3 color = mix(horizon_color, zenith_color, t);

	// Below the horizon the sky continues the horizon haze and only darkens
	// gently toward the ground tint, so a gap at the map edge never shows a
	// navy band.
	float down = clamp(-dir.y, 0.0, 1.0);
	color = mix(color, mix(horizon_color, ground_color, 0.35), smoothstep(0.0, 0.6, down));

	vec3 sun_dir = normalize(sun_direction);
	float sun_dot = clamp(dot(dir, sun_dir), 0.0, 1.0);
	float horizon_band = exp(-abs(dir.y) * 8.0 * horizon_glow);

	// Dawn and dusk: a warm band low on the sun side of the horizon.
	color += twilight_color * (twilight_energy * horizon_band * pow(sun_dot, 2.0));

	// Stars are sub-pixel detail; the 32 px radiance cubemap would smear them
	// into bright blocks, so only the full-resolution background draws them.
	if (!AT_CUBEMAP_PASS && star_energy > 0.001) {
		add_stars(color, dir);
	}

	// Clouds and transient signatures stay out of the radiance cubemap; the
	// reflections keep the existing cheap gradient while the visible sky carries
	// the authored daily weather.
	if (!AT_CUBEMAP_PASS) {
		apply_clouds(color, dir, sun_dir);
		apply_signature_event(color, dir, sun_dir);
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
