shader_type spatial;

uniform vec4 field : source_color = vec4(0.83137, 0.80784, 0.72157, 1.0);
uniform vec4 ruling : source_color = vec4(0.73529, 0.71373, 0.63725, 1.0);
varying vec2 cell_position;

void vertex() {
	cell_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Integrate a thin line over the pixel footprint so distant rows stay even.
	vec2 footprint = max(fwidth(cell_position), vec2(0.0001));
	vec2 distance_to_edge = abs(fract(cell_position) - 0.5);
	vec2 half_pixel = 0.5 * footprint;
	vec2 overlap = min(distance_to_edge + half_pixel, vec2(0.012))
		- max(distance_to_edge - half_pixel, vec2(-0.012));
	vec2 coverage = clamp(overlap / footprint, vec2(0.0), vec2(1.0));
	ALBEDO = mix(field.rgb, ruling.rgb, max(coverage.x, coverage.y));
	ROUGHNESS = 0.86;
	SPECULAR = 0.16;
}
