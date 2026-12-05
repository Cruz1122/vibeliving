// Screen-space sun flash: a bright core, a soft halo and a thin horizontal
// streak, all positioned at the projected sun. The node drives `intensity` from
// view angle, sun energy and a physics occlusion ray, so the shader stays a
// pure radial falloff and never needs world state.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec2 sun_uv = vec2(0.5, 0.5);
uniform vec3 glare_color : source_color = vec3(1.0, 0.94, 0.82);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7777;

void fragment() {
	vec2 delta = (SCREEN_UV - sun_uv) * vec2(aspect, 1.0);
	float distance = length(delta);
	float core = 1.0 - smoothstep(0.0, 0.06, distance);
	float halo = pow(max(1.0 - distance * 1.05, 0.0), 3.0);
	float streak = exp(-abs(delta.y) * 70.0) * pow(max(1.0 - abs(delta.x) * 0.62, 0.0), 2.0);
	float glow = clamp(core * 1.45 + halo * 0.55 + streak * 0.42, 0.0, 1.6);
	float alpha = clamp(glow * intensity, 0.0, 1.0);
	COLOR = vec4(glare_color * alpha, alpha);
}
