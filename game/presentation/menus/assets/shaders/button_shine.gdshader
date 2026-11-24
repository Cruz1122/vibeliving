shader_type canvas_item;
// Diagonal light band that sweeps across the start button, masked to a rounded
// rectangle so it never spills outside the button corners.

uniform float progress = -1.0;      // band position 0..1 (outside = hidden)
uniform float band_width = 0.12;
uniform float intensity = 0.45;
uniform float corner_radius = 22.0; // pixels
uniform vec2 rect_size = vec2(700.0, 108.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float inside = 1.0 - smoothstep(-1.0, 1.0, rounded_box(px - rect_size * 0.5, rect_size * 0.5, corner_radius));
	float x = UV.x + (UV.y - 0.5) * 0.35;  // slant
	float band = 1.0 - smoothstep(0.0, band_width, abs(x - progress));
	COLOR = vec4(1.0, 1.0, 1.0, band * intensity * inside);
}
