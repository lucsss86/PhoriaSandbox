shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene_source : filter_linear, repeat_disable;
uniform bool blur_enabled = true;
void fragment() {
    vec2 p = SCREEN_UV;
    vec2 d = SCREEN_PIXEL_SIZE * 5.5;
    vec3 b = texture(scene_source,p).rgb;
    if (blur_enabled) {
        b *= 0.25;
        b += (texture(scene_source,p+vec2(d.x,0)).rgb + texture(scene_source,p-vec2(d.x,0)).rgb + texture(scene_source,p+vec2(0,d.y)).rgb + texture(scene_source,p-vec2(0,d.y)).rgb)*0.125;
        b += (texture(scene_source,p+d).rgb + texture(scene_source,p-d).rgb + texture(scene_source,p+vec2(d.x,-d.y)).rgb + texture(scene_source,p-vec2(-d.x,d.y)).rgb)*0.0625;
    }
    float mask = smoothstep(0.0,0.22,UV.x);
    COLOR = vec4(b*0.26,mask);
}
