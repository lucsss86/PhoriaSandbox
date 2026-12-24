shader_type spatial;
// World-space pigment gradient; no mixing lit and unlit colors (which caused a dark band).
render_mode unshaded, shadows_disabled, specular_disabled;
uniform vec4 floor_tint : source_color = vec4(0.77,0.76,0.82,1.0);
uniform vec4 horizon_tint : source_color = vec4(0.98,0.98,0.98,1.0);
uniform vec2 map_center = vec2(0.0);
uniform float map_scale = 1.0;
uniform float gradient_start = 19.0;
uniform float gradient_end = 47.0;
uniform float gradient_shape = 4.0;
uniform bool horizon_gradient = true;
varying vec3 world_position;
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 delta=abs(world_position.xz-map_center);
 float power=max(1.0,gradient_shape);
 float d=pow(pow(delta.x,power)+pow(delta.y,power),1.0/power)/max(map_scale,0.01);
 ALBEDO=mix(floor_tint.rgb,horizon_tint.rgb,horizon_gradient?smoothstep(gradient_start,max(gradient_start+0.01,gradient_end),d):0.0);
}
