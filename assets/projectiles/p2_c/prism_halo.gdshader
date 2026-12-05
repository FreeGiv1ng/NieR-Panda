shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform vec3 body_half_size = vec3(0.07778175, 0.07778175, 0.26);
uniform float reach = 0.028;
varying vec3 local_surface;
varying vec3 local_eye;

void vertex() {
	local_surface = VERTEX;
	local_eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	// Project the box onto the three candidate silhouette normals (ray × box axis).
	// The greatest excess gives the smallest uniform expansion meeting this ray.
	vec3 ray = normalize(local_surface - local_eye);
	vec3 weights = abs(ray);
	vec3 projected_size = body_half_size.yzx * weights.zxy + body_half_size.zxy * weights.yzx;
	vec3 excess = (abs(cross(local_surface, ray)) - projected_size)
		/ max(weights.yzx + weights.zxy, vec3(0.00001));
	float distance_to_body = max(excess.x, max(excess.y, excess.z));
	ALBEDO = vec3(1.0);
	ALPHA = 0.34 * (1.0 - smoothstep(0.0, reach, distance_to_body));
}
