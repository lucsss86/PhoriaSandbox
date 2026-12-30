shader_type spatial;
render_mode cull_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 origin;
uniform float age;
varying vec2 pos;
void vertex(){pos=VERTEX.xz;}
void fragment(){
 vec2 v=pos-origin;
 float r=length(v);
 float wave=cos(14.*(r-age*3.))*exp(-abs(r-age*3.)*1.4)*(1.-smoothstep(.2,2.6,age));
 vec2 drift=vec2(sin(pos.y*4.+TIME),cos(pos.x*3.+TIME));
 vec2 off=v/max(.01,r)*wave*.009+drift*.0015;
 vec3 refr=texture(screen_tex,clamp(SCREEN_UV+off,vec2(.001),vec2(.999))).rgb;
 float edge=pow(1.-abs(dot(NORMAL,VIEW)),3.);
 ALBEDO=mix(refr,vec3(.04,.31,.37),.48)+vec3(.27,.42,.48)*edge+max(wave,0.)*.27;
 ROUGHNESS=.18;
}
