shader_type spatial;
render_mode unshaded;

uniform sampler2D wallpaper : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 fit_scale = vec2(1.0);

void fragment() {
	vec2 uv = (UV - 0.5) * fit_scale + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		ALBEDO = vec3(0.014, 0.008, 0.016);
	} else {
		ALBEDO = texture(wallpaper, uv).rgb;
	}
}
