shader_type canvas_item;
// Frosted backdrop for the pause/options menus: blurs whatever is behind (the
// game) and dims it with a neutral near-black tint, so the menu floats over the
// world without adding colour.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 tint : source_color = vec4(0.025, 0.03, 0.04, 1.0);
uniform float tint_amount = 0.72;
uniform float blur_px = 8.0;
uniform float fade = 1.0;  // 0..1, animated on open

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * blur_px;
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float w = 1.0 / (1.0 + float(x * x + y * y));
			sum += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px).rgb * w;
			total += w;
		}
	}
	vec3 blurred = sum / total;
	vec2 p = UV - 0.5;
	float vignette = smoothstep(0.25, 0.85, length(p * vec2(1.6, 1.0)));
	vec3 col = mix(blurred, tint.rgb, clamp(tint_amount + vignette * 0.25, 0.0, 1.0));
	COLOR = vec4(col, fade);
}
