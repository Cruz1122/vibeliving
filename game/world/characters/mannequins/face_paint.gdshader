shader_type spatial;
render_mode cull_disabled;
// Face pieces painted on the skin (mannequin_face.gd). They lie almost flush with
// it; to win over the skin they are pulled toward the camera along the view ray,
// which changes their depth but not where they land on screen. A geometric gap
// did the same job but stood out of the silhouette when the head turned away.
// The pieces lie just under the skin (mannequin_face.gd), so near the head's
// outline the skin itself covers them: no piece is cut off or dropped by angle.

uniform vec4 albedo : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// How far toward the camera the piece is drawn, in metres.
uniform float pull = 0.0025;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (PROJECTION_MATRIX[3][3] == 0.0) {
		float distance = length(view.xyz);
		view.xyz *= max(distance - pull, 0.001) / distance;
	} else {
		view.z += pull;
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
