shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float day;
uniform vec3 sun_dir;
void sky(){
 vec3 d=EYEDIR;
 float h=max(d.y,0.);
 float a=max(dot(d,sun_dir),0.);
 float w=smoothstep(.0,.38,day);
 vec3 horizon=mix(vec3(1.,.37,.16),vec3(.84,.93,1.),w);
 vec3 zenith=mix(vec3(.16,.13,.33),vec3(.045,.315,.84),w);
 vec3 c=mix(horizon,zenith,sqrt(h));
 vec2 uv=d.xz/(h+.13)*.18+vec2(TIME*.0006,0.);
 float n=texture(clouds,uv).r*.78+texture(clouds,uv*2.9).r*.22;
 float puff=smoothstep(.46,.67,n)*smoothstep(.02,.26,h);
 c=mix(c,mix(horizon,vec3(1.),w*.72)*(.76+.4*n),puff);
 COLOR=c+vec3(1.,.74,.38)*(pow(a,22.)*.47+smoothstep(.99965,.99984,a)*3.)*(1.-.83*puff);
}
