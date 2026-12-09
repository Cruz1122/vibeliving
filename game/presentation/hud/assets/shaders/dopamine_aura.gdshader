shader_type canvas_item;
render_mode blend_add, unshaded;
// Full-screen "mystical lucidity" border glow for high dopamine. It no longer
// reads the screen texture: the environment grade owns saturation/contrast, so
// this pass only adds the animated aurora and the rolling waves. That keeps one
// screen read out of the frame on GL Compatibility.

uniform sampler2D aura_gradient : source_color, repeat_enable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float anim_time = 0.0;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float aura_speed = 0.05;
uniform float wave_phase = 0.0;
uniform float wave_count = 3.0;
uniform float wave_width = 0.14;
uniform float wave_softness = 0.85;
uniform float wave_glow = 0.8;
uniform float band_top : hint_range(0.0, 1.0) = 0.72;
uniform float band_bottom : hint_range(0.0, 1.0) = 0.94;
uniform float band_max_alpha : hint_range(0.0, 1.0) = 0.45;
// 1 while the vibecoding timing bar is on screen (computer open); 0 elsewhere.
uniform float band_active : hint_range(0.0, 1.0) = 0.0;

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

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float r = length(p);
	float edge = smoothstep(0.45, 1.05, r);
	float band = band_active * smoothstep(band_top - 0.03, band_top, UV.y) * (1.0 - smoothstep(band_bottom, band_bottom + 0.03, UV.y));

	float angle = atan(p.y, p.x) / 6.2832 + 0.5;
	float flow = angle + anim_time * aura_speed + sin(r * 6.0 - anim_time * 0.8) * 0.06;
	vec3 aura = texture(aura_gradient, vec2(fract(flow), 0.5)).rgb;
	float ribbons = 0.6 + 0.4 * sin(angle * 6.2832 * 3.0 + anim_time * 0.6 + r * 4.0);
	float border_d = min(min(UV.x, 1.0 - UV.x) * 1.78, min(UV.y, 1.0 - UV.y));
	float frame = pow(1.0 - smoothstep(0.0, 0.32 + 0.04 * sin(angle * 25.0 + anim_time), border_d), 1.6);
	float alpha = clamp(strength * max(frame, edge) * edge_alpha * ribbons * (0.75 + 0.25 * breath), 0.0, 1.0) * 0.55;
	alpha = mix(alpha, min(alpha, band_max_alpha), band);

	float s_n = perimeter_coord(UV);
	float swell_a = 0.5 + 0.5 * sin(6.2832 * (s_n * wave_count - wave_phase));
	float swell_b = 0.5 + 0.5 * sin(6.2832 * (s_n * wave_count * 1.7 + wave_phase * 0.6) + 1.3);
	float swell = mix(swell_a, swell_a * swell_b + 0.3 * swell_b, 0.4);
	float reach = max(wave_width * (0.25 + 0.75 * swell), 0.002);
	float falloff = exp(-pow(border_d / reach, mix(2.5, 1.0, wave_softness)) * 2.5);
	float wave = falloff * (0.35 + 0.65 * swell) * wave_glow * strength * 0.55;
	wave = mix(wave, min(wave, band_max_alpha), band);
	vec3 hue = texture(aura_gradient, vec2(fract(s_n * 1.5 + anim_time * 0.05), 0.5)).rgb;
	float glow = clamp(alpha + wave, 0.0, 0.26);
	vec3 tint = mix(aura, hue, 0.35) * vec3(0.55, 0.65, 0.95);
	if (glow <= 0.001) {
		discard;
	}
	COLOR = vec4(tint * glow, 1.0);
}
