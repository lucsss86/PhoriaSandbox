shader_type spatial;
render_mode cull_back;
uniform vec4 surface_color : source_color = vec4(0.72, 0.74, 0.76, 1.0);
uniform vec4 grid_color : source_color = vec4(0.16, 0.17, 0.18, 1.0);
uniform bool studio_white = false;
uniform float spacing = 1.0;
uniform float line_width = 0.012;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
 world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
float grid_mask(vec2 p) {
 vec2 c = p / spacing;
 vec2 d = abs(fract(c + 0.5) - 0.5);
 vec2 aa = max(fwidth(c), vec2(0.0001));
 vec2 lines = 1.0 - smoothstep(vec2(line_width * 0.5), vec2(line_width * 0.5) + aa, d);
 return max(lines.x, lines.y) * (1.0 - smoothstep(0.10, 0.55, max(aa.x, aa.y)));
}
void fragment() {
 vec3 n = abs(normalize(world_normal));
 vec2 coords = n.y >= n.x && n.y >= n.z ? world_position.xz : (n.x >= n.z ? world_position.zy : world_position.xy);
 ALBEDO = mix(surface_color.rgb, grid_color.rgb, grid_mask(coords) * 0.55);
 if (studio_white) { EMISSION = ALBEDO; ALBEDO = vec3(0.0); }
 ROUGHNESS = 0.92;
 SPECULAR = 0.12;
}
