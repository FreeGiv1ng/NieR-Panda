shader_type spatial;
render_mode unshaded;

uniform vec4 surface_color : source_color;
uniform vec4 core_color : source_color;

void fragment() {
	// A longer chord through the sphere reveals more of its intrinsic bright core.
	float chord = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(surface_color.rgb, core_color.rgb, chord * chord);
}
