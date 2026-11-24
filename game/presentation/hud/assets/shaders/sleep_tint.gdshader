shader_type canvas_item;
// Full-screen sleepiness effect: dark blue cast, stronger at the edges (same
// shape as the stress tint), plus eyelids closing from the top and bottom.

uniform vec4 tint_color : source_color = vec4(0.05, 0.11, 0.36, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float base_alpha : hint_range(0.0, 1.0) = 0.35;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.55;
// 0 = eyes open, 1 = eyes closed.
uniform float eyelid : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float edge = smoothstep(0.35, 1.05, length(p));
	float alpha = strength * (base_alpha + edge * edge_alpha);

	// Distance from the horizontal center line, bent so lids look curved.
	float d = abs(UV.y - 0.5) * 2.0 + pow(UV.x - 0.5, 2.0) * 0.6;
	float lid = smoothstep(1.0 - eyelid - 0.1, 1.0 - eyelid + 0.02, d) * step(0.001, eyelid);

	vec3 rgb = mix(tint_color.rgb, vec3(0.01, 0.02, 0.08), lid);
	COLOR = vec4(rgb, clamp(max(alpha, lid), 0.0, 1.0));
}
