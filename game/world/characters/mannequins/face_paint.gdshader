shader_type spatial;
render_mode cull_disabled;
// Face pieces painted on the skin (mannequin_face.gd). They lie almost flush with
// it; to win over the skin they are pulled toward the camera along the view ray,
// which changes their depth but not where they land on screen. A geometric gap
// did the same job but stood out of the silhouette when the head turned away.
// Where the skin turns edge-on to the camera the pull turns into a push, and right
// on the profile the paint is dropped: standing a millimetre off the skin, the
// mouth's corners showed past the cheek's outline as a dark line.

uniform vec4 albedo : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// How far toward the camera the piece is drawn, in metres.
uniform float pull = 0.0025;
// Below this facing (cosine between the skin and the view) the paint is not drawn.
uniform float edge = 0.3;

varying float facing;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 facing_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool perspective = PROJECTION_MATRIX[3][3] == 0.0;
	vec3 to_eye = perspective ? normalize(-view.xyz) : vec3(0.0, 0.0, 1.0);
	facing = dot(facing_normal, to_eye);
	float reach = mix(-pull, pull, smoothstep(0.08, 0.4, facing));
	if (perspective) {
		float distance = length(view.xyz);
		view.xyz *= max(distance - reach, 0.001) / distance;
	} else {
		view.z += reach;
	}
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	if (facing < edge) {
		discard;
	}
	ALBEDO = albedo.rgb;
	// Lit like the skin it is painted on, but matte: with the skin's normals a
	// specular sheen turned the ink grey.
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
