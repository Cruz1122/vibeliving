shader_type canvas_item;
// Playground-only backdrop: soft colored blocks that stand in for the 3D world,
// so screen effects (saturation, chromatic aberration, tints) are visible.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * vec2(12.0, 7.0));
	float h = hash(cell);
	vec3 base = mix(vec3(0.24, 0.18, 0.34), vec3(0.42, 0.30, 0.52), h);
	vec3 accents[4] = vec3[](vec3(0.85, 0.35, 0.35), vec3(0.95, 0.75, 0.25), vec3(0.3, 0.7, 0.45), vec3(0.3, 0.55, 0.9));
	vec3 col = h > 0.72 ? accents[int(h * 37.0) % 4] * 0.8 : base;
	vec2 f = fract(UV * vec2(12.0, 7.0));
	col *= 0.85 + 0.15 * smoothstep(0.0, 0.08, min(min(f.x, f.y), min(1.0 - f.x, 1.0 - f.y)));
	COLOR = vec4(col, 1.0);
}
