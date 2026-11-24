shader_type canvas_item;
// Diagonal light streak across the logo letters. Only bright pixels (the letter
// fills) are lit, so the dark outline and the extrusion stay dark.

uniform float sweep_x = -10000.0;  // streak center, canvas pixels
uniform float center_y = 0.0;      // logo vertical center, canvas pixels
uniform float half_width = 60.0;   // pixels
uniform float slant = 0.45;        // how diagonal the streak is
uniform float intensity = 0.9;
uniform vec3 light_color : source_color = vec3(1.0, 1.0, 0.96);

varying vec2 local_pos;

void vertex() {
	// Letters are drawn with per-glyph transforms, so use canvas space.
	local_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float lit = smoothstep(0.35, 0.55, lum);
	float d = abs(local_pos.x + (local_pos.y - center_y) * slant - sweep_x);
	float core = 1.0 - smoothstep(half_width * 0.25, half_width, d);
	COLOR.rgb = mix(COLOR.rgb, light_color, core * lit * intensity);
}
