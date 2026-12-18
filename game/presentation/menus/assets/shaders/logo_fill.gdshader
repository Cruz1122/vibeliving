shader_type canvas_item;
// The title wordmark filling with colour like a liquid as the load advances
// (loading_fill_site.gd). Left of the wavy edge the logo keeps its colours; right
// of it the letter fills are a muted purple. The dark outline and extrusion stay
// dark. It also keeps the title's diagonal shine (same uniforms as
// logo_shine.gdshader, which title_logo.gd feeds every frame).

uniform float fill_x = -100000.0;  // edge of the filled part, canvas pixels
uniform float edge_wave = 10.0;    // height of the wavy edge, pixels
uniform float time = 0.0;
uniform vec3 sleep_dark : source_color = vec3(0.30, 0.27, 0.42);
uniform vec3 sleep_light : source_color = vec3(0.62, 0.58, 0.78);

uniform float sweep_x = -10000.0;
uniform float center_y = 0.0;
uniform float half_width = 60.0;
uniform float slant = 0.45;
uniform float intensity = 0.9;
uniform vec3 light_color : source_color = vec3(1.0, 1.0, 0.96);

varying vec2 local_pos;

void vertex() {
	local_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float edge = fill_x + edge_wave * sin(local_pos.y * 0.045 + time * 4.0)
		+ edge_wave * 0.5 * sin(local_pos.y * 0.11 - time * 6.0);
	float filled = smoothstep(edge + 3.0, edge - 3.0, local_pos.x);
	vec3 sleep = mix(sleep_dark, sleep_light, smoothstep(0.2, 0.9, lum));
	vec3 base = mix(sleep, COLOR.rgb, filled);
	float lit = smoothstep(0.35, 0.55, lum) * filled;
	float d = abs(local_pos.x + (local_pos.y - center_y) * slant - sweep_x);
	float core = 1.0 - smoothstep(half_width * 0.25, half_width, d);
	COLOR.rgb = mix(base, light_color, core * lit * intensity);
}
