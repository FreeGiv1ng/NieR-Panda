shader_type spatial;
render_mode unshaded;

varying vec3 face_coords;

void vertex() {
	// Coordinates within the current face of the original 45-degree prism.
	face_coords = (VERTEX / vec3(0.07778175, 0.07778175, 0.26)) * (1.0 - abs(NORMAL));
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = pow(max(1.0 - dot(face_coords, face_coords), 0.0), 3.0);
	// Neutral, near-white facets with a small HDR peak at each face's centre.
	ALBEDO = vec3(0.885 + 0.080 * facing + 0.105 * core);
}
