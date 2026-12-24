shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://assets/showcase/studio_grade.gdshaderinc"
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
    vec3 source = texture(scene_color, SCREEN_UV).rgb;
    if (!OUTPUT_IS_SRGB) { source = pow(max(source, vec3(0.0)), vec3(1.0 / 2.2)); }
    vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vec3 graded = studio_grade(source, world_normal, SCREEN_UV);
    if (!OUTPUT_IS_SRGB) { graded = pow(graded, vec3(2.2)); }
    ALBEDO = graded;
    ALPHA = 1.0;
}
