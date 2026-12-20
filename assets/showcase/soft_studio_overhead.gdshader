shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Phoria's spatial importer applies this as an overlay over opaque meshes.
// The original opaque scene provides material color; world normals supply
// independent, soft overhead studio illumination.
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

    // Select blue material from the original scene, including dark blue faces.
    float value = max(max(s.r, s.g), max(s.b, 0.08));
    float blue = smoothstep(0.19, 0.34, (s.b - s.r) / value)
               * smoothstep(0.08, 0.19, (s.b - s.g) / value)
               * smoothstep(0.025, 0.09, (s.g - s.r) / value)
               * smoothstep(0.045, 0.13, s.b);

    // Upward normals get a pale soft highlight. Each individual curved
    // segment rolls into a deep blue underside, irrespective of cast shadows.
    float up = dot(normalize(world_normal), normalize(vec3(-0.04, 1.0, -0.08)));
    vec3 underside = vec3(0.115, 0.185, 0.365);
    vec3 side = vec3(0.510, 0.635, 0.810);
    vec3 top = vec3(0.695, 0.805, 0.915);
    vec3 studio = mix(underside, side, smoothstep(-0.70, 0.22, up));
    studio = mix(studio, top, smoothstep(0.02, 0.82, up));
    // Small residual original-color contribution preserves material details.
    c = mix(c, studio * 0.94 + s * 0.06, blue * 0.96);

    vec2 p = (uv - vec2(0.5)) * vec2(2.0, 1.20);
    float edge = smoothstep(0.12, 1.14, dot(p,p));
    return clamp(c * (1.0 - 0.19 * edge * (1.0 - blue * 0.3)), 0.0, 1.0);
}

void fragment() {
    vec3 source = texture(scene_color, SCREEN_UV).rgb;
    // Compatibility renders in sRGB, Forward+/Mobile use linear space.
    if (!OUTPUT_IS_SRGB) {
        source = pow(max(source, vec3(0.0)), vec3(1.0 / 2.2));
    }
    vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vec3 graded = studio_grade(source, world_normal, SCREEN_UV);
    if (!OUTPUT_IS_SRGB) {
        graded = pow(graded, vec3(2.2));
    }
    ALBEDO = graded;
    ALPHA = 1.0;
}

// White-background profile variant.
