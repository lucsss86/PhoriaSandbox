shader_type canvas_item;
render_mode unshaded;
// Sample the game's existing render viewport: no full-screen blur or HUD feedback.
uniform sampler2D scene_source : filter_linear, repeat_disable;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec2 p = SCREEN_UV;
    vec2 d = SCREEN_PIXEL_SIZE * 5.5;
    vec3 b = texture(scene_source,p).rgb * 0.25;
    b += (texture(scene_source,p+vec2(d.x,0)).rgb + texture(scene_source,p-vec2(d.x,0)).rgb + texture(scene_source,p+vec2(0,d.y)).rgb + texture(scene_source,p-vec2(0,d.y)).rgb)*0.125;
    b += (texture(scene_source,p+d).rgb + texture(scene_source,p-d).rgb + texture(scene_source,p+vec2(d.x,-d.y)).rgb + texture(scene_source,p+vec2(-d.x,d.y)).rgb)*0.0625;
    float mask = (1.0-smoothstep(0.58,1.0,UV.x))*reveal;
    COLOR = vec4(b,mask);
}
