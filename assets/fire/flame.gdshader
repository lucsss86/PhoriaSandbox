shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool voxel = false;
uniform float brightness = 1.25;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p), f=fract(p), u=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),u.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),u.x),u.y);}
float fbm(vec2 p){float s=0.0,a=0.5;for(int i=0;i<5;i++){s+=a*noise2(p);p=p*2.03+vec2(1.7,9.2);a*=0.5;}return s;}
vec3 ramp(float h){return mix(mix(mix(vec3(0.45,0.03,0),vec3(1,0.3,0.02),smoothstep(0.05,0.4,h)),vec3(1,0.62,0.15),smoothstep(0.4,0.8,h)),vec3(1,0.85,0.6),smoothstep(1.0,1.3,h));}
vec3 palette(float h){float i=clamp(floor(h*7.0),0.0,6.0);vec3 c=vec3(0.28,0.04,0.02);if(i>=1.0)c=vec3(0.55,0.07,0.02);if(i>=2.0)c=vec3(0.8,0.18,0.02);if(i>=3.0)c=vec3(0.95,0.35,0.03);if(i>=4.0)c=vec3(1,0.55,0.08);if(i>=5.0)c=vec3(1,0.78,0.25);if(i>=6.0)c=vec3(1,0.95,0.7);return c*c;}
float sheet_heat(vec2 uv,float seed,float time){vec2 p=vec2((uv.x-0.5)*2.0,uv.y);vec2 q=vec2(p.x*1.2+seed*10.0,p.y*1.5-time*1.8);vec2 warp=vec2(fbm(q*1.5+vec2(0,time*0.5)),fbm(q*1.5+vec2(5.2,1.3)));float n=fbm(q+warp*0.9);float body=1.0-smoothstep(0.35,1.0,abs(p.x)/max(1.0-p.y*0.85,0.05));return clamp(body*(n*1.6-p.y*1.05+0.25)*1.4,0.0,1.3);}
float lick_heat(vec2 uv,float seed,float time,float t){float x=uv.x-0.5,y=uv.y;float n=fbm(vec2(x*3.0+seed,y*2.2-time*2.8+seed));float w=0.5*pow(max(1.0-y,0.0),1.1)*(0.7+0.3*smoothstep(0.0,0.18,y));float d=abs(x+(n-0.5)*0.4*y)/max(w,0.001);return clamp((1.0-d)*(0.35+n)*(1.0-0.6*y)*(1.0-0.75*t)*1.5,0.0,1.3);}
void fragment(){float t=COLOR.r,seed=COLOR.g*37.0,kind=COLOR.b*1.5,k=COLOR.a;float heat=0.0,foot=smoothstep(0.0,0.08,UV.y),bright=1.0;if(voxel){heat=kind>0.4?1.0-0.5*t:1.1*(1.0-t);ALBEDO=clamp(palette(heat)*UV.x*brightness/0.45,vec3(0.0),vec3(1.0));ALPHA=0.45*k;}else{if(kind<0.1){heat=lick_heat(UV,seed,TIME,t);foot=smoothstep(0.0,0.18,UV.y);}else if(kind<0.4){heat=sheet_heat(UV,seed,TIME);bright=0.4;}else{heat=(1.0-smoothstep(0.1,1.0,length(UV-0.5)*2.0))*1.2*(1.0-0.6*t);foot=1.0-t;bright=1.5;}ALBEDO=clamp(ramp(heat)*(0.55+heat*heat)*brightness,vec3(0.0),vec3(1.0));ALPHA=clamp(smoothstep(0.02,0.35,heat)*foot*k*bright,0.0,1.0);} ALBEDO*=tint.rgb; ALPHA*=opacity*tint.a;}
