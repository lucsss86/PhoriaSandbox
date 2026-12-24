// True screen-space ambient occlusion, exclusively evaluated by geometry receivers.
// No body proxies, tracking, projected shadow decals or additive layers.
uniform sampler2D studio_scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float studio_ao_radius : hint_range(0.06, 0.35) = 0.20;
uniform float studio_ao_strength : hint_range(0.0, 2.0) = 1.95;
uniform float studio_ao_max_darkness : hint_range(0.0, 0.3) = 0.17;
uniform bool studio_ao_mobile = false;

vec3 studio_depth_position(vec2 uv, float d, mat4 inv_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    vec3 ndc = vec3(uv * 2.0 - 1.0, d * 2.0 - 1.0);
#else
    vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
    vec4 h = inv_projection * vec4(ndc, 1.0);
    return h.xyz / h.w;
}
bool studio_inside(vec2 uv) {
    return all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)));
}
float studio_receiver_occlusion(vec3 p, vec3 normal, vec2 uv, mat4 proj, mat4 inv_proj) {
    float center_depth = texture(studio_scene_depth, uv).r;
    if (center_depth <= 0.000001) { return 0.0; }
    vec3 visible_position = studio_depth_position(uv, center_depth, inv_proj);
    // A transparent overlay must not darken a surface hidden by a body or other mesh.
    if (abs(visible_position.z - p.z) > 0.015 + abs(p.z) * 0.0015) { return 0.0; }
    vec3 n = normalize(normal);
    float radius = studio_ao_radius;
    // Project a metric radius into the actual camera, including orthographic menu views.
    vec4 clip = proj * vec4(p, 1.0);
    vec2 screen_radius = 0.5 * vec2(abs(proj[0][0]), abs(proj[1][1])) * radius / max(abs(clip.w), 0.0001);
    // Golden-angle disk samples avoid repeated rings along long block edges.
    // A stable subpixel rotation distributes sampling error without moving shadows.
    int samples = studio_ao_mobile ? 24 : 48;
    float rotation = 6.2831853 * fract(dot(floor(uv * vec2(4096.0)), vec2(0.06711056, 0.00583715)));
    float sum = 0.0;
    for (int i = 0; i < 48; i++) {
        if (i >= samples) { break; }
        float t = sqrt((float(i) + 0.5) / float(samples));
        float angle = rotation + float(i) * 2.39996323;
        vec2 q = uv + vec2(cos(angle), sin(angle)) * screen_radius * t;
        if (!studio_inside(q)) { continue; }
        float depth = texture(studio_scene_depth, q).r;
        if (depth <= 0.000001) { continue; }
        vec3 v = studio_depth_position(q, depth, inv_proj) - p;
        float dist = length(v);
        if (dist < 0.004 || dist >= radius) { continue; }
        float height = dot(n, v);
        float hemisphere = smoothstep(0.004, 0.028, height) * max(height / dist - 0.04, 0.0);
        float falloff = 1.0 - smoothstep(0.0, radius, dist);
        sum += hemisphere * falloff;
    }
    float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
    // Keep the floor white and limit the maximum contrast, even at corners.
    return min(studio_ao_max_darkness, sum * studio_ao_strength / float(samples)) * smoothstep(0.0, 0.012, edge);
}
