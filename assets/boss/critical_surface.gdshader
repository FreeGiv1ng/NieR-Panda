shader_type spatial;

// The five Blender parent groups carry the R1 scale. Coordinates here are the
// original core mesh's own units, shared by the material and the displaced surface.
uniform vec4 carbon : source_color;
uniform float base_roughness;
uniform float base_metallic;
varying vec3 local_pos;
void vertex() {
    local_pos = VERTEX;
    // Two short, stationary offsets on the exposed crown; each tapers back
    // into the black shell before reaching the face, ears or equator.
    vec2 p = VERTEX.xz;
    float upper = smoothstep(0.32, 0.68, VERTEX.y);
    vec2 plate_l = vec2(p.x + 0.68, p.y + 1.28 + 0.18 * (p.x + 0.68));
    vec2 plate_r = vec2(p.x - 1.24, p.y + 0.84 - 0.50 * (p.x - 1.24));
    float left = (1.0 - smoothstep(0.32, 0.53, abs(plate_l.x)))
               * (1.0 - smoothstep(0.10, 0.22, abs(plate_l.y))) * upper;
    float right = (1.0 - smoothstep(0.16, 0.30, abs(plate_r.x)))
                * (1.0 - smoothstep(0.24, 0.44, abs(plate_r.y))) * upper;
    VERTEX += left * (0.090 * NORMAL + vec3(-0.040, 0.0, 0.0));
    VERTEX += right * (0.060 * NORMAL + vec3(0.035, 0.0, 0.0));
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
    vec2 axis = b - a;
    return length(p - a - axis * clamp(dot(p - a, axis) / dot(axis, axis), 0.0, 1.0));
}

float seams(vec2 p) {
    float d = segment_distance(p, vec2(-1.72, -0.87), vec2(-1.23, -0.81));
    d = min(d, segment_distance(p, vec2(-1.23, -0.81), vec2(-0.94, -1.05)));
    d = min(d, segment_distance(p, vec2(-0.94, -1.05), vec2(-0.52, -0.86)));
    d = min(d, segment_distance(p, vec2(-0.52, -0.86), vec2(-0.24, -1.13)));
    d = min(d, segment_distance(p, vec2(-0.94, -1.05), vec2(-0.76, -1.45)));
    d = min(d, segment_distance(p, vec2(-0.76, -1.45), vec2(-0.45, -1.57)));
    d = min(d, segment_distance(p, vec2(-0.45, -1.57), vec2(-0.11, -1.48)));
    d = min(d, segment_distance(p, vec2(-0.11, -1.48), vec2(0.31, -1.78)));
    d = min(d, segment_distance(p, vec2(0.31, -1.78), vec2(0.53, -1.70)));
    d = min(d, segment_distance(p, vec2(0.31, -1.78), vec2(0.27, -1.92)));
    d = min(d, segment_distance(p, vec2(-0.24, -1.13), vec2(0.06, -0.95)));
    d = min(d, segment_distance(p, vec2(0.06, -0.95), vec2(0.38, -1.13)));
    d = min(d, segment_distance(p, vec2(0.38, -1.13), vec2(0.63, -1.00)));
    d = min(d, segment_distance(p, vec2(-1.72, -0.87), vec2(-1.83, -0.53)));
    d = min(d, segment_distance(p, vec2(-1.83, -0.53), vec2(-1.66, -0.27)));
    d = min(d, segment_distance(p, vec2(1.02, -1.56), vec2(1.31, -1.09)));
    d = min(d, segment_distance(p, vec2(1.31, -1.09), vec2(1.17, -0.81)));
    d = min(d, segment_distance(p, vec2(1.31, -1.09), vec2(0.94, -1.16)));
    d = min(d, segment_distance(p, vec2(0.94, -1.16), vec2(0.72, -1.43)));
    d = min(d, segment_distance(p, vec2(1.17, -0.81), vec2(1.63, -0.53)));
    return min(d, segment_distance(p, vec2(1.63, -0.53), vec2(1.76, -0.08)));
}

void fragment() {
    vec2 p = local_pos.xz;
    float width = max(0.006, 0.5 * length(fwidth(p)));
    float top = smoothstep(0.03, 0.2, local_pos.y);
    float edge = (1.0 - smoothstep(0.061 - width, 0.061 + width, seams(p))) * top;
    float cut = (1.0 - smoothstep(0.029 - width, 0.029 + width, seams(p + vec2(0.022, 0.037)))) * top;
    ALBEDO = mix(mix(carbon.rgb, vec3(0.42, 0.45, 0.47), edge), vec3(0.003), cut);
    METALLIC = base_metallic;
    ROUGHNESS = base_roughness;
}
