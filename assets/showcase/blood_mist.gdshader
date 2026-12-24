shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
float noise(vec2 p) {
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0)),f.x),f.y);
}
void vertex() {
 // Camera-facing world-space cloud; scale remains in MODEL_MATRIX.
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.0),vec4(INV_VIEW_MATRIX[1].xyz,0.0),vec4(INV_VIEW_MATRIX[2].xyz,0.0),MODEL_MATRIX[3]);
 MODELVIEW_MATRIX[0].xyz*=length(MODEL_MATRIX[0].xyz);
 MODELVIEW_MATRIX[1].xyz*=length(MODEL_MATRIX[1].xyz);
 MODELVIEW_MATRIX[2].xyz*=length(MODEL_MATRIX[2].xyz);
}
void fragment() {
 vec2 p=UV*2.0-1.0;
 float a=seed*6.2831853;mat2 spin=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
 vec2 q=spin*p;
 vec2 drift=vec2(age*0.24,-age*0.55);
 float n=noise(q*4.0+seed*23.0+drift)*0.65+noise(q*8.0-seed*11.0+drift*1.8)*0.35;
 // Broad overlapping wisps, feathered all the way to transparent edges.
 float radius=length(q+vec2((n-0.5)*0.18,0.0));
 float shape=1.0-smoothstep(0.12,0.88,radius+(n-0.5)*0.22);
 float wisps=mix(0.42,1.0,n);
 float fade=smoothstep(0.0,0.06,age)*(1.0-smoothstep(0.12,1.0,age));
 ALBEDO=mix(vec3(0.68,0.045,0.10),vec3(0.95,0.24,0.32),n);
 ALPHA=shape*wisps*fade*0.56;
}
