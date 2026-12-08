shader_type canvas_item;
// Pill-shaped HUD bar: light border, dark track, fill revealed left to right
// (optionally as a liquid with a wavy surface).
// With use_gradient the gradient spans the bar and the fill uncovers it
// (dopamine iridescence). The script drives the animated uniforms so motion can
// be tuned or frozen from HudStyle.

uniform float value : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.18, 0.5, 0.93, 1.0);
uniform bool use_gradient = false;
uniform sampler2D fill_gradient : source_color, repeat_enable, filter_linear;
uniform vec4 track_color : source_color = vec4(0.082, 0.082, 0.11, 1.0);
uniform vec4 border_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float border_px = 2.0;
uniform float inset_px = 2.0;
uniform vec2 rect_size = vec2(280.0, 34.0);

// Animation (set every frame by hud_bar_row.gd).
uniform float anim_time = 0.0;
uniform float scroll_offset = 0.0;   // rainbow scroll, in gradient lengths
uniform float wobble = 0.0;          // 0..1 wave distortion of the rainbow
uniform float shimmer = 0.0;         // 0..1 soft aurora veil + pearly sheen
uniform float glow = 0.0;            // 0..1 brightens the fill (stress pulse)

// Liquid fill (rumination by default): same left-to-right filling, but the
// leading edge is a moving liquid surface with foam and inner light.
uniform float liquid = 0.0;          // 0 = solid fill, 1 = liquid
uniform float liquid_time = 0.0;
uniform float liquid_amp_px = 4.0;   // height of the surface waves, in pixels

// Threshold tick (stress: where the vibecoding zone starts shrinking, #179): a thin
// line across the track at tick_pos (0..1 of the fill); tick_pos < 0 draws none.
uniform float tick_pos = -1.0;
uniform vec4 tick_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float tick_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float tick_px = 2.0;

// Room at the left end covered by the stat icon (HUD rows): the fill starts after it,
// so a low value is never hidden under the icon.
uniform float lead_px = 0.0;

// Debuff (a negative modifier is active, team 12/12): dark diagonal stripes over the
// fill, light chevrons flowing backwards (right to left) and a red-purple pulse on the
// border. debuff is the 0..1 strength; debuff_time is driven by the script.
uniform float debuff = 0.0;
uniform float debuff_time = 0.0;
uniform vec4 debuff_color : source_color = vec4(0.89, 0.24, 0.52, 1.0);

// Capacity limit (a debuff caps the bar, 7/12): past capacity the track is hatched and
// darker, with a bright edge at the limit; capacity_flash (0..1) lights it as it moves.
uniform float capacity = 1.0;
uniform float capacity_flash = 0.0;

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 center = rect_size * 0.5;
	float radius = rect_size.y * 0.5;

	float outer_d = sd_round_box(px - center, center, radius);
	float outer = 1.0 - smoothstep(-1.0, 0.0, outer_d);
	float inside_border = 1.0 - smoothstep(-1.0, 0.0, outer_d + border_px);
	float debuff_pulse = debuff * (0.55 + 0.45 * sin(debuff_time * 4.0));
	vec4 col = mix(mix(border_color, debuff_color, debuff_pulse * 0.85), track_color, inside_border);

	float pad = border_px + inset_px;
	float fill_d = sd_round_box(px - center, center - vec2(pad), max(radius - pad, 0.0));
	float fill_width = rect_size.x - 2.0 * pad - lead_px;
	float fill_end = pad + lead_px + value * fill_width;
	float vy_l = (px.y - pad) / max(rect_size.y - 2.0 * pad, 1.0);
	float surface = 0.0;
	if (liquid > 0.0) {
		// Two crossing waves travel along the edge, like a sloshing surface.
		// One long rounded swell plus a small ripple riding on it.
		surface = sin(vy_l * 5.2 + liquid_time * 2.6) * 0.75 + sin(vy_l * 9.5 - liquid_time * 1.9) * 0.25;
		fill_end += surface * liquid_amp_px * liquid * smoothstep(0.0, 0.04, value) * (1.0 - smoothstep(0.97, 1.0, value));
	}
	float fill_mask = (1.0 - smoothstep(-1.0, 0.0, fill_d)) * (1.0 - smoothstep(fill_end - 1.0, fill_end, px.x));
	fill_mask *= step(0.0001, value);

	float u = (px.x - pad - lead_px) / fill_width;
	vec4 fill = fill_color;
	if (use_gradient) {
		// Two drifting layers of the cool gradient blend into each other, like
		// light on a soap film; a slow aurora veil and a pearly top sheen glow over it.
		float wave = sin(px.y * 0.3 + anim_time * 2.5 + u * 8.0) * wobble * 0.12;
		float u1 = u - scroll_offset + wave;
		vec4 layer_a = texture(fill_gradient, vec2(fract(u1), 0.5));
		vec4 layer_b = texture(fill_gradient, vec2(fract(u1 * 0.5 + anim_time * 0.07 + 0.33), 0.5));
		fill = mix(layer_a, layer_b, 0.35 + 0.25 * sin(anim_time * 0.9 + u * 5.0));
		float aurora = 0.5 + 0.5 * sin(u * 7.5 - anim_time * 1.3 + sin(px.y * 0.2 + anim_time) * 0.8);
		fill.rgb += vec3(0.75, 0.85, 1.0) * smoothstep(0.55, 1.0, aurora) * shimmer * 0.3;
		float vy = (px.y - pad) / max(rect_size.y - 2.0 * pad, 1.0);
		float sheen = pow(max(0.0, 1.0 - abs(vy - 0.3) * 2.5), 3.0);
		fill.rgb += vec3(0.85, 0.9, 1.0) * sheen * (0.12 + 0.2 * shimmer);
	}
	if (liquid > 0.0) {
		float to_edge = fill_end - px.x;
		// Foam: a bright line just behind the moving surface.
		float foam = 1.0 - smoothstep(0.0, 5.0, to_edge);
		// Soft caustics drifting inside the liquid (two slow interfering waves).
		float c1 = sin(px.x * 0.07 - liquid_time * 1.1 + sin(px.y * 0.22 + liquid_time * 0.7) * 0.8);
		float c2 = sin(px.x * 0.045 + px.y * 0.12 + liquid_time * 0.8);
		float caustic = smoothstep(0.55, 1.0, c1 * c2);
		// A few bubbles drifting toward the surface (left to right).
		float bubbles = 0.0;
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float bx = pad + fract(fi * 0.37 + liquid_time * (0.05 + fi * 0.015)) * max(fill_end - pad - 6.0, 1.0);
			float by = pad + (0.25 + 0.5 * fract(fi * 0.61 + 0.2)) * (rect_size.y - 2.0 * pad) + sin(liquid_time * 2.0 + fi) * 1.5;
			float d = length(px - vec2(bx, by));
			bubbles += smoothstep(2.4, 1.6, d) * smoothstep(0.6, 1.4, d) * 0.9 + smoothstep(1.0, 0.0, d) * 0.15;
		}
		float depth = smoothstep(0.35, 1.0, vy_l);
		float sheen = pow(max(0.0, 1.0 - abs(vy_l - 0.28) * 3.0), 3.0);
		fill.rgb = mix(fill.rgb, fill.rgb * 0.72, depth * liquid);
		fill.rgb += vec3(1.0) * (caustic * 0.16 + sheen * 0.22 + foam * 0.45 + bubbles * 0.5) * liquid;
	}
	fill.rgb = mix(fill.rgb, vec3(1.0), glow * 0.35);
	if (debuff > 0.0) {
		// Dark stripes leaning back, sliding left with the chevrons.
		float stripes = step(0.5, fract((px.x + px.y * 0.9 + debuff_time * 14.0) / 10.0));
		fill.rgb = mix(fill.rgb, fill.rgb * 0.45 + debuff_color.rgb * 0.12, stripes * 0.55 * debuff);
		// Chevrons "<" every 22 px flowing right to left over the fill.
		float h = rect_size.y - 2.0 * pad;
		float vy_c = abs((px.y - pad) / max(h, 1.0) - 0.5);
		float cx = fract((px.x + debuff_time * 26.0 - vy_c * h * 0.7) / 22.0);
		float chevron = smoothstep(0.0, 0.08, cx) * (1.0 - smoothstep(0.16, 0.26, cx)) * step(vy_c, 0.36);
		fill.rgb = mix(fill.rgb, vec3(1.0, 0.86, 0.95), chevron * 0.55 * debuff);
		fill.rgb = mix(fill.rgb, debuff_color.rgb, debuff_pulse * 0.18);
	}
	col = mix(col, fill, fill_mask);
	if (capacity < 0.999) {
		float cap_x = pad + lead_px + capacity * fill_width;
		float inner = 1.0 - smoothstep(-1.0, 0.0, fill_d);
		float locked = smoothstep(cap_x - 0.5, cap_x + 0.5, px.x) * inner;
		float hatch = step(0.5, fract((px.x - px.y) / 7.0));
		vec3 locked_col = mix(track_color.rgb * 0.55, debuff_color.rgb * 0.45, hatch * 0.6);
		col.rgb = mix(col.rgb, locked_col, locked);
		float edge = (1.0 - smoothstep(1.0, 2.0, abs(px.x - cap_x))) * inner;
		float halo = (1.0 - smoothstep(0.0, 10.0, abs(px.x - cap_x))) * inner * capacity_flash;
		col.rgb = mix(col.rgb, mix(debuff_color.rgb, vec3(1.0), 0.35 + 0.4 * capacity_flash), edge);
		col.rgb += debuff_color.rgb * halo * 0.6;
	}
	if (tick_pos >= 0.0) {
		float tick_x = pad + lead_px + tick_pos * fill_width;
		float line = 1.0 - smoothstep(tick_px * 0.5 - 0.5, tick_px * 0.5 + 0.5, abs(px.x - tick_x));
		float inner = 1.0 - smoothstep(-1.0, 0.0, fill_d);
		col.rgb = mix(col.rgb, tick_color.rgb, line * inner * tick_alpha);
	}
	COLOR = vec4(col.rgb, col.a * outer);
}
