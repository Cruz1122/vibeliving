shader_type spatial;
render_mode cull_disabled;
// Face pieces painted on the skin (mannequin_face.gd). They lie almost flush with
// it; to win over the skin they are pulled toward the camera along the view ray,
// which changes their depth but not where they land on screen. A geometric gap
// did the same job but stood out of the silhouette when the head turned away.
// The pieces lie just under the skin (mannequin_face.gd), so they never show past
// the head's outline. How much skin lies in front of them along the view ray grows
// as their facet turns away; a fixed pull dropped every piece of a facet in the
// same frame (a brow cut in half while the head turned), so the pull grows with it.

uniform vec4 albedo : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// How far toward the camera the piece is drawn, in metres.
uniform float pull = 0.0025;
// How deep under the skin a piece may lie (mannequin_face.gd PAINT_CLEARANCE),
// and the farthest it is ever pulled.
uniform float sink = 0.0008;
uniform float max_pull = 0.010;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Seen at a grazing angle, the skin in front of the piece along the view ray
	// is sink / cos(angle) deep: pull it that far, so a facet turning away fades
	// as it narrows instead of dropping its whole piece at once.
	vec3 normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 to_eye = PROJECTION_MATRIX[3][3] == 0.0 ? normalize(-view.xyz) : vec3(0.0, 0.0, 1.0);
	float facing = dot(normal, to_eye);
	float reach = facing > 0.0 ? clamp(sink / facing, pull, max_pull) : pull;
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		float distance = length(view.xyz);
		view.xyz *= max(distance - reach, 0.001) / distance;
	} else {
		view.z += reach;
	}
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	ALBEDO = albedo.rgb;
	// Lit like the skin it is painted on, but matte: with the skin's normals a
	// specular sheen turned the ink grey.
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
