shader_type canvas_item;
// Softly upscaled pixel art (like the team mockup): each source pixel keeps a flat
// center, and only a band at its edges blends with the neighbour. softness 0 =
// hard Nearest pixels, 1 = full bilinear blur. Use with a LINEAR texture filter.

uniform vec2 source_size = vec2(240.0, 40.0);
uniform float softness : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 px = UV * source_size;
	vec2 cell = floor(px);
	vec2 f = px - cell - 0.5;
	vec2 blend = clamp(f / max(softness, 0.001), -0.5, 0.5);
	COLOR = texture(TEXTURE, (cell + 0.5 + blend) / source_size);
}
