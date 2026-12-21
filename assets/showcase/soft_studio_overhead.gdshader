shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://assets/showcase/studio_receiver_ao.gdshaderinc"
uniform bool studio_geometry_receiver = false;
uniform float blue_shading_offset = -0.22;
varying vec3 receiver_position;
void vertex() {
    receiver_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
vec3 studio_grade(vec3 s, vec3 world_normal, vec2 uv) {
    float y = dot(s, vec3(0.2126, 0.7152, 0.0722));
    float spread = max(s.r, max(s.g, s.b)) - min(s.r, min(s.g, s.b));
    float near_gray = 1.0 - smoothstep(0.12, 0.28, spread);
    float gray = clamp(y + 0.19 * smoothstep(0.37, 0.76, y)
                        * (1.0 - smoothstep(0.88, 1.0, y)), 0.0, 0.96);
    vec3 c = mix(s, vec3(gray), near_gray * 0.96);
    float warm = smoothstep(0.10, 0.30, s.r - s.b)
               * smoothstep(0.04, 0.18, s.g - s.b)
               * (1.0 - smoothstep(0.38, 0.62, s.r - s.g));
    c = mix(c, vec3(max(0.0, y - 0.06)), warm * 0.78);
    float value = max(max(s.r, s.g), max(s.b, 0.08));
    float blue = smoothstep(0.19, 0.34, (s.b - s.r) / value)
               * smoothstep(0.08, 0.19, (s.b - s.g) / value)
               * smoothstep(0.025, 0.09, (s.g - s.r) / value)
               * smoothstep(0.045, 0.13, s.b);
    float up = dot(normalize(world_normal), normalize(vec3(-0.04, 1.0, -0.08)));
    vec3 underside = vec3(0.075, 0.125, 0.265);
    vec3 side = vec3(0.440, 0.565, 0.765);
    vec3 top = vec3(0.620, 0.755, 0.910);
    // Approved blue gradient: blend in linear light, then return to the
    // sRGB grading space. Keep the original non-blue palette below.
    float blue_up = up - blue_shading_offset;
    vec3 blue_low = pow(vec3(0.065, 0.105, 0.245), vec3(2.2));
    vec3 blue_mid = pow(vec3(0.36, 0.49, 0.75), vec3(2.2));
    vec3 blue_high = pow(vec3(0.54, 0.70, 0.92), vec3(2.2));
    vec3 studio = mix(blue_low, blue_mid, smoothstep(-0.93, 0.02, blue_up));
    studio = mix(studio, blue_high, smoothstep(-0.15, 0.83, blue_up));
    studio = pow(studio, vec3(1.0 / 2.2));
    c = mix(c, studio * 0.94 + s * 0.06, blue * 0.96);
    vec2 p = (uv - vec2(0.5)) * vec2(2.0, 1.20);
    float edge = smoothstep(0.12, 1.14, dot(p,p));
    vec3 original = clamp(c * (1.0 - 0.19 * edge * (1.0 - blue * 0.3)), 0.0, 1.0);
    // Preserve original RGB ratios; only darken using the approved gradient.
    float chromatic = smoothstep(0.12, 0.28, spread) * smoothstep(0.20, 0.42, spread / value);
    float blue_protect = smoothstep(0.0, 0.12, (s.b - max(s.r, s.g)) / value)
                       * smoothstep(0.0, 0.025, (s.g - s.r) / value);
    // Separate lower gradient for non-blue chromatic materials.
    vec3 color_studio = mix(underside, side, smoothstep(-1.22, -0.30, up));
    color_studio = mix(color_studio, top, smoothstep(-0.50, 0.30, up));
    float shade = dot(color_studio, vec3(0.2126, 0.7152, 0.0722)) / dot(top, vec3(0.2126, 0.7152, 0.0722));
    float yellow = smoothstep(0.22, 0.55, (min(s.r,s.g)-s.b)/value) * (1.0-smoothstep(0.15,0.40,abs(s.r-s.g)/value));
    float purple = smoothstep(0.10,0.32,(min(s.r,s.b)-s.g)/value);
    float exponent = mix(1.35, 0.85, purple);
    exponent = mix(exponent, 0.72, yellow);
    vec3 vibrant = s * mix(1.0, min(1.25, 1.0/value), yellow);
    return mix(original, vibrant * pow(clamp(shade, 0.0, 1.0), exponent), chromatic * (1.0 - max(blue, blue_protect)));
}
void fragment() {
    vec3 source = texture(scene_color, SCREEN_UV).rgb;
    if (!OUTPUT_IS_SRGB) {
        source = pow(max(source, vec3(0.0)), vec3(1.0 / 2.2));
    }
    vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vec3 graded = studio_grade(source, world_normal, SCREEN_UV);
    if (!OUTPUT_IS_SRGB) {
        graded = pow(graded, vec3(2.2));
    }
    if (studio_geometry_receiver) { graded *= 1.0 - studio_receiver_occlusion(receiver_position, world_normal); }
    ALBEDO = graded;
    ALPHA = 1.0;
}
