shader_type spatial;
render_mode unshaded;
// Static dashboard of an employee's computer (diegetic_screens, superseded). The texture is
// painted once per tool level; only the progress bar changes, so no viewport redraws per frame.

uniform sampler2D dashboard : source_color, filter_linear, repeat_disable;
// Rectangle of the glass inside the mesh UV space: origin and size.
uniform vec2 uv_origin = vec2(0.0);
uniform vec2 uv_size = vec2(1.0);
// Progress bar area in texture space: x0, y0, x1, y1.
uniform vec4 bar_rect = vec4(0.26, 0.84, 0.95, 0.92);
uniform vec4 track_color : source_color = vec4(0.1, 0.1, 0.14, 1.0);
uniform vec4 fill_color : source_color = vec4(0.3, 0.8, 0.45, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = (UV - uv_origin) / uv_size;
	vec3 color = texture(dashboard, uv).rgb;
	if (uv.x >= bar_rect.x && uv.x <= bar_rect.z && uv.y >= bar_rect.y && uv.y <= bar_rect.w) {
		float along = (uv.x - bar_rect.x) / (bar_rect.z - bar_rect.x);
		color = along <= progress ? fill_color.rgb : track_color.rgb;
	}
	ALBEDO = color;
}
