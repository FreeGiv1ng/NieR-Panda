shader_type spatial;

instance uniform int infection_kind = 0;
uniform vec4 graphite : source_color = vec4(0.32, 0.32, 0.33, 1.0);
uniform vec4 graphite_mark : source_color = vec4(0.46, 0.46, 0.46, 1.0);
uniform vec4 oxide : source_color = vec4(0.44, 0.22, 0.24, 1.0);
uniform vec4 oxide_mark : source_color = vec4(0.62, 0.36, 0.37, 1.0);
uniform vec4 slate : source_color = vec4(0.34, 0.42, 0.47, 1.0);
uniform vec4 slate_mark : source_color = vec4(0.49, 0.57, 0.60, 1.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash_cell(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float ink(float distance_value, float aa) {
	return 1.0 - smoothstep(-aa, aa, distance_value);
}

float shard(vec2 p, vec2 half_size, float shear, float aa) {
	p.x += p.y * shear;
	vec2 q = abs(p) - half_size;
	return ink(max(max(q.x, q.y), (q.x + q.y + 0.033) * 0.7071), aa);
}

void fragment() {
	vec2 p = UV - 0.5;
	float aa = max(0.0001, max(fwidth(world_xz.x), fwidth(world_xz.y)) * 0.5);
	float seed = hash_cell(floor(world_xz + 0.5));
	vec3 field;
	vec3 mark;
	float pattern;
	if (infection_kind == 0) {
		// Unequal cut fragments with stable positions in each world tile.
		p = mix(p, -p, step(0.50, seed));
		p = mix(p, p.yx, step(0.50, fract(4.0 * seed)));
		pattern = shard(p - vec2(-0.17, -0.17 + 0.12 * seed), vec2(0.13, 0.062), 0.45, aa);
		pattern += shard(p - vec2(0.20 - 0.09 * seed, 0.12), vec2(0.065, 0.13), -0.35, aa);
		pattern += shard(p - vec2(-0.16, 0.23), vec2(0.055, 0.043), 0.25, aa);
		field = graphite.rgb;
		mark = graphite_mark.rgb;
	} else if (infection_kind == 1) {
		// An isolated, broad X on each tile, distinct from continuous gate stripes.
		float diagonals = abs(abs(p.x) - abs(p.y)) * 0.7071;
		float cut_ends = abs(p.x) + abs(p.y) - 0.58;
		pattern = ink(max(diagonals - 0.046, cut_ends * 0.7071), aa);
		field = oxide.rgb;
		mark = oxide_mark.rgb;
	} else {
		// Stationary closed ripples. There is no scroll, velocity or arrow axis.
		vec2 offset = 0.10 * vec2(cos(seed * 6.2832), sin(seed * 6.2832));
		float radial = length(p - offset);
		float rings = min(abs(radial - 0.175), abs(radial - 0.349));
		pattern = ink(rings - 0.023, aa);
		field = slate.rgb;
		mark = slate_mark.rgb;
	}
	vec3 tile = mix(field * (0.95 + 0.10 * seed), mark, clamp(pattern, 0.0, 1.0));
	float edge = 0.5 - max(abs(UV.x - 0.5), abs(UV.y - 0.5));
	ALBEDO = mix(tile, field * 0.63, ink(edge - 0.012, aa));
	ROUGHNESS = 0.86;
	SPECULAR = 0.16;
}
