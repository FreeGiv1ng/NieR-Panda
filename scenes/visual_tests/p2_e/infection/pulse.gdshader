shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform vec4 field_color : source_color = vec4(0.79, 0.94, 0.90, 1.0);

void fragment() {
	float radius = length(UV * 2.0 - 1.0);
	float aa = max(fwidth(radius), 0.001);
	float disk = 1.0 - smoothstep(1.0 - aa, 1.0, radius);
	float rim = smoothstep(0.980 - aa, 0.980 + aa, radius);
	ALBEDO = field_color.rgb;
	ALPHA = disk * strength * mix(0.23, 0.94, rim);
}
