shader_type spatial;
// Single poop decal for the tier-3 lid. The authored print is a black mark on
// a flat gray card: map the card to the lid titanium so only one poop and its
// flies remain visible, instead of the tiled print.
render_mode cull_disabled;

uniform sampler2D logo : source_color, filter_linear, repeat_disable;
uniform vec3 lid_color : source_color = vec3(0.36, 0.384, 0.40);
uniform vec4 mark_color : source_color = vec4(0.05, 0.05, 0.06, 1.0);

void fragment() {
	vec4 c = texture(logo, UV);
	float mark = 1.0 - smoothstep(0.20, 0.45, c.r);
	ALBEDO = mix(lid_color, mark_color.rgb, mark);
	ROUGHNESS = 0.4;
	METALLIC = 0.65;
}
