shader_type canvas_item;
// Paints a Label green from left to right without touching its dark outline or
// shadow. `fill` is the task progress (0..1); `text_width` is the label width.
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 done_color : source_color = vec4(0.408, 0.835, 0.459, 1.0);
uniform vec2 rect_position = vec2(0.0);
uniform float rect_width = 1.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	// The glyph core is light; the outline and shadow stay dark and untouched.
	float glyph = step(0.55, max(base.r, max(base.g, base.b)));
	float local_x = FRAGCOORD.x - rect_position.x;
	float threshold = fill * rect_width;
	float wet = 1.0 - smoothstep(threshold - 1.5, threshold + 1.5, local_x);
	vec3 mixed = mix(base.rgb, done_color.rgb, wet * glyph);
	COLOR = vec4(mixed, base.a);
}
