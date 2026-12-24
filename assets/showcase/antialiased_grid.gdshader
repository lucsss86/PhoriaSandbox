shader_type spatial;
render_mode unshaded, shadows_disabled, specular_disabled, cull_disabled, depth_draw_never;
// Same one-metre layout as the original lines, with pixel coverage and distance fade.
uniform vec4 line_color : source_color = vec4(0.52,0.56,0.60,0.65);
uniform float spacing = 1.0;
uniform float half_extent = 50.0;
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 c=world_pos.xz/spacing;
 vec2 deriv=max(fwidth(c),vec2(0.0001));
 vec2 d=abs(fract(c+0.5)-0.5);
 float width=spacing<0.75?0.002:0.008;
 vec2 coverage=1.0-smoothstep(vec2(width),vec2(width)+deriv*(spacing<0.75?0.65:1.0),d);
 float fade=1.0-smoothstep(0.07,0.32,max(deriv.x,deriv.y));
 ALBEDO=line_color.rgb;
 ALPHA=max(coverage.x,coverage.y)*fade*line_color.a*step(max(abs(world_pos.x),abs(world_pos.z)),half_extent);
}
