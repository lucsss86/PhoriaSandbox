shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://assets/showcase/studio_grade.gdshaderinc"
#include "res://assets/showcase/studio_receiver_ao.gdshaderinc"
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
varying vec3 receiver_position;
void vertex() { receiver_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    vec3 source = texture(scene_color, SCREEN_UV).rgb;
    if (!OUTPUT_IS_SRGB) { source = pow(max(source, vec3(0.0)), vec3(1.0 / 2.2)); }
    vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vec3 graded = studio_grade(source, world_normal, SCREEN_UV);
    vec3 p = (VIEW_MATRIX * vec4(receiver_position, 1.0)).xyz;
    graded *= 1.0 - studio_receiver_occlusion(p, NORMAL, SCREEN_UV, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
    if (!OUTPUT_IS_SRGB) { graded = pow(graded, vec3(2.2)); }
    ALBEDO = graded;
    ALPHA = 1.0;
}
