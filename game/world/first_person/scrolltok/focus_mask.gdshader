shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 screen_min;
uniform vec2 screen_max;

void fragment() {
	vec2 center = (screen_min + screen_max) * 0.5;
	float vignette = smoothstep(0.16, 0.72, length(UV - center));
	vec2 outside = max(screen_min - UV, UV - screen_max);
	float border = max(outside.x, outside.y);
	float feather = mix(0.22, 0.0, strength);
	float mask = smoothstep(-feather - 0.002, -0.0005, border);
	float opacity = mix(vignette * strength * 0.86, mask, smoothstep(0.34, 1.0, strength));
	COLOR = vec4(0.0, 0.0, 0.0, opacity);
}
