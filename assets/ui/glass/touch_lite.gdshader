shader_type canvas_item;
render_mode unshaded;
uniform float hud_opacity = 0.72;
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment(){
 vec2 q=abs(UV-0.5)-vec2(0.43);
 float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-0.07;
 float mask=1.0-smoothstep(-0.008,0.008,d);
 float border=smoothstep(-0.045,-0.018,d);
 float outer_edge=smoothstep(-0.016,-0.002,d);
 vec3 result=mix(mix(tint.rgb,vec3(0.98),border),vec3(0.58,0.72,0.83),outer_edge*0.7);
 COLOR=vec4(result,mask*mix(tint.a,mix(0.40,0.96,hud_opacity),border));
}
