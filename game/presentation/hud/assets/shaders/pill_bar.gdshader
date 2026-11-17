shader_type canvas_item;
// Pill-shaped HUD bar: light border, dark track, fill revealed left to right.
// With use_gradient the whole gradient spans the bar and the fill uncovers it
// (dopamine rainbow in the GCD mockup).

uniform float value : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.18, 0.5, 0.93, 1.0);
uniform bool use_gradient = false;
uniform sampler2D fill_gradient : source_color, repeat_disable, filter_linear;
uniform vec4 track_color : source_color = vec4(0.082, 0.082, 0.11, 1.0);
uniform vec4 border_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float border_px = 2.0;
uniform float inset_px = 2.0;
uniform vec2 rect_size = vec2(280.0, 34.0);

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

	vec4 fill = use_gradient ? texture(fill_gradient, vec2(clamp((px.x - pad) / fill_width, 0.0, 1.0), 0.5)) : fill_color;
	col = mix(col, fill, fill_mask);
	COLOR = vec4(col.rgb, col.a * outer);
}
