shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
varying vec3 local_position;
void vertex(){local_position=VERTEX;}
void fragment(){
 vec3 p=local_position*25.0;
 vec3 n=abs(NORMAL);
 vec2 uv=n.y>max(n.x,n.z)?p.xz:(n.x>n.z?p.yz:p.xy);
 float dot_mask=1.0-smoothstep(0.10,0.22,length(fract(uv)-0.5));
 ALBEDO=mix(vec3(0.70,0.89,1.0),vec3(0.32,0.67,0.96),dot_mask);
 ALPHA=mix(0.26,0.65,dot_mask);
}
