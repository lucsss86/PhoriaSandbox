// Receiver-only analytic contact AO. One continuous contribution, never additive
// projected shadow silhouettes. Distances are measured in world-space metres.
const int STUDIO_AO_MAX = 32;
uniform int studio_ao_count = 0;
uniform vec4 studio_ao_centers[32]; // xyz center, w sphere radius (negative for a box)
uniform vec4 studio_ao_extents[32]; // xyz capsule axis half-length or box half-size
uniform float studio_ao_radius = 0.33;
uniform float studio_ao_strength = 0.24;

float studio_receiver_occlusion(vec3 p, vec3 normal) {
    float occlusion = 0.0;
    vec3 n = normalize(normal);
    for (int i = 0; i < STUDIO_AO_MAX; i++) {
        if (i >= studio_ao_count) { break; }
        vec4 c = studio_ao_centers[i];
        vec3 e = studio_ao_extents[i].xyz;
        vec3 d = c.xyz - p;
        float gap;
        float facing;
        if (c.w < 0.0) {
            // Reject the receiving box itself, including its own corners.
            if (all(lessThanEqual(abs(d), e + vec3(0.004)))) { continue; }
            vec3 closest = d - clamp(d, -e, e);
            gap = length(closest);
            float height = dot(n, closest);
            // For a box resting on this surface, the closest point is coplanar;
            // its interior must nevertheless lie above the receiver.
            facing = smoothstep(0.004, 0.09, max(height, min(dot(n,d), 0.09)));
        } else {
            float axis2 = dot(e,e);
            vec3 capsule = d - e * clamp(dot(d,e)/max(axis2,0.000001),-1.0,1.0);
            gap = max(length(capsule) - c.w, 0.0);
            facing = smoothstep(0.004, 0.09, dot(n,capsule));
        }
        float falloff = 1.0 - smoothstep(0.0, studio_ao_radius, gap);
        // Max union, not sum: touching parts cannot stack or fracture shadows.
        occlusion = max(occlusion, falloff * facing);
        if (occlusion >= 0.995) { break; }
    }
    return occlusion * studio_ao_strength;
}
