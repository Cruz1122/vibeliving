shader_type spatial;
// Additive alien/cow emblem: the white mask supplies the logo shape and the
// black background contributes nothing, so the lid stays dark around it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform sampler2D logo : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(0.2, 1.0, 0.4, 1.0);
uniform float energy = 2.2;

void fragment() {
	float mask = texture(logo, UV).r;
	ALBEDO = tint.rgb * mask * energy;
	ALPHA = 1.0;
}
