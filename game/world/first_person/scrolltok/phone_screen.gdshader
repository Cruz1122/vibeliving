shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D video_frame : source_color, filter_nearest, repeat_disable;
uniform float slide = 0.0;

void fragment() {
	vec2 uv = UV + vec2(0.0, slide);
	ALBEDO = (uv.y >= 0.0 && uv.y <= 1.0) ? texture(video_frame, uv).rgb : vec3(0.01);
}
