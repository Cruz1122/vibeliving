shader_type canvas_item;
// Pill-shaped HUD bar in the glass language of the quick access figures (user, 8/12):
// a see-through track tinted with the bar's colour, a tinted rim, an inner light line and
// a soft top sheen; the fill is glossy and its leading end is round (no straight edge
// anywhere), revealed left to right (optionally as a liquid with a wavy surface).
// With use_gradient the gradient spans the bar and the fill uncovers it
// (dopamine iridescence). The script drives the animated uniforms so motion can
// be tuned or frozen from HudStyle.

// Shared material uniforms (identical across all bar rows; fill_gradient is sampled only
// by rows with bar_state.z > 0.5 so all HUD bars share one ShaderMaterial resource).
uniform sampler2D fill_gradient : source_color, repeat_enable, filter_linear;
uniform vec4 track_color : source_color = vec4(0.082, 0.082, 0.11, 1.0);
uniform vec4 border_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float border_px = 2.0;
uniform float inset_px = 2.0;
uniform float tip_round_px = 3.0;
uniform vec4 tick_color : source_color = vec4(0.788, 0.788, 0.827, 1.0);
uniform float tick_px = 2.0;
uniform vec4 debuff_color : source_color = vec4(0.89, 0.24, 0.52, 1.0);

// Per-row instance uniforms (7 vec4 slots, well under Godot's 16-uniform cap).
// bar_state:     (value, glass_alpha, use_gradient, liquid)
// bar_geom:      (rect_size.x, rect_size.y, tip_sides, lead_px)
// notch_geom:    (notch_center.x, notch_center.y, notch_radius, tick_pos)
// anim_params:   (anim_time, scroll_offset, wobble, shimmer)
// liquid_glow:   (glow, liquid_time, liquid_amp_px, tick_alpha)
// status_params: (debuff, debuff_time, capacity, capacity_flash)
instance uniform vec4 fill_color : source_color = vec4(0.18, 0.5, 0.93, 1.0);
instance uniform vec4 bar_state = vec4(0.5, 0.62, 0.0, 0.0);
instance uniform vec4 bar_geom = vec4(280.0, 34.0, 0.0, 0.0);
instance uniform vec4 notch_geom = vec4(0.0, 0.0, 0.0, -1.0);
instance uniform vec4 anim_params = vec4(0.0, 0.0, 0.0, 0.0);
instance uniform vec4 liquid_glow = vec4(0.0, 0.0, 4.0, 0.0);
instance uniform vec4 status_params = vec4(0.0, 0.0, 1.0, 0.0);

// Regular n-gon with a vertex pointing +x, sized so its half height at x = 0 is hh,
// corners rounded by rr. n = 0 is a circle of radius hh.
float sd_tip(vec2 p, float hh, int n, float rr) {
	if (n <= 0) {
		return length(p) - hh;
	}
	float an = PI / float(n);
	float apothem = hh * cos(mod(PI * 0.5, 2.0 * an) - an);
	float rel = mod(atan(p.y, p.x), 2.0 * an) - an;
	return length(p) * cos(rel) - (apothem - rr) - rr;
}

// How far the tip reaches past its centre (the vertex).
float tip_reach(float hh, int n) {
	if (n <= 0) {
		return hh;
	}
	float an = PI / float(n);
	return hh * cos(mod(PI * 0.5, 2.0 * an) - an) / cos(an);
}

// The bar silhouette from x0 (round left end) to x1 (the tip's vertex), half height hh,
// centred on cy. The tip never pokes above or below the band.
float sd_bar(vec2 px, float x0, float x1, float cy, float hh, int n, float rr) {
	float cl = x0 + hh;
	float cr = max(x1 - tip_reach(hh, n), cl);
	vec2 q = abs(px - vec2((cl + cr) * 0.5, cy)) - vec2((cr - cl) * 0.5, hh);
	float body = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float d = min(min(body, length(px - vec2(cl, cy)) - hh), sd_tip(px - vec2(cr, cy), hh, n, rr));
	return max(d, abs(px.y - cy) - hh);
}

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float value = bar_state.x;
	float glass_alpha = bar_state.y;
	bool use_gradient = bar_state.z > 0.5;
	float liquid = bar_state.w;
	vec2 rect_size = bar_geom.xy;
	int tip_sides = int(round(bar_geom.z));
	float lead_px = bar_geom.w;
	vec2 notch_center = notch_geom.xy;
	float notch_radius = notch_geom.z;
	float tick_pos = notch_geom.w;
	float anim_time = anim_params.x;
	float scroll_offset = anim_params.y;
	float wobble = anim_params.z;
	float shimmer = anim_params.w;
	float glow = liquid_glow.x;
	float liquid_time = liquid_glow.y;
	float liquid_amp_px = liquid_glow.z;
	float tick_alpha = liquid_glow.w;
	float debuff = status_params.x;
	float debuff_time = status_params.y;
	float capacity = status_params.z;
	float capacity_flash = status_params.w;

	vec2 px = UV * rect_size;
	vec2 center = rect_size * 0.5;
	float radius = rect_size.y * 0.5;

	// Each layer is its own silhouette (not an offset of the outer one), so the tip and
	// the body meet without a step at every inset.
	float outer_d = sd_bar(px, 0.0, rect_size.x, center.y, radius, tip_sides, tip_round_px);
	float track_d = sd_bar(px, border_px, rect_size.x - border_px, center.y, radius - border_px, tip_sides, tip_round_px);
	if (notch_radius > 0.0) {
		float notch = length(px - notch_center) - notch_radius;
		outer_d = max(outer_d, -notch);
		track_d = max(track_d, -(notch - border_px));
	}
	float outer = 1.0 - smoothstep(-1.0, 0.0, outer_d);
	float inside_border = 1.0 - smoothstep(-1.0, 0.0, track_d);
	float debuff_pulse = debuff * (0.55 + 0.45 * sin(debuff_time * 4.0));
	float vy_all = UV.y;
	vec3 tint = fill_color.rgb;
	if (use_gradient) {
		tint = texture(fill_gradient, vec2(fract(UV.x - scroll_offset), 0.5)).rgb;
	}
	// Glass track: dark, tinted, deeper at the bottom.
	vec3 glass = mix(track_color.rgb, tint * 0.55, 0.32) * mix(1.15, 0.7, vy_all);
	vec4 track = vec4(glass, glass_alpha);
	// Tinted rim, as the quick access figures: the stat colour lifted toward white.
	vec3 rim = mix(mix(border_color.rgb, tint, 0.5), vec3(1.0), 0.18);
	vec4 border = vec4(mix(rim, debuff_color.rgb, debuff_pulse * 0.85), 0.82 + 0.18 * debuff_pulse);
	vec4 col = mix(border, track, inside_border);
	// Inner light line just inside the rim and a soft sheen on the upper part.
	float inner_line = (1.0 - smoothstep(0.0, 1.2, abs(track_d + 1.0))) * (1.0 - vy_all);
	col.rgb += vec3(1.0) * inner_line * 0.14;
	col.a = max(col.a, inner_line * 0.14);

	float pad = border_px + inset_px;
	float fill_d = sd_bar(px, pad, rect_size.x - pad, center.y, radius - pad, tip_sides, tip_round_px);
	if (notch_radius > 0.0) {
		fill_d = max(fill_d, -(length(px - notch_center) - notch_radius - pad));
	}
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
	// The fill ends in the same tip as the bar (the liquid's wave rides on it).
	// The fill's silhouette ends at fill_end with the same tip: a full bar fills the
	// track's tip exactly.
	float tip_d = sd_bar(px, pad, fill_end, center.y, radius - pad, tip_sides, tip_round_px);
	float fill_mask = (1.0 - smoothstep(-1.0, 0.0, tip_d)) * (1.0 - smoothstep(-1.0, 0.0, fill_d));
	fill_mask *= step(0.0001, value);
	// A capacity limit cuts the fill straight, just before the affliction segment.
	float cap_x = pad + lead_px + capacity * fill_width;
	if (capacity < 0.999) {
		fill_mask *= 1.0 - smoothstep(cap_x - 3.0, cap_x - 2.0, px.x);
	}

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
	// Glossy fill: a light band on top, a deeper bottom.
	float gloss = pow(max(0.0, 1.0 - abs(vy_l - 0.22) * 3.2), 2.0);
	fill.rgb = fill.rgb * mix(1.0, 0.78, smoothstep(0.45, 1.0, vy_l)) + vec3(1.0) * gloss * 0.2;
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
	col = mix(col, vec4(fill.rgb, 1.0), fill_mask);
	if (capacity < 0.999) {
		// Straight cut at the limit; the segment follows the bar's own tip to the right
		// and never leaves the track.
		float inner = 1.0 - smoothstep(-1.0, 0.0, fill_d);
		float seg = smoothstep(cap_x - 0.5, cap_x + 0.5, px.x) * inner;
		float bands = 0.5 + 0.5 * sin((px.x + px.y * 1.2 + debuff_time * 9.0) * 0.45);
		vec3 aff = debuff_color.rgb * mix(1.12, 0.72, vy_l);
		aff = mix(aff, aff * 0.78, smoothstep(0.4, 1.0, bands) * 0.6);
		aff += vec3(1.0) * pow(max(0.0, 1.0 - abs(vy_l - 0.22) * 3.2), 2.0) * 0.24;
		aff = mix(aff, vec3(1.0), capacity_flash * 0.45);
		col = mix(col, vec4(aff, 1.0), seg);
	}
	if (tick_pos >= 0.0) {
		// A short capsule (round ends) across the middle of the track.
		float tick_x = pad + lead_px + tick_pos * fill_width;
		float tick_d = sd_round_box(px - vec2(tick_x, center.y), vec2(tick_px * 0.5, rect_size.y * 0.3), tick_px * 0.5);
		float line = 1.0 - smoothstep(-0.6, 0.6, tick_d);
		col.rgb = mix(col.rgb, tick_color.rgb, line * tick_alpha);
		col.a = max(col.a, line * tick_alpha);
	}
	COLOR = vec4(col.rgb, col.a * outer);
}
