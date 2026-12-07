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

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	// pow(up, curve) with curve < 1 has an infinite slope at the horizon, which
	// reads as a hard seam. Squaring through smoothstep flattens the slope at 0
	// while keeping the same fast rise a little above it.
	float t = pow(smoothstep(0.0, 1.0, up), gradient_curve * 2.0);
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

	// Stars, sun and moon are sub-pixel detail. The 32 px radiance cubemap that
	// feeds reflections would smear them into bright blocks, so only the
	// full-resolution background draws them.
	if (!AT_CUBEMAP_PASS) {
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
	}

	COLOR = color;
}
