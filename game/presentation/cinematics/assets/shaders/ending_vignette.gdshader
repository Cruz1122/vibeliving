shader_type canvas_item;
// Soft purple vignette over the 3D sets of the ending, like the title menu's,
// a bit lighter in the center so the scene reads and the texts pop.

uniform vec4 tint : source_color = vec4(0.07, 0.04, 0.13, 1.0);
uniform float inner = 0.4;
uniform float outer = 1.0;
uniform float strength = 0.6;
uniform float center_dim = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	p.x *= 1.6;
	float d = length(p) * 1.4;
	float edge = smoothstep(inner, outer, d);
	COLOR = vec4(tint.rgb, clamp(center_dim + edge * strength, 0.0, 1.0));
}
