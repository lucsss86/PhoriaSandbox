shader_type canvas_item;
// Original, inexpensive viewport grading. No screen reads or additional render passes.
void fragment() {
    vec4 src = texture(TEXTURE, UV);
    float l = dot(src.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 c = mix(src.rgb, vec3(l), 0.27);
    c = mix(c * vec3(0.96, 0.99, 1.035), vec3(0.91, 0.93, 0.95), 0.035);
    COLOR = vec4(clamp(c, 0.0, 1.0), src.a);
}
