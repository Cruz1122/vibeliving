shader_type canvas_item;
// Pill-shaped HUD bar: light border, dark track, fill revealed left to right.
// With use_gradient the gradient spans the bar and the fill uncovers it
// (dopamine rainbow). The script drives the animated uniforms so motion can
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
uniform float shimmer = 0.0;         // 0..1 moving shine + sparkles
uniform float glow = 0.0;            // 0..1 brightens the fill (stress pulse)

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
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
		float wave = sin(px.y * 0.45 + anim_time * 7.0 + u * 12.0) * wobble * 0.18;
		fill = texture(fill_gradient, vec2(fract(u - scroll_offset + wave), 0.5));
		float band = fract(u * 1.4 - anim_time * (0.6 + shimmer));
		float shine = pow(max(0.0, 1.0 - abs(band - 0.5) * 7.0), 2.0);
		float sparkle = step(1.0 - 0.05 * shimmer, hash(floor(px / 3.0) + floor(anim_time * 14.0)));
		fill.rgb += vec3(shine * 0.55 + sparkle * 0.8) * shimmer;
	}
	fill.rgb = mix(fill.rgb, vec3(1.0), glow * 0.35);
	col = mix(col, fill, fill_mask);
	COLOR = vec4(col.rgb, col.a * outer);
}
