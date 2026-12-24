shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 dimensions = vec2(100.0, 50.0);
uniform float corner = 7.0;
uniform float blur_px = 12.0;
void fragment(){
 vec2 half_size=dimensions*0.5;
 float r=min(corner,min(half_size.x,half_size.y));
 vec2 q=abs((UV-0.5)*dimensions)-half_size+vec2(r);
 float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-r;
 float mask=1.0-smoothstep(-0.65,0.65,d);
 vec2 p=SCREEN_UV; vec2 s=SCREEN_PIXEL_SIZE*blur_px*0.45;
 vec3 b=texture(scene,p).rgb*0.25;
 b+=(texture(scene,p+vec2(s.x,0)).rgb+texture(scene,p-vec2(s.x,0)).rgb+texture(scene,p+vec2(0,s.y)).rgb+texture(scene,p-vec2(0,s.y)).rgb)*0.125;
 b+=(texture(scene,p+s).rgb+texture(scene,p-s).rgb+texture(scene,p+vec2(s.x,-s.y)).rgb+texture(scene,p+vec2(-s.x,s.y)).rgb)*0.0625;
 COLOR=vec4(b,mask*0.94*COLOR.a);
}
