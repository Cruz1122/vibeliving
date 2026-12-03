shader_type canvas_item;
// Full-screen "mystical lucidity" effect for high dopamine. It reads the
// screen behind it, then:
//  1. boosts saturation so the world looks more vivid;
//  2. splits red/blue slightly toward the edges (dreamy chromatic aberration);
//  3. draws a cool iridescent aurora flowing around the screen border;
//  4. rolls soft, blurred waves of iridescent light around the screen border;
//  5. breathes slowly (driven by the script).
// Inside the band of the vibecoding timing bar (band_top..band_bottom, fraction of
// the screen height) the aurora and the waves are capped at band_max_alpha and
// there is no red/blue split, so the bar stays readable (#179).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D aura_gradient : source_color, repeat_enable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float anim_time = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float saturation_boost : hint_range(0.0, 2.0) = 0.4;
uniform float chromatic_px = 4.0;
uniform float aura_speed = 0.05;
// Waves rolling around the border (phase advanced by the script, in laps).
uniform float wave_phase = 0.0;
uniform float wave_count = 3.0;      // wave crests around the whole border
uniform float wave_width = 0.14;     // how far a crest reaches into the screen
uniform float wave_softness = 0.85;  // 0 = crisp edge, 1 = very blurred
uniform float wave_glow = 0.8;
uniform float band_top : hint_range(0.0, 1.0) = 0.72;
uniform float band_bottom : hint_range(0.0, 1.0) = 0.94;
uniform float band_max_alpha : hint_range(0.0, 1.0) = 0.45;

// Position of a pixel along the screen border, 0..1 clockwise from the top-left
// corner, using aspect-corrected units (screen is 1.78 x 1).
float perimeter_coord(vec2 uv) {
	float w = 1.78;
	float h = 1.0;
	vec2 q = uv * vec2(w, h);
	float top = q.y;
	float right = w - q.x;
	float bottom = h - q.y;
	float left = q.x;
	float m = min(min(top, bottom), min(left, right));
	float s;
	if (m == top) {
		s = q.x;
	} else if (m == right) {
		s = w + q.y;
	} else if (m == bottom) {
		s = w + h + (w - q.x);
	} else {
		s = 2.0 * w + h + (h - q.y);
	}
	return s / (2.0 * (w + h));
}

vec3 saturate_color(vec3 c, float amount) {
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	return mix(vec3(luma), c, 1.0 + amount);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float r = length(p);
	float edge = smoothstep(0.45, 1.05, r);
	float band = smoothstep(band_top - 0.03, band_top, UV.y) * (1.0 - smoothstep(band_bottom, band_bottom + 0.03, UV.y));

	vec2 dir = normalize(p + vec2(1e-5)) * chromatic_px * strength * edge * (1.0 - band) * SCREEN_PIXEL_SIZE;
	vec3 scene;
	scene.r = texture(screen_tex, SCREEN_UV + dir).r;
	scene.g = texture(screen_tex, SCREEN_UV).g;
	scene.b = texture(screen_tex, SCREEN_UV - dir).b;
	scene = saturate_color(scene, saturation_boost * strength);

	float angle = atan(p.y, p.x) / 6.2832 + 0.5;
	float flow = angle + anim_time * aura_speed + sin(r * 6.0 - anim_time * 0.8) * 0.06;
	vec3 aura = texture(aura_gradient, vec2(fract(flow), 0.5)).rgb;
	float ribbons = 0.6 + 0.4 * sin(angle * 6.2832 * 3.0 + anim_time * 0.6 + r * 4.0);
	// Aurora hugs the whole border (rectangular distance), not only the corners.
	float border_d = min(min(UV.x, 1.0 - UV.x) * 1.78, min(UV.y, 1.0 - UV.y));
	float frame = pow(1.0 - smoothstep(0.0, 0.32 + 0.04 * sin(angle * 25.0 + anim_time), border_d), 1.6);
	float alpha = clamp(strength * max(frame, edge) * edge_alpha * ribbons * (0.75 + 0.25 * breath), 0.0, 1.0);
	alpha = mix(alpha, min(alpha, band_max_alpha), band);

	// Half paint, half light: the aurora tints the world and also glows over it.
	vec3 col = mix(scene, aura, alpha * 0.6) + aura * alpha * 0.45;

	// Waves: two sine swells travelling around the border at different speeds
	// make crests that grow, merge and fade like sea waves; a soft gaussian
	// falloff from the edge keeps them blurred, with no hard shape.
	float s_n = perimeter_coord(UV);
	float swell_a = 0.5 + 0.5 * sin(6.2832 * (s_n * wave_count - wave_phase));
	float swell_b = 0.5 + 0.5 * sin(6.2832 * (s_n * wave_count * 1.7 + wave_phase * 0.6) + 1.3);
	float swell = mix(swell_a, swell_a * swell_b + 0.3 * swell_b, 0.4);
	float reach = max(wave_width * (0.25 + 0.75 * swell), 0.002);
	float falloff = exp(-pow(border_d / reach, mix(2.5, 1.0, wave_softness)) * 2.5);
	float wave = falloff * (0.35 + 0.65 * swell) * wave_glow * strength;
	wave = mix(wave, min(wave, band_max_alpha), band);
	vec3 hue = texture(aura_gradient, vec2(fract(s_n * 1.5 + anim_time * 0.05), 0.5)).rgb;
	col = 1.0 - (1.0 - col) * (1.0 - clamp(hue * wave, 0.0, 1.0));  // screen blend: light, not paint
	col += vec3(0.04, 0.05, 0.09) * strength * (0.5 + 0.5 * breath);
	COLOR = vec4(col, 1.0);
}
