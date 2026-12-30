shader_type spatial;
render_mode cull_disabled;
varying float tip;
varying float tone;
void vertex(){
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 tone=.5+.5*sin(p.x*.64+p.z*.53);
 tip=smoothstep(.0,.15,VERTEX.y);
 VERTEX.x+=tip*.037*sin(TIME*1.9+p.x*.8+p.z*.27);
 VERTEX.y*=1.-smoothstep(14.,25.,distance(p,CAMERA_POSITION_WORLD));
}
void fragment(){
 ALBEDO=mix(vec3(.064,.147,.024),vec3(.32,.54,.085),tip*(.62+.38*tone));
 ROUGHNESS=.91;
}
