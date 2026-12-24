shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled, blend_mix;
uniform sampler2D shadow_mask : filter_linear, repeat_disable;
uniform vec2 projection_center;
uniform vec2 floor_min;
uniform vec2 floor_max;
varying vec2 world_xz;
void vertex() {
 world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
 vec2 uv = (world_xz - projection_center) / 9.0 + vec2(0.5);
 if (any(lessThan(world_xz, floor_min)) || any(greaterThan(world_xz, floor_max))) { discard; }
 vec2 edge = min(uv, vec2(1.0) - uv);
 // Hide the finite projection boundary instead of letting a square edge move with the camera.
 float feather = smoothstep(0.0, 0.055, min(edge.x, edge.y));
 ALBEDO = vec3(0.0);
 ALPHA = texture(shadow_mask, uv).r * 0.19 * feather;
}
