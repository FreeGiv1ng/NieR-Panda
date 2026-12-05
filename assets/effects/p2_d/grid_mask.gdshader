shader_type spatial;

uniform vec4 surface_color : source_color = vec4(1.0);
uniform float roughness = 0.7;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform bool gate_stripes = false;
uniform vec4 ceramic : source_color = vec4(0.887, 0.864, 0.815, 1.0);
uniform vec4 vermilion : source_color = vec4(0.6745, 0.218, 0.191, 1.0);
uniform bool world_grid = false;
instance uniform float fx_removed : hint_range(0.0, 1.0) = 0.0;
varying vec3 grid_pos;
varying vec3 model_pos;

void vertex() {
	model_pos = VERTEX;
	grid_pos = world_grid ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
}

void fragment() {
	// Offset the lattice planes away from the exact planar faces of imported boxes.
	vec3 cell = floor(grid_pos * 9.0 + vec3(0.37, 0.59, 0.23));
	vec3 h = fract(cell * vec3(0.1031, 0.11369, 0.13787));
	h += dot(h, h.yzx + 19.19);
	float rank = fract((h.x + h.y) * h.z);
	if (rank < fx_removed) {
		discard;
	}
	vec3 color = surface_color.rgb;
	if (gate_stripes) {
		// Keep the P2-B gate's antialiased stripe fixed to the moving copy.
		float phase = (model_pos.x - model_pos.z + model_pos.y) * 2.0;
		float aa = max(0.5 * fwidth(phase), 0.0001);
		float stripe = 1.0 - smoothstep(0.20 - aa, 0.20 + aa, abs(fract(phase) - 0.5));
		color = mix(ceramic.rgb, vermilion.rgb, stripe);
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}
