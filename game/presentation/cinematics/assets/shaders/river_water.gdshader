shader_type spatial;
// Low-poly water of the tale's rivers (the Cauca, the Nus, the creek): a
// subdivided plane whose vertices bob in slow crossing waves, shaded with flat
// facets (normals from the screen derivatives) so it reads like the rest of the
// faceted low-poly scenery. Crests are a little lighter than troughs; no lines.
// `speed` 0 freezes it (reduce motion); `flow` is the direction the water runs.

uniform vec3 water_color : source_color = vec3(0.16, 0.42, 0.5);
uniform vec3 crest_color : source_color = vec3(0.42, 0.68, 0.72);
uniform float amplitude = 0.035;
uniform float speed = 1.0;
uniform vec2 flow = vec2(1.0, 0.0);

varying float wave;

float waves(vec2 p, float t) {
	vec2 d = normalize(flow);
	vec2 side = vec2(-d.y, d.x);
	return sin(dot(p, d) * 1.7 - t * 1.3) * 0.55
		+ sin(dot(p, side) * 2.3 + dot(p, d) * 0.6 - t * 0.9) * 0.3
		+ sin(dot(p, d + side) * 3.1 - t * 1.9) * 0.15;
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	wave = waves(p, TIME * speed);
	VERTEX.y += wave * amplitude;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(n, VIEW) < 0.0 ? -n : n;
	ALBEDO = mix(water_color, crest_color, smoothstep(-0.2, 0.9, wave) * 0.55);
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
