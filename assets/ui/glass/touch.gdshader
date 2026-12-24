shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float hud_opacity = 0.72;
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment(){
 // A slightly rounded square; the quads carry individual stable rotations.
 vec2 q=abs(UV-0.5)-vec2(0.43);
 float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-0.07;
 float mask=1.0-smoothstep(-0.008,0.008,d);
 float border=smoothstep(-0.045,-0.018,d);
 float outer_edge=smoothstep(-0.016,-0.002,d);
 vec2 p=SCREEN_UV;vec2 s=SCREEN_PIXEL_SIZE*4.0;
 vec3 b=texture(scene,p).rgb*0.25;
 b+=(texture(scene,p+vec2(s.x,0)).rgb+texture(scene,p-vec2(s.x,0)).rgb+texture(scene,p+vec2(0,s.y)).rgb+texture(scene,p-vec2(0,s.y)).rgb)*0.125;
 b+=(texture(scene,p+s).rgb+texture(scene,p-s).rgb+texture(scene,p+vec2(s.x,-s.y)).rgb+texture(scene,p+vec2(-s.x,s.y)).rgb)*0.0625;
 vec3 c=mix(b,tint.rgb,tint.a);
 vec3 edge=mix(vec3(0.76,0.86,0.94),vec3(1.0),0.56);
 vec3 result=mix(mix(c,vec3(0.98),border*0.95),vec3(0.58,0.72,0.83),outer_edge*0.7);
 COLOR=vec4(result,mask*mix(0.30,1.0,hud_opacity));
}
