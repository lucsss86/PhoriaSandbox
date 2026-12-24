shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = 1.0;
uniform float noise_scale = 3.0;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p),u=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),u.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),u.x),u.y);}
float fbm(vec2 p){float s=0.0,a=0.5;for(int i=0;i<5;i++){s+=a*noise2(p);p=p*2.03+vec2(1.7,9.2);a*=0.5;}return s;}
void fragment(){float t=COLOR.r,seed=COLOR.g*37.0,kind=COLOR.b*1.5,k=COLOR.a;float n=fbm(UV*noise_scale+vec2(seed,seed-TIME*0.4));float r=length(UV-0.5)*2.0+(n-0.5)*0.6;ALPHA=(1.0-smoothstep(0.0,1.0,r))*smoothstep(0.0,0.2,t)*(1.0-t)*(kind>1.25?0.6:0.2)*k;ALBEDO=vec3(kind>1.25?0.8+0.1*n:0.13+0.08*n)*tint.rgb;ALPHA*=opacity*tint.a;}
