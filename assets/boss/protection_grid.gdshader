shader_type spatial;
render_mode cull_back;

// Only the wires write depth; openings show the actual white PBR core.
void fragment() {
    vec2 cell = UV * vec2(24.0, 14.0);
    vec2 distance_to_line = abs(fract(cell + 0.5) - 0.5);
    vec2 half_width = max(vec2(0.034), 0.55 * fwidth(cell));
    if (all(greaterThan(distance_to_line, half_width))) {
        discard;
    }
    ALBEDO = vec3(0.112, 0.135, 0.145);
    ROUGHNESS = 0.72;
    SPECULAR = 0.25;
}
