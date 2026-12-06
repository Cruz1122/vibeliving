shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D video_frame : source_color, filter_nearest, repeat_disable;
uniform float slide = 0.0;
// The viewmodel projection, set by viewmodel.gd. Same code BaseMaterial3D
// generates for use_fov_override and use_z_clip_scale, so the screen stays
// aligned with the phone body around it.
uniform float fov_override : hint_range(1.0, 179.0, 0.1) = 49.5;
uniform float z_clip_scale : hint_range(0.01, 1.0, 0.01) = 1.0;

void vertex() {
	Z_CLIP_SCALE = z_clip_scale;
	if (!IN_SHADOW_PASS) {
		float flip_y = sign(PROJECTION_MATRIX[1][1]);
		float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		float f = flip_y / tan(fov_override * PI / 360.0);
		PROJECTION_MATRIX[0][0] = f / aspect;
		PROJECTION_MATRIX[1][1] = f;
	}
}

void fragment() {
	vec2 uv = UV + vec2(0.0, slide);
	ALBEDO = (uv.y >= 0.0 && uv.y <= 1.0) ? texture(video_frame, uv).rgb : vec3(0.01);
}
