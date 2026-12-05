shader_type spatial;

uniform vec4 ceramic : source_color = vec4(0.887, 0.864, 0.815, 1.0);
uniform vec4 vermilion : source_color = vec4(0.6745, 0.218, 0.191, 1.0);
varying vec3 block;

void vertex() {
	block = VERTEX;
}

void fragment() {
	// The same diagonal wraps all six faces and meets across integer cell boundaries.
	float phase = (block.x - block.z + block.y) * 2.0;
	float distance_to_stripe = abs(fract(phase) - 0.5);
	float aa = max(0.5 * fwidth(phase), 0.0001);
	float stripe = 1.0 - smoothstep(0.20 - aa, 0.20 + aa, distance_to_stripe);
	ALBEDO = mix(ceramic.rgb, vermilion.rgb, stripe);
	ROUGHNESS = 0.69;
	SPECULAR = 0.22;
}
