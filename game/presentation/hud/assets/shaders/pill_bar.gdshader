shader_type canvas_item;
// Pill-shaped HUD bar: light border, dark track, fill revealed left to right.
// With use_gradient the gradient spans the bar and the fill uncovers it
// (dopamine iridescence). The script drives the animated uniforms so motion can
// be tuned or frozen from HudStyle.

uniform float value : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.18, 0.5, 0.93, 1.0);
uniform bool use_gradient = false;
uniform sampler2D fill_gradient : source_color, repeat_enable, filter_linear;
uniform vec4 track_color : source_color = vec4(0.082, 0.082, 0.11, 1.0);
uniform vec4 border_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float border_px = 2.0;
uniform float inset_px = 2.0;
uniform vec2 rect_size = vec2(280.0, 34.0);

// Animation (set every frame by hud_bar_row.gd).
uniform float anim_time = 0.0;
uniform float scroll_offset = 0.0;   // rainbow scroll, in gradient lengths
uniform float wobble = 0.0;          // 0..1 wave distortion of the rainbow
uniform float shimmer = 0.0;         // 0..1 soft aurora veil + pearly sheen
uniform float glow = 0.0;            // 0..1 brightens the fill (stress pulse)

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 center = rect_size * 0.5;
	float radius = rect_size.y * 0.5;

	float outer_d = sd_round_box(px - center, center, radius);
	float outer = 1.0 - smoothstep(-1.0, 0.0, outer_d);
	float inside_border = 1.0 - smoothstep(-1.0, 0.0, outer_d + border_px);
	vec4 col = mix(border_color, track_color, inside_border);

	float pad = border_px + inset_px;
	float fill_d = sd_round_box(px - center, center - vec2(pad), max(radius - pad, 0.0));
	float fill_width = rect_size.x - 2.0 * pad;
	float fill_end = pad + value * fill_width;
	float fill_mask = (1.0 - smoothstep(-1.0, 0.0, fill_d)) * (1.0 - smoothstep(fill_end - 1.0, fill_end, px.x));
	fill_mask *= step(0.0001, value);

	float u = (px.x - pad) / fill_width;
	vec4 fill = fill_color;
	if (use_gradient) {
		// Two drifting layers of the cool gradient blend into each other, like
		// light on a soap film; a slow aurora veil and a pearly top sheen glow over it.
		float wave = sin(px.y * 0.3 + anim_time * 2.5 + u * 8.0) * wobble * 0.12;
		float u1 = u - scroll_offset + wave;
		vec4 layer_a = texture(fill_gradient, vec2(fract(u1), 0.5));
		vec4 layer_b = texture(fill_gradient, vec2(fract(u1 * 0.5 + anim_time * 0.07 + 0.33), 0.5));
		fill = mix(layer_a, layer_b, 0.35 + 0.25 * sin(anim_time * 0.9 + u * 5.0));
		float aurora = 0.5 + 0.5 * sin(u * 7.5 - anim_time * 1.3 + sin(px.y * 0.2 + anim_time) * 0.8);
		fill.rgb += vec3(0.75, 0.85, 1.0) * smoothstep(0.55, 1.0, aurora) * shimmer * 0.3;
		float vy = (px.y - pad) / max(rect_size.y - 2.0 * pad, 1.0);
		float sheen = pow(max(0.0, 1.0 - abs(vy - 0.3) * 2.5), 3.0);
		fill.rgb += vec3(0.85, 0.9, 1.0) * sheen * (0.12 + 0.2 * shimmer);
	}
	fill.rgb = mix(fill.rgb, vec3(1.0), glow * 0.35);
	col = mix(col, fill, fill_mask);
	COLOR = vec4(col.rgb, col.a * outer);
}
