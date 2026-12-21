shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
#include "res://assets/showcase/studio_receiver_ao.gdshaderinc"
varying vec3 receiver_position;
void vertex() {
    receiver_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    ALBEDO = vec3(0.0);
    ALPHA = studio_receiver_occlusion(receiver_position, n);
}
