shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform vec4 glow_color : source_color;
uniform float density : hint_range(0.0, 1.0);

void fragment() {
	// Front surface of a depth-tested 3D envelope. Intensity tapers continuously
	// through the body edge to zero at the outer radius, without a rim stripe.
	float chord = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float radius_fraction = sqrt(max(0.0, 1.0 - chord * chord));
	// The opaque core hides the rear volume. Its centre is seen through only
	// a thin front cap; oblique sight lines traverse a little more luminous gas.
	float front_cap = mix(0.55, 1.0, radius_fraction * radius_fraction);
	float falloff = front_cap * (1.0 - smoothstep(0.76, 1.0, radius_fraction));
	ALBEDO = glow_color.rgb;
	ALPHA = density * falloff;
}
