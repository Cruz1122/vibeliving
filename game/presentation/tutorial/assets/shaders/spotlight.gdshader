shader_type canvas_item;
// Dims the screen except inside up to 6 rounded holes (the highlighted elements),
// like a Driver.js overlay (TUT-001). Drawn by tutorial_help.tscn only.

uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform vec4 dim_color : source_color = vec4(0.122, 0.098, 0.165, 0.35);
uniform int hole_count = 0;
uniform vec4 holes[6]; // x, y, width, height in pixels
uniform float radius = 14.0;
uniform float softness = 6.0;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size;
	float outside = 1.0;
	for (int i = 0; i < hole_count; i++) {
		vec4 h = holes[i];
		vec2 half_size = h.zw * 0.5;
		float r = min(radius, min(half_size.x, half_size.y));
		float d = rounded_box(p - (h.xy + half_size), half_size, r);
		outside = min(outside, smoothstep(0.0, softness, d));
	}
	COLOR = vec4(dim_color.rgb, dim_color.a * outside);
}
