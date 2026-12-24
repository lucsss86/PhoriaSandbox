shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
#include "res://assets/showcase/studio_receiver_ao.gdshaderinc"
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
varying vec3 receiver_position;
void vertex() {
    receiver_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec3 p = (VIEW_MATRIX * vec4(receiver_position, 1.0)).xyz;
    float ao = studio_receiver_occlusion(p, NORMAL, SCREEN_UV, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
    vec3 source = texture(scene_color, SCREEN_UV).rgb;
    // Match the approved sRGB attenuation on both Compatibility and Forward+.
    float shade = 1.0 - ao;
    if (!OUTPUT_IS_SRGB) { shade = pow(shade, 2.2); }
    ALBEDO = source * shade;
    ALPHA = 1.0;
}
