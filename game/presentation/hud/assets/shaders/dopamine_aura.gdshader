shader_type canvas_item;
// Full-screen "mystical lucidity" effect for high dopamine. It reads the
// screen behind it, then:
//  1. boosts saturation so the world looks more vivid;
//  2. splits red/blue slightly toward the edges (dreamy chromatic aberration);
//  3. draws a cool iridescent aurora flowing around the screen border;
//  4. sends comets of iridescent light running around the screen border;
//  5. breathes slowly (driven by the script).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D aura_gradient : source_color, repeat_enable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float anim_time = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float saturation_boost : hint_range(0.0, 2.0) = 0.4;
uniform float chromatic_px = 4.0;
uniform float aura_speed = 0.05;
// Comets running around the border (phase advanced by the script, in laps).
uniform float comet_phase = 0.0;
uniform int comet_count : hint_range(0, 6) = 2;
uniform float comet_tail = 0.12;   // tail length, as a fraction of one lap
uniform float comet_width = 0.06;  // how far the light reaches into the screen
uniform float comet_glow = 1.0;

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

	vec2 dir = normalize(p + vec2(1e-5)) * chromatic_px * strength * edge * SCREEN_PIXEL_SIZE;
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

	// Half paint, half light: the aurora tints the world and also glows over it.
	vec3 col = mix(scene, aura, alpha * 0.6) + aura * alpha * 0.45;

	// Comets: bright head with a fading tail; thicker near the head.
	float s_n = perimeter_coord(UV);
	vec3 comets = vec3(0.0);
	for (int k = 0; k < comet_count; k++) {
		float head = fract(comet_phase + float(k) / float(max(comet_count, 1)));
		float behind = fract(head - s_n);
		float ahead = 1.0 - behind;
		float trail = behind < 0.5 ? exp(-behind / max(comet_tail, 0.001)) : exp(-ahead / 0.004);
		float reach = comet_width * (0.35 + 0.65 * trail);
		float band = 1.0 - smoothstep(0.0, reach, border_d);
		vec3 hue = texture(aura_gradient, vec2(fract(s_n * 2.0 + anim_time * 0.1), 0.5)).rgb;
		float core = exp(-behind / 0.008) * (1.0 - smoothstep(0.0, reach * 0.5, border_d));
		comets += (hue * trail * band + vec3(0.9, 0.95, 1.0) * core) * comet_glow;
	}
	col += comets * strength;
	col += vec3(0.04, 0.05, 0.09) * strength * (0.5 + 0.5 * breath);
	COLOR = vec4(col, 1.0);
}
