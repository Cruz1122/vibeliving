shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Volumetric grass blade for the shared lawn field.
//
// The field is one MultiMesh: every instance is a small tuft of three tapered
// blades. Wind bends the tips in world space with two overlapping sine waves,
// so neighbouring tufts move as a field instead of in lockstep. The shader is
// lit by the scene sun/moon (no `unshaded` mode) and fades out by shrinking the
// tuft to its root, which avoids transparent sorting and alpha-tested draws.

uniform vec4 root_color : source_color = vec4(0.10, 0.24, 0.07, 1.0);
uniform vec4 tip_color : source_color = vec4(0.30, 0.56, 0.155, 1.0);
uniform vec4 dry_color : source_color = vec4(0.50, 0.49, 0.19, 1.0);
uniform float wind_strength : hint_range(0.0, 0.4) = 0.085;
uniform float wind_speed : hint_range(0.0, 6.0) = 1.55;
uniform float wind_phase_scale : hint_range(0.0, 2.0) = 0.32;
uniform float dry_amount : hint_range(0.0, 1.0) = 0.28;
uniform float fade_start : hint_range(0.0, 240.0) = 60.0;
uniform float fade_end : hint_range(0.01, 240.0) = 180.0;

varying float blade_height;
varying vec3 tuft_color;

void vertex() {
	// UV.y is 0 at the root and 1 at the tip for every blade in the tuft.
	blade_height = clamp(UV.y, 0.0, 1.0);
	tuft_color = COLOR.rgb;

	vec3 tuft_origin = MODEL_MATRIX[3].xyz;
	float camera_distance = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float visibility = 1.0 - smoothstep(fade_start, fade_end, camera_distance);

	float phase = dot(tuft_origin.xz, vec2(wind_phase_scale, wind_phase_scale * 0.71));
	float wave = sin(TIME * wind_speed + phase) * 0.68
		+ sin(TIME * wind_speed * 0.43 + phase * 1.73) * 0.32;
	float tip_weight = blade_height * blade_height;
	float sway = wave * wind_strength * tip_weight;
	float flutter = sin(TIME * wind_speed * 1.37 + phase + blade_height * 4.2)
		* wind_strength * 0.22 * tip_weight;

	VERTEX.x += sway + flutter * 0.55;
	VERTEX.z += sway * 0.58 + flutter;

	// Shrink the whole tuft into its root far away: no alpha, no sorting, and a
	// smooth distance fade that reads as the lawn thinning into the horizon.
	VERTEX *= visibility;

	// Grass reads better with a mostly-up normal than with the ribbon's side
	// normal, especially on the back faces that `cull_disabled` keeps visible.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.88));
}

void fragment() {
	float height = clamp(blade_height, 0.0, 1.0);
	vec3 color = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 0.65, height));
	float dryness = dry_amount * smoothstep(0.45, 1.0, height) * (0.35 + 0.65 * tuft_color.r);
	color = mix(color, dry_color.rgb, dryness);
	color *= 0.78 + 0.34 * tuft_color.g;

	ALBEDO = color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.16;
	// `cull_disabled` flips the normal on back faces, which turns half of every
	// blade black. Bias the lit normal towards world-up in view space so both
	// sides of the ribbon read as grass instead of a dark silhouette.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.85));
}
