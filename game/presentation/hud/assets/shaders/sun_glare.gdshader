// Optical glare and internal reflections along the sun-to-screen-center line.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec2 sun_uv = vec2(0.5, 0.5);
uniform vec3 glare_color : source_color = vec3(1.0, 0.94, 0.82);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float focus : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7777;

float ring(float radius, float size, float width) {
	return 1.0 - smoothstep(0.0, width, abs(radius - size));
}

void fragment() {
	vec2 scale = vec2(aspect, 1.0);
	vec2 delta = (SCREEN_UV - sun_uv) * scale;
	vec2 point = (SCREEN_UV - 0.5) * scale;
	vec2 axis = (sun_uv - 0.5) * scale;
	float radius = length(delta);
	float core = 1.0 - smoothstep(0.008, 0.065, radius);
	float halo = exp(-radius * 9.0);
	float streak = exp(-abs(delta.y) * 100.0 - abs(delta.x) * 5.0);
	vec3 light = glare_color * (core * 0.82 + halo * 0.32 + streak * 0.27);

	float aperture = length(point + axis * 1.7);
	float angle = atan(point.y + axis.y * 1.7 + 0.00001, point.x + axis.x * 1.7);
	float hexagon = aperture * cos(mod(angle + 0.523599, 1.047198) - 0.523599);
	vec3 ghosts = vec3(0.28, 0.78, 1.0) * ring(hexagon, 0.047, 0.01) * 0.12;
	ghosts += vec3(1.0, 0.42, 0.18) * ring(length(point + axis * 3.0), 0.16, 0.026) * 0.08;
	ghosts += vec3(0.42, 1.0, 0.68) * (1.0 - smoothstep(0.0, 0.025, length(point + axis * 0.65))) * 0.16;
	ghosts += vec3(0.48, 0.55, 1.0) * ring(radius, 0.29, 0.06) * 0.055;
	COLOR = vec4((light + ghosts * focus) * intensity, 1.0);
}
