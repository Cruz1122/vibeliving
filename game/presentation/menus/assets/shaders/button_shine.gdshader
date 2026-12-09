shader_type canvas_item;
// Diagonal light band that sweeps across the start button, masked to the button's
// figure (a rounded rectangle, or the straight cut corners of the glass buttons) so it
// never spills outside the button corners.

uniform float progress = -1.0;      // band position 0..1 (outside = hidden)
uniform float band_width = 0.12;
uniform float intensity = 0.45;
uniform float corner_radius = 22.0; // pixels
uniform vec2 rect_size = vec2(700.0, 108.0);
uniform bool cut_corners = false;   // straight cuts (octagon / chevron) instead of arcs

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cut_box(vec2 p, vec2 half_size, float r) {
	r = min(r, min(half_size.x, half_size.y));
	vec2 q = abs(p) - half_size;
	float box = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float cut = (q.x + q.y + r) * 0.70710678;
	return max(box, cut);
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 p = px - rect_size * 0.5;
	float d = cut_corners ? cut_box(p, rect_size * 0.5, corner_radius) : rounded_box(p, rect_size * 0.5, corner_radius);
	float inside = 1.0 - smoothstep(-1.0, 1.0, d);
	float x = UV.x + (UV.y - 0.5) * 0.35;  // slant
	float band = 1.0 - smoothstep(0.0, band_width, abs(x - progress));
	COLOR = vec4(1.0, 1.0, 1.0, band * intensity * inside);
}
