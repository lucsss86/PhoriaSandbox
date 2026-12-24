shader_type sky;
uniform vec4 horizon : source_color = vec4(0.81,0.88,0.93,1.0);
uniform vec4 zenith : source_color = vec4(0.47,0.68,0.85,1.0);
uniform float clouds : hint_range(0.0,1.0) = 0.55;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}
void sky(){
 float h=max(EYEDIR.y,0.0);
 vec3 c=mix(horizon.rgb,zenith.rgb,pow(h,0.62));
 vec2 p=EYEDIR.xz/max(h+0.23,0.23)*2.4;
 float n=noise2(p)*0.60+noise2(p*2.1)*0.27+noise2(p*4.3)*0.13;
 float mask=smoothstep(0.54,0.76,n)*smoothstep(0.035,0.24,h)*clouds;
 COLOR=mix(c,vec3(0.98,0.99,1.0),mask);
}
